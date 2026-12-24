/// Where the on-device music engine is in its set-up, for the first-run screen.
enum EngineStage { idle, checking, downloading, verifying, unpacking, warming, ready, error }

class EngineState {
  const EngineState(this.stage, {this.progress, this.error});
  final EngineStage stage;

  /// 0..1 while downloading (null when the size isn't known).
  final double? progress;

  /// Raw failure text when [stage] is [EngineStage.error].
  final String? error;
}
