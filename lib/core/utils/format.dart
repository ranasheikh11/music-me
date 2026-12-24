import '../../data/models/track.dart';

String formatDuration(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 5) return 'Still up? Good night';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  if (h < 21) return 'Good evening';
  return 'Good night';
}

String formatClock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour >= 12 ? 'PM' : 'AM'}';
}

final _junkWord = RegExp(r'official|video|audio|lyric|visuali[sz]er|\b4k\b|\bhd\b|\bhq\b|full song|\bmv\b|remaster|out now|premiere', caseSensitive: false);

String cleanArtist(String a) => a.replaceAll(RegExp(r'\s*-\s*Topic$|VEVO$', caseSensitive: false), '').trim();

/// "Ed Sheeran - Perfect (Official Music Video) | Vevo" -> "Perfect"
String cleanTitle(String title, String artist) {
  var t = title.replaceAllMapped(RegExp(r'[\(\[][^\)\]]*[\)\]]'), (m) => _junkWord.hasMatch(m[0]!) ? '' : m[0]!);
  t = t.split(RegExp(r'\s+[|\u2502\uff5c]\s+')).first;
  final a = cleanArtist(artist);
  if (a.isNotEmpty) t = t.replaceFirst(RegExp('^${RegExp.escape(a)}\\s*[-\u2013:]\\s*', caseSensitive: false), '');
  t = t.replaceAll(RegExp(r'\s{2,}'), ' ').replaceAll(RegExp(r'[\s\-\u2013|]+$'), '').trim();
  return t.isEmpty ? title : t;
}

extension TrackDisplay on Track {
  String get displayTitle => cleanTitle(title, artist);
  String get displayArtist => cleanArtist(artist);
}
