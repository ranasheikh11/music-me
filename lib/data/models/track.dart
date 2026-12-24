class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    this.album = '',
    this.durationMs = 0,
    this.coverUrl,
    this.streamUrl,
    this.youtubeId,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final String? coverUrl;

  /// Direct audio URL (demo / local sources). If null, a resolver finds one.
  final String? streamUrl;
  final String? youtubeId;

  Duration get duration => Duration(milliseconds: durationMs);

  /// Stable hue (sky range: cyan → blue) used for generated cover art.
  double get hue => 185 + (id.hashCode.abs() % 55);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'durationMs': durationMs,
        'coverUrl': coverUrl,
        'streamUrl': streamUrl,
        'youtubeId': youtubeId,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        title: j['title'] as String,
        artist: j['artist'] as String? ?? '',
        album: j['album'] as String? ?? '',
        durationMs: j['durationMs'] as int? ?? 0,
        coverUrl: j['coverUrl'] as String?,
        streamUrl: j['streamUrl'] as String?,
        youtubeId: j['youtubeId'] as String?,
      );

  @override
  bool operator ==(Object other) => other is Track && other.id == id;
  @override
  int get hashCode => id.hashCode;
}
