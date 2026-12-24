import 'package:flutter_test/flutter_test.dart';
import 'package:music_me/data/providers/audio_provider.dart';

void main() {
  test('engine failures are explained in plain words', () {
    expect(friendlyEngineError(Exception('ERROR: Sign in to confirm you’re not a bot')), contains('another network'));
    expect(friendlyEngineError(Exception('download failed (503)')), contains('Try again'));
    expect(friendlyEngineError(Exception('Operation not permitted')), contains('xattr'));
    expect(friendlyEngineError(Exception('weird thing')), 'Music engine problem: weird thing');
  });
}
