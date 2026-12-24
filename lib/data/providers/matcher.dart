import '../models/track.dart';

final _tokenSplit = RegExp(r'[^a-z0-9]+');
const _noise = {'official', 'audio', 'video', 'lyrics', 'lyric', 'hd', 'hq', 'music', 'feat', 'ft', 'the', 'a'};
const _bad = ['live', 'remix', 'karaoke', 'cover', '1 hour', '10 hours', 'loop', 'slowed', 'reverb', 'nightcore', 'sped up'];

Set<String> _tokens(String s) =>
    s.toLowerCase().split(_tokenSplit).where((t) => t.isNotEmpty && !_noise.contains(t)).toSet();

/// Scores how well [cand] matches [wanted] (higher is better).
/// Title/artist overlap + duration tolerance + penalties for live/remix/loops.
double scoreCandidate(Track wanted, Track cand) {
  final wt = _tokens(wanted.title);
  final ct = _tokens('${cand.title} ${cand.artist}');
  var score = 0.0;
  if (wt.isNotEmpty) score += 5 * wt.intersection(ct).length / wt.length;
  final wa = _tokens(wanted.artist);
  if (wa.isNotEmpty) score += 3 * wa.intersection(ct).length / wa.length;

  if (wanted.durationMs > 0 && cand.durationMs > 0) {
    final diff = (wanted.durationMs - cand.durationMs).abs() / 1000;
    if (diff <= 3) {
      score += 3;
    } else if (diff <= 5) {
      score += 2;
    } else if (diff <= 15) {
      score += 0.5;
    } else {
      score -= 3;
    }
  }

  final wantedText = '${wanted.title} ${wanted.artist}'.toLowerCase();
  final candText = cand.title.toLowerCase();
  for (final b in _bad) {
    if (candText.contains(b) && !wantedText.contains(b)) score -= 3;
  }
  if (candText.contains('official audio') || cand.artist.toLowerCase().endsWith('- topic')) score += 1.5;
  return score;
}
