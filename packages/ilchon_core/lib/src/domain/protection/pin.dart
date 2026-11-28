/// The 6-digit PIN: which ones are allowed and what a wrong one costs.
library;

/// Why a PIN cannot be used.
enum PinProblem {
  /// Not 6 ASCII digits, or 6 equal digits, or a run that goes up or down by one at every step.
  weak,
}

/// What is wrong with [pin] as a new PIN, or null when it is allowed. Full-width digits are not ASCII
/// digits. A run does not wrap around: `012345` and `987654` are runs, `890123` is not.
PinProblem? pinProblem(String pin) => throw UnimplementedError();

/// How long the next PIN try waits after [failures] wrong ones: nothing up to 4, then 30 seconds,
/// 1 minute, 5 minutes, 15 minutes, and 60 minutes from the ninth on.
Duration pinWaitAfter(int failures) => throw UnimplementedError();
