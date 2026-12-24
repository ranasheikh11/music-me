import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Non-web platforms: nothing to do (desktop uses the native mini window).
bool get webPipSupported => false;

class WebPip {
  void open() {}
}

final webPipProvider = Provider<WebPip>((ref) => WebPip());
