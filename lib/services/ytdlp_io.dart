import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:typed_data';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/models/track.dart';
import 'ytdlp_state.dart';

/// Runs yt-dlp on the user's own computer, so YouTube sees their home connection
/// (a server's data-center IP gets the "confirm you're not a bot" wall; this doesn't).
///
/// The official release is downloaded once into the app's own folder, checked against
/// the SHA-256 list published next to it, and refreshed weekly. Nothing is installed
/// system-wide and no Python is needed.
class YtDlp {
  YtDlp._();
  static final instance = YtDlp._();

  static bool get supported => !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

  static const _base = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download';
  static const _refreshAfter = Duration(days: 7);

  /// Human-readable state for Settings: preparing / ready / error text.
  final ValueNotifier<String> status = ValueNotifier('Not started');

  /// Structured progress for the first-run screen.
  final ValueNotifier<EngineState> state = ValueNotifier(const EngineState(EngineStage.idle));

  void _set(EngineStage stage, String text, {double? progress, String? error}) {
    status.value = text;
    state.value = EngineState(stage, progress: progress, error: error);
  }

  Future<String>? _ready;

  /// Resolves to the path of a working yt-dlp executable (downloads it on first use).
  Future<String> ensure() => _ready ??= _prepare().catchError((Object e) {
        _ready = null;
        final msg = e.toString().replaceFirst('Exception: ', '');
        _set(EngineStage.error, 'Problem: $msg', error: msg);
        throw e;
      });

  /// Forces a fresh download (Settings → "Update now").
  Future<void> update() async {
    _ready = null;
    final dir = await _dir();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    await ensure();
  }

  String get _asset {
    final abi = Abi.current();
    if (Platform.isMacOS) return 'yt-dlp_macos.zip';
    if (Platform.isWindows) return abi == Abi.windowsArm64 ? 'yt-dlp_win_arm64.zip' : 'yt-dlp_win.zip';
    return abi == Abi.linuxArm64 ? 'yt-dlp_linux_aarch64.zip' : 'yt-dlp_linux.zip';
  }

  Future<Directory> _dir() async => Directory('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}yt-dlp');

  File? _findExe(Directory d) {
    for (final n in const ['yt-dlp_macos', 'yt-dlp_linux', 'yt-dlp_linux_aarch64', 'yt-dlp.exe', 'yt-dlp']) {
      final f = File('${d.path}${Platform.pathSeparator}$n');
      if (f.existsSync()) return f;
    }
    return null;
  }

  Future<String> _prepare() async {
    _set(EngineStage.checking, 'Checking…');
    final dir = await _dir();
    var exe = _findExe(dir);
    final fresh = exe != null && DateTime.now().difference(exe.statSync().modified) < _refreshAfter;
    if (!fresh) {
      try {
        _set(EngineStage.downloading, 'Downloading yt-dlp (one time, ~55 MB)…', progress: 0);
        exe = await _download(dir);
      } catch (e) {
        if (exe == null) rethrow; // keep using the older copy if the refresh fails
      }
    }
    // The first launch of a new executable is slow on macOS (system check, ~15s).
    // Pay that now, in the background, instead of when the user presses play.
    _set(EngineStage.warming, 'Warming up…');
    await _run(exe.path, ['--version'], const Duration(seconds: 90));
    final v = (await _run(exe.path, ['--version'], const Duration(seconds: 30))).trim();
    _set(EngineStage.ready, 'Ready (yt-dlp $v)');
    return exe.path;
  }

