import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:just_audio_background/just_audio_background.dart' show MediaItem;

import '../data/models/track.dart';
import 'library_controller.dart';
import 'providers.dart';

enum RepeatStyle { off, all, one }

class PlaybackState {
  const PlaybackState({
    this.queue = const [],
    this.index = -1,
    this.playing = false,
    this.loading = false,
    this.shuffle = false,
    this.repeat = RepeatStyle.off,
    this.volume = 1,
    this.muted = false,
    this.speed = 1,
    this.duration = Duration.zero,
    this.error,
    this.sleepAt,
    this.sleepEndOfTrack = false,
  });

  final List<Track> queue;
  final int index;
  final bool playing;
  final bool loading;
  final bool shuffle;
  final RepeatStyle repeat;
  final double volume;
  final bool muted;
  final double speed;
  final Duration duration;
  final String? error;
  final DateTime? sleepAt;
  final bool sleepEndOfTrack;

  Track? get current => index >= 0 && index < queue.length ? queue[index] : null;
  bool get hasNext => index < queue.length - 1;
  bool get sleepActive => sleepAt != null || sleepEndOfTrack;

  PlaybackState copyWith({
    List<Track>? queue,
    int? index,
    bool? playing,
    bool? loading,
    bool? shuffle,
    RepeatStyle? repeat,
    double? volume,
    bool? muted,
    double? speed,
    Duration? duration,
    String? error,
    bool clearError = false,
    DateTime? sleepAt,
    bool? sleepEndOfTrack,
    bool clearSleep = false,
  }) =>
      PlaybackState(
        queue: queue ?? this.queue,
        index: index ?? this.index,
        playing: playing ?? this.playing,
        loading: loading ?? this.loading,
        shuffle: shuffle ?? this.shuffle,
        repeat: repeat ?? this.repeat,
        volume: volume ?? this.volume,
        muted: muted ?? this.muted,
        speed: speed ?? this.speed,
        duration: duration ?? this.duration,
        error: clearError ? null : (error ?? this.error),
        sleepAt: clearSleep ? null : (sleepAt ?? this.sleepAt),
        sleepEndOfTrack: clearSleep ? false : (sleepEndOfTrack ?? this.sleepEndOfTrack),
      );
}

class PlayerController extends Notifier<PlaybackState> {
  late final ja.AudioPlayer _player;
  final _subs = <StreamSubscription<dynamic>>[];
  List<Track> _original = [];
  int _loadToken = 0;
  int _failures = 0;
  bool _resolving = false;
  bool _handledComplete = false;
  Timer? _sleepTimer;
  Timer? _fadeTimer;
  final _rng = Random();

  ja.AudioPlayer get engine => _player;

