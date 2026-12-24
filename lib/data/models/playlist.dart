import 'track.dart';

class Playlist {
  const Playlist({required this.id, required this.name, this.tracks = const [], this.imported = false});

  final String id;
  final String name;
  final List<Track> tracks;
  final bool imported;

  Playlist copyWith({String? name, List<Track>? tracks}) =>
      Playlist(id: id, name: name ?? this.name, tracks: tracks ?? this.tracks, imported: imported);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'imported': imported, 'tracks': tracks.map((t) => t.toJson()).toList()};

  factory Playlist.fromJson(Map<String, dynamic> j) => Playlist(
        id: j['id'] as String,
        name: j['name'] as String,
        imported: j['imported'] as bool? ?? false,
        tracks: (j['tracks'] as List? ?? []).map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );
}