  /// Downloads [u], reporting 0..1 progress. A stalled connection (no data for 45 s) fails.
  Future<Uint8List> _fetch(Uri u, {void Function(double?)? onProgress}) async {
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', u)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('download failed (${res.statusCode})');
      final total = res.contentLength;
      final buf = BytesBuilder(copy: false);
      var got = 0;
      var lastTick = 0;
      await for (final chunk in res.stream.timeout(const Duration(seconds: 45))) {
        buf.add(chunk);
        got += chunk.length;
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastTick > 120) {
          lastTick = now;
          onProgress?.call(total != null && total > 0 ? (got / total).clamp(0.0, 1.0) : null);
        }
      }
      onProgress?.call(1);
      return buf.takeBytes();
    } finally {
      client.close();
    }
  }

  Future<File> _download(Directory dir) async {
    final zipBytes = await _fetch(Uri.parse('$_base/$_asset'), onProgress: (p) {
      _set(EngineStage.downloading, 'Downloading music engine… ${p == null ? '' : '${(p * 100).round()}%'}', progress: p);
    }).timeout(const Duration(minutes: 10));

    _set(EngineStage.verifying, 'Checking the download…');
    final sums = await http.get(Uri.parse('$_base/SHA2-256SUMS')).timeout(const Duration(seconds: 30));
    if (sums.statusCode != 200) throw Exception("couldn't fetch checksums (${sums.statusCode})");
    final line = const LineSplitter().convert(sums.body).firstWhere((l) => l.trim().endsWith(' $_asset'), orElse: () => '');
    final want = line.split(RegExp(r'\s+')).first;
    if (want.isEmpty || sha256.convert(zipBytes).toString() != want) {
      throw Exception('checksum mismatch, refusing to run the download');
    }

    _set(EngineStage.unpacking, 'Unpacking…');
    final tmp = Directory('${dir.path}.tmp');
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    tmp.createSync(recursive: true);
    for (final f in ZipDecoder().decodeBytes(zipBytes)) {
      final out = '${tmp.path}${Platform.pathSeparator}${f.name}';
      if (f.isFile) {
        File(out)
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.content as List<int>);
      } else {
        Directory(out).createSync(recursive: true);
      }
    }
    final exe = _findExe(tmp);
    if (exe == null) throw Exception('unexpected download contents');
    if (!Platform.isWindows) await Process.run('/bin/chmod', ['-R', 'u+rwX', tmp.path]).then((_) => Process.run('/bin/chmod', ['+x', exe.path]));

    if (dir.existsSync()) dir.deleteSync(recursive: true);
    tmp.renameSync(dir.path);
    return _findExe(dir)!;
  }

  Future<String> _run(String exe, List<String> args, Duration timeout) async {
    final p = await Process.start(exe, args);
    final out = StringBuffer();
    final err = StringBuffer();
    p.stdout.transform(utf8.decoder).listen(out.write);
    p.stderr.transform(utf8.decoder).listen(err.write);
    final code = await p.exitCode.timeout(timeout, onTimeout: () {
      p.kill();
      return -1;
    });
    if (code != 0) {
      final msg = err.toString().trim();
      throw Exception(code == -1 ? 'yt-dlp timed out' : (msg.isEmpty ? 'yt-dlp exited with $code' : msg.split('\n').last));
    }
    return out.toString();
  }

  /// Direct audio URL for a YouTube video (works for seeking; no proxy involved).
  Future<Uri> audioUrl(String videoId) async {
    final exe = await ensure();
    final out = await _run(exe, ['--no-warnings', '--no-playlist', '-f', 'bestaudio[ext=m4a]/bestaudio/best', '-g', 'https://www.youtube.com/watch?v=$videoId'], const Duration(seconds: 40));
    final url = out.split('\n').map((l) => l.trim()).firstWhere((l) => l.startsWith('http'), orElse: () => '');
    if (url.isEmpty) throw Exception('no audio stream found');
    return Uri.parse(url);
  }

  /// Title + songs of a YouTube playlist / album link.
  Future<({String title, List<Track> tracks})> playlist(String url, {int max = 200}) async {
    final exe = await ensure();
    final out = await _run(exe, ['--no-warnings', '--flat-playlist', '--dump-single-json', '--playlist-end', '$max', url], const Duration(seconds: 60));
    final j = jsonDecode(out) as Map<String, dynamic>;
    final tracks = <Track>[];
    for (final e in (j['entries'] as List? ?? const [])) {
      final m = e as Map<String, dynamic>;
      final id = m['id'] as String?;
      if (id == null || m['title'] == '[Private video]' || m['title'] == '[Deleted video]') continue;
      tracks.add(Track(
        id: 'yt_$id',
        title: m['title'] as String? ?? '',
        artist: (m['channel'] ?? m['uploader'] ?? '') as String,
        durationMs: (((m['duration'] as num?) ?? 0) * 1000).toInt(),
        coverUrl: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
        youtubeId: id,
      ));
    }
    return (title: j['title'] as String? ?? 'YouTube playlist', tracks: tracks);
  }
}