  @override
  PlaybackState build() {
    _player = ja.AudioPlayer();
    _subs.add(_player.playerStateStream.listen(_onPlayerState));
    _subs.add(_player.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace _) {
      debugPrint('[player] error: $e');
      state = state.copyWith(loading: false, error: "Couldn't play this one.");
    }));
    _subs.add(_player.durationStream.listen((d) {
      if (d != null) state = state.copyWith(duration: d);
    }));
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
      _sleepTimer?.cancel();
      _fadeTimer?.cancel();
      _player.dispose();
    });
    return const PlaybackState();
  }

  void _onPlayerState(ja.PlayerState s) {
    debugPrint('[player] ${s.processingState.name} playing=${s.playing}');
    final buffering = s.processingState == ja.ProcessingState.loading || s.processingState == ja.ProcessingState.buffering;
    state = state.copyWith(playing: s.playing, loading: buffering || _resolving);
    if (s.processingState == ja.ProcessingState.completed && !_handledComplete) {
      _handledComplete = true;
      _onCompleted();
    }
  }

  // ───────────────────────── queue / transport ─────────────────────────

  Future<void> playQueue(List<Track> tracks, {int start = 0}) async {
    if (tracks.isEmpty) return;
    _original = [...tracks];
    var queue = [...tracks];
    var index = start.clamp(0, tracks.length - 1);
    if (state.shuffle) {
      final first = queue.removeAt(index);
      queue = [first, ..._fisherYates(queue)];
      index = 0;
    }
    state = state.copyWith(queue: queue, index: index);
    await _load();
  }

  Future<void> playTrack(Track t) => playQueue([t]);

  /// Plays [tracks] in a random order.
  Future<void> shufflePlay(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    state = state.copyWith(shuffle: true);
    await playQueue(tracks, start: _rng.nextInt(tracks.length));
  }

  List<Track> _fisherYates(List<Track> l) {
    final a = [...l];
    for (var i = a.length - 1; i > 0; i--) {
      final j = _rng.nextInt(i + 1);
      final t = a[i];
      a[i] = a[j];
      a[j] = t;
    }
    return a;
  }

  Future<void> _load() async {
    final track = state.current;
    if (track == null) return;
    final token = ++_loadToken;
    _handledComplete = false;
    _resolving = true;
    state = state.copyWith(loading: true, clearError: true, duration: track.duration);
    ref.read(libraryProvider.notifier).addHistory(track);
    try {
      final uri = await ref.read(resolverProvider).resolve(track);
      if (token != _loadToken) return;
      debugPrint('[player] resolved ${track.title} -> $uri');
      // Start streaming and play as soon as the first chunk is buffered —
      // don't wait for the whole load to finish.
      final loaded = _player.setAudioSource(ja.AudioSource.uri(uri, tag: _mediaItem(track)));
      _resolving = false;
      state = state.copyWith(loading: true);
      _player.play();
      await loaded.timeout(const Duration(seconds: 45));
      if (token != _loadToken) return;
      _failures = 0;
      state = state.copyWith(loading: false);
      _prefetchNext();
    } catch (e) {
      if (token != _loadToken) return;
      _resolving = false;
      _failures++;
      debugPrint('Playback failed for ${track.title}: $e');
      _player.stop();
      state = state.copyWith(
        loading: false,
        playing: false,
        error: e is Exception && e.toString().isNotEmpty ? e.toString().replaceFirst('Exception: ', '') : "Couldn't play this one.",
      );
      if (_failures < 3 && state.hasNext) {
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (token == _loadToken) next();
        });
      }
    }
  }

  MediaItem _mediaItem(Track t) => MediaItem(
        id: t.id,
        title: t.title,
        artist: t.artist,
        album: t.album,
        artUri: t.coverUrl == null ? null : Uri.tryParse(t.coverUrl!),
        duration: t.durationMs > 0 ? t.duration : null,
      );

  void _prefetchNext() {
    final i = state.index + 1;
    if (i >= state.queue.length) return;
    ref.read(resolverProvider).resolve(state.queue[i]).then((_) {}, onError: (_) {});
  }

  Future<void> _onCompleted() async {
    if (state.sleepEndOfTrack) {
      state = state.copyWith(clearSleep: true);
      await _player.pause();
      return;
    }
    if (state.repeat == RepeatStyle.one) {
      _handledComplete = false;
      await _player.seek(Duration.zero);
      _player.play();
      return;
    }
    if (state.hasNext) {
      await next();
    } else if (state.repeat == RepeatStyle.all) {
      state = state.copyWith(index: 0);
      await _load();
    } else {
      await _player.pause();
      await _player.seek(Duration.zero);
    }
  }

  Future<void> togglePlay() async {
    if (state.current == null) return;
    if (_player.playing) {
      await _player.pause();
    } else {
      if (_player.processingState == ja.ProcessingState.idle) {
        await _load();
      } else {
        _player.play();
      }
    }
  }

  Future<void> next() async {
    if (state.queue.isEmpty) return;
    if (state.hasNext) {
      state = state.copyWith(index: state.index + 1);
    } else if (state.repeat == RepeatStyle.all || state.repeat == RepeatStyle.one) {
      state = state.copyWith(index: 0);
    } else {
      return;
    }
    await _load();
  }

  Future<void> previous() async {
    if (state.queue.isEmpty) return;
    if (_player.position > const Duration(seconds: 3) || state.index == 0) {
      await _player.seek(Duration.zero);
      return;
    }
    state = state.copyWith(index: state.index - 1);
    await _load();
  }

  Future<void> skipTo(int i) async {
    if (i < 0 || i >= state.queue.length) return;
    state = state.copyWith(index: i);
    await _load();
  }

  Future<void> seek(Duration d) => _player.seek(d);

  Future<void> seekBy(Duration delta) async {
    final target = _player.position + delta;
    final max = state.duration;
    await _player.seek(target < Duration.zero ? Duration.zero : (max > Duration.zero && target > max ? max : target));
  }

  void toggleShuffle() {
    final cur = state.current;
    if (!state.shuffle) {
      if (cur == null) {
        state = state.copyWith(shuffle: true);
        return;
      }
      final rest = [...state.queue]..removeAt(state.index);
      state = state.copyWith(shuffle: true, queue: [cur, ..._fisherYates(rest)], index: 0);
    } else {
      final i = cur == null ? -1 : _original.indexWhere((t) => t.id == cur.id);
      state = state.copyWith(shuffle: false, queue: _original.isEmpty ? state.queue : [..._original], index: i < 0 ? state.index : i);
    }
  }

  void cycleRepeat() => state = state.copyWith(repeat: RepeatStyle.values[(state.repeat.index + 1) % 3]);

  // ───────────────────────── queue editing ─────────────────────────

  void playNext(Track t) {
    if (state.queue.isEmpty) {
      playTrack(t);
      return;
    }
    final q = [...state.queue]..insert(state.index + 1, t);
    state = state.copyWith(queue: q);
    _original = [..._original, t];
  }

  void addToQueue(Track t) {
    if (state.queue.isEmpty) {
      playTrack(t);
      return;
    }
    state = state.copyWith(queue: [...state.queue, t]);
    _original = [..._original, t];
  }

  void removeFromQueue(int i) {
    if (i == state.index || i < 0 || i >= state.queue.length) return;
    final q = [...state.queue]..removeAt(i);
    state = state.copyWith(queue: q, index: i < state.index ? state.index - 1 : state.index);
  }

  void reorderQueue(int oldIndex, int newIndex) {
    final q = [...state.queue];
    final moved = q.removeAt(oldIndex);
    q.insert(newIndex, moved);
    var idx = state.index;
    if (oldIndex == idx) {
      idx = newIndex;
    } else if (oldIndex < idx && newIndex >= idx) {
      idx -= 1;
    } else if (oldIndex > idx && newIndex <= idx) {
      idx += 1;
    }
    state = state.copyWith(queue: q, index: idx);
  }

  Future<void> stop() async {
    _loadToken++;
    _resolving = false;
    await _player.stop();
    _original = [];
    state = PlaybackState(volume: state.volume, muted: state.muted, speed: state.speed, repeat: state.repeat, shuffle: state.shuffle);
  }

  // ───────────────────────── volume & sleep timer ─────────────────────────

  void setVolume(double v) {
    state = state.copyWith(volume: v, muted: false);
    _player.setVolume(v);
  }

  void setSpeed(double v) {
    state = state.copyWith(speed: v);
    _player.setSpeed(v);
  }

  void toggleMute() {
    final m = !state.muted;
    state = state.copyWith(muted: m);
    _player.setVolume(m ? 0 : state.volume);
  }

  void setSleepTimer(Duration? d, {bool endOfTrack = false}) {
    _sleepTimer?.cancel();
    if (d == null && !endOfTrack) {
      state = state.copyWith(clearSleep: true);
      return;
    }
    if (endOfTrack) {
      state = state.copyWith(clearSleep: true).copyWith(sleepEndOfTrack: true);
      return;
    }
    state = state.copyWith(clearSleep: true).copyWith(sleepAt: DateTime.now().add(d!));
    _sleepTimer = Timer(d, _fadeOutAndPause);
  }

  void _fadeOutAndPause() {
    state = state.copyWith(clearSleep: true);
    var step = 0;
    const steps = 30;
    final base = state.muted ? 0.0 : state.volume;
    _fadeTimer?.cancel();
    _fadeTimer = Timer.periodic(const Duration(milliseconds: 100), (t) async {
      step++;
      _player.setVolume(base * (1 - step / steps));
      if (step >= steps) {
        t.cancel();
        await _player.pause();
        _player.setVolume(base);
      }
    });
  }
}

final playerProvider = NotifierProvider<PlayerController, PlaybackState>(PlayerController.new);

final positionProvider = StreamProvider<Duration>((ref) {
  final p = ref.read(playerProvider.notifier).engine;
  return p.createPositionStream(minPeriod: const Duration(milliseconds: 250), maxPeriod: const Duration(milliseconds: 250));
});

final bufferedProvider = StreamProvider<Duration>((ref) => ref.read(playerProvider.notifier).engine.bufferedPositionStream);
