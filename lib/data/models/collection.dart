enum CollectionKind { album, playlist, artist }

/// Something you open to find songs inside: an album, a public playlist or an artist.
class Collection {
  const Collection({required this.id, required this.title, required this.subtitle, required this.kind, this.coverUrl, this.count = 0});

  final String id; // YouTube playlist id, or channel id for artists
  final String title;
  final String subtitle;
  final CollectionKind kind;
  final String? coverUrl;
  final int count;

  String get playlistUrl => 'https://www.youtube.com/playlist?list=$id';

  @override
  bool operator ==(Object other) => other is Collection && other.id == id && other.kind == kind;

  @override
  int get hashCode => Object.hash(id, kind);
}
