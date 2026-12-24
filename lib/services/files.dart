import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../data/models/track.dart';

const _audioExt = ['mp3', 'm4a', 'flac', 'wav', 'ogg', 'opus', 'aac'];

String _prettyName(String file) {
  final dot = file.lastIndexOf('.');
  return (dot > 0 ? file.substring(0, dot) : file).replaceAll('_', ' ').trim();
}

/// Lets the user pick audio files from their device (offline playback).
Future<List<Track>> pickLocalTracks() async {
  final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _audioExt, dialogTitle: 'Choose songs');
  final out = <Track>[];
  for (final f in files) {
    final name = _prettyName(f.name);
    var title = name;
    var artist = 'This device';
    if (name.contains(' - ')) {
      final i = name.indexOf(' - ');
      artist = name.substring(0, i).trim();
      title = name.substring(i + 3).trim();
    }
    out.add(Track(id: 'local_${f.uri}'.hashCode.toString(), title: title, artist: artist, album: 'Local files', streamUrl: f.uri.toString()));
  }
  return out;
}

/// Returns true when the file was saved.
Future<bool> saveBackup(String json) async {
  final r = await FilePicker.saveFile(fileName: 'music_me_backup.json', bytes: Uint8List.fromList(utf8.encode(json)), mimeType: 'application/json', dialogTitle: 'Save backup');
  return r != null;
}

Future<String?> pickBackup() async {
  final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json'], dialogTitle: 'Choose a Music Me backup');
  if (f == null) return null;
  return utf8.decode(await f.readAsBytes());
}
