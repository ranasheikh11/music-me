import 'models/track.dart';

/// Royalty-free demo songs (SoundHelix) so the app plays out of the box,
/// with no scraping, keys or backend.
final List<Track> sampleCatalog = List.generate(12, (i) {
  final n = i + 1;
  return Track(
    id: 'demo_$n',
    title: 'SoundHelix Song $n',
    artist: 'T. Schürger',
    album: 'SoundHelix Demo',
    coverUrl: 'https://picsum.photos/seed/musicme$n/480/480',
    streamUrl: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-$n.mp3',
  );
});
