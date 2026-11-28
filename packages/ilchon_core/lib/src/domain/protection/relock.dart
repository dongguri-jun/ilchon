/// When the app covers the screen and locks again.
library;

import '../shared/instant.dart';

/// The two waits the app is asked to run.
enum RelockTimer {
  /// The auto-lock time, counted while the page is out of view.
  lock,

  /// How long the cover waits for focus after a return.
  focus,
}

/// Something that happened to the page.
sealed class RelockEvent {
  const RelockEvent();
}

/// The page went out of view.
final class RelockHide extends RelockEvent {
  /// The page went out of view.
  const RelockHide();
}

/// The page is in view again.
final class RelockShow extends RelockEvent {
  /// The page is in view again.
  const RelockShow();
}

/// The window lost focus.
final class RelockBlur extends RelockEvent {
  /// The window lost focus.
  const RelockBlur();
}

/// The window has focus again.
final class RelockFocus extends RelockEvent {
  /// The window has focus again.
  const RelockFocus();
}

/// A click, or Enter or Space on a control: it may open a system sheet.
final class RelockTap extends RelockEvent {
  /// A tap; [handsOff] when it follows a link to another app.
  const RelockTap({this.handsOff = false});

  /// The tapped link leaves for another app, so a blur right after it is leaving.
  final bool handsOff;
}

/// A touch or press anywhere in the page, scrolls included.
final class RelockTouch extends RelockEvent {
  /// A touch or press.
  const RelockTouch();
}

/// A wait that [RelockSetTimer] asked for has run out.
final class RelockTimerFired extends RelockEvent {
  /// [timer] has run out.
  const RelockTimerFired(this.timer);

  /// Which wait ran out.
  final RelockTimer timer;
}

/// How things stand at the moment of an event.
final class RelockConditions {
  /// The conditions at [now].
  const RelockConditions({
    required this.now,
    required this.armed,
    required this.hidden,
    required this.focused,
    required this.blurCovers,
    this.lockAfter = const Duration(minutes: 5),
  });

  /// The wall clock, which runs on while the device sleeps.
  final Instant now;

  /// A key is in memory behind a passkey or PIN lock.
  final bool armed;

  /// The auto-lock time chosen now.
  final Duration lockAfter;

  /// The page is out of view.
  final bool hidden;

  /// The page has input focus.
  final bool focused;

  /// A window blur covers the screen (touch devices).
  final bool blurCovers;
}

/// What is remembered between events. `const RelockState()` is the state of a freshly opened app.
final class RelockState {
  /// A state; every argument defaults to the freshly opened app.
  const RelockState({
    this.hiddenAt,
    this.coverAwaitsFocus = false,
    this.locked = false,
    this.lastTap,
    this.timers = const {},
  });

  /// When the page went out of view while armed; null when in view or not armed.
  final Instant? hiddenAt;

  /// The cover is on for a blur or a return, so focus or a touch takes it off.
  final bool coverAwaitsFocus;

  /// The lock was asked for; no later event does anything.
  final bool locked;

  /// The last tap that starts the grace for system sheets.
  final Instant? lastTap;

  /// The waits that were set and have neither run out nor been cancelled.
  final Set<RelockTimer> timers;
}

/// Something the app must do.
sealed class RelockEffect {
  const RelockEffect();
}

/// Cover the screen and reload locked.
final class RelockLock extends RelockEffect {
  /// Lock now.
  const RelockLock();
}

/// Put the opaque cover over the app; doing it twice is the same as once.
final class RelockCover extends RelockEffect {
  /// Cover the app.
  const RelockCover();
}

/// Take the cover off; doing it twice is the same as once.
final class RelockUncover extends RelockEffect {
  /// Uncover the app.
  const RelockUncover();
}

/// Start a wait.
final class RelockSetTimer extends RelockEffect {
  /// Run [timer] for [after].
  const RelockSetTimer(this.timer, this.after);

  /// Which wait.
  final RelockTimer timer;

  /// How long it runs.
  final Duration after;
}

/// Stop a wait that has not run out.
final class RelockCancelTimer extends RelockEffect {
  /// Stop [timer].
  const RelockCancelTimer(this.timer);

  /// Which wait.
  final RelockTimer timer;
}

/// The state after an event, and what to do, in order.
typedef RelockStep = ({RelockState state, List<RelockEffect> effects});

/// What [event] does to [state] under [conditions].
RelockStep relockStep(RelockState state, RelockEvent event, RelockConditions conditions) => throw UnimplementedError();
