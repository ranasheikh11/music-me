import 'package:flutter/foundation.dart';

import '../data/models/track.dart';
import 'ytdlp_state.dart';

/// Web stand-in: yt-dlp needs a real computer to run on.
class YtDlp {
  YtDlp._();
  static final instance = YtDlp._();
  static bool get supported => false;

  final ValueNotifier<String> status = ValueNotifier('Not available in the browser');

  final ValueNotifier<EngineState> state = ValueNotifier(const EngineState(EngineStage.idle));

  Future<String> ensure() => Future.error(UnsupportedError('yt-dlp is desktop-only'));
  Future<void> update() => ensure();
  Future<Uri> audioUrl(String videoId) => Future.error(UnsupportedError('yt-dlp is desktop-only'));
  Future<({String title, List<Track> tracks})> playlist(String url, {int max = 200}) => Future.error(UnsupportedError('yt-dlp is desktop-only'));
}
