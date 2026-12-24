// yt-dlp can only run on desktop; the web build gets an inert stand-in.
export 'ytdlp_stub.dart' if (dart.library.io) 'ytdlp_io.dart';
export 'ytdlp_state.dart';
