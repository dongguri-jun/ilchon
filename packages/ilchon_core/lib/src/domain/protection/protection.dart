/// The rules that protect the app on a device: which PINs are allowed, how long a wrong PIN costs, and
/// when the app covers the screen and locks again. Pure: the time and the state of the page are
/// arguments, and whatever the app must do comes back as values.
///
/// ```dart
/// // Before a new PIN is stored.
/// if (pinProblem('123456') != null) return; // ask for another one
///
/// // After the fifth wrong PIN in a row the next try waits 30 seconds.
/// final wait = pinWaitAfter(5);
///
/// // A tap on a `lightning:` link leaves for another app.
/// final leaving = handsOffHref('lightning:lnbc1...'); // true
///
/// // Keep one state, give every page event to relockStep, and carry out the effects in order.
/// var state = const RelockState();
/// final step = relockStep(
///   state,
///   const RelockHide(),
///   RelockConditions(now: now, armed: true, hidden: true, focused: false, blurCovers: true),
/// );
/// state = step.state;
/// for (final effect in step.effects) {
///   switch (effect) {
///     case RelockCover():
///       showCover();
///     case RelockUncover():
///       hideCover();
///     case RelockLock():
///       lock();
///     case RelockSetTimer(:final timer, :final after):
///       // When it runs out, pass RelockTimerFired(timer) to relockStep.
///       startTimer(timer, after);
///     case RelockCancelTimer(:final timer):
///       stopTimer(timer);
///   }
/// }
/// ```
library;

export 'link.dart';
export 'pin.dart';
export 'relock.dart';
