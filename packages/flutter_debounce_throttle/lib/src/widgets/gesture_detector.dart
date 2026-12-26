// Flutter widget for throttled gesture detection.
//
// Provides a drop-in replacement for GestureDetector with built-in throttling.

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';

/// Preset throttle durations for common display refresh rates.
///
/// Use these constants for better code readability and device compatibility.
class ThrottleDuration {
  /// Ultra smooth - 8ms (~120Hz displays)
  ///
  /// Ideal for:
  /// - iPad Pro with ProMotion (120Hz)
  /// - Samsung Galaxy S21+ (120Hz)
  /// - iPhone 13 Pro and newer (120Hz)
  /// - Premium Android flagships
  ///
  /// Use when: Gestures drive complex animations on high-end devices.
  static const Duration ultraSmooth = Duration(milliseconds: 8);

  /// Standard - 16ms (~60fps)
  ///
  /// Default choice for most applications. Works well on all devices.
  ///
  /// Use when: General-purpose gesture handling.
  static const Duration standard = Duration(milliseconds: 16);

  /// Conservative - 32ms (~30fps)
  ///
  /// Reduces CPU/GPU load on lower-end devices or complex computations.
  ///
  /// Use when:
  /// - Handling heavy computations in gesture callbacks
  /// - Supporting older/budget devices
  /// - Battery optimization is priority
  static const Duration conservative = Duration(milliseconds: 32);

  // Private constructor to prevent instantiation
  ThrottleDuration._();
}

/// Throttled gesture detector with full GestureDetector API support.
///
/// This widget wraps Flutter's [GestureDetector] and automatically throttles
/// all gesture callbacks to prevent rapid-fire events and improve UX.
///
/// **Key features:**
/// - Throttles discrete events (tap, long press, double tap) with configurable duration
/// - Throttles continuous events (pan, scale, drag) at 60fps by default for smooth animations
/// - Drop-in replacement for [GestureDetector] with identical API
/// - Automatic cleanup on dispose
/// - Separate throttling for different event types
/// - Skipped movement is merged into the next update, so deltas always add up
/// - Each discrete gesture is allowed or blocked as a whole, so `onTapDown`,
///   `onTapUp` and `onTap` of one tap always arrive together
///
/// **Event categories:**
/// 1. **Discrete events** (throttled with [discreteDuration]):
///    - onTap, onTapDown, onTapUp, onTapCancel
///    - onDoubleTap, onDoubleTapDown, onDoubleTapCancel
///    - onLongPress, onLongPressStart, onLongPressEnd, onLongPressCancel, etc.
///    - onSecondaryTap, onTertiaryTap
///
/// 2. **Continuous events** (throttled with [continuousDuration] at ~60fps):
///    - onPanUpdate, onScaleUpdate
///    - onHorizontalDragUpdate, onVerticalDragUpdate
///    - This prevents UI lag during fast gestures
///
/// **Example (Basic usage):**
/// ```dart
/// ThrottledGestureDetector(
///   onTap: () => print('Tapped!'),
///   onLongPress: () => showMenu(),
///   child: Container(
///     width: 200,
///     height: 100,
///     color: Colors.blue,
///     child: Center(child: Text('Tap me')),
///   ),
/// )
/// ```
///
/// **Example (Custom throttle durations):**
/// ```dart
/// ThrottledGestureDetector(
///   discreteDuration: Duration(milliseconds: 300),
///   continuousDuration: Duration(milliseconds: 32), // ~30fps
///   onTap: () => handleTap(),
///   onPanUpdate: (details) => updatePosition(details.delta),
///   child: MyWidget(),
/// )
/// ```
///
/// **Example (All gesture types):**
/// ```dart
/// ThrottledGestureDetector(
///   // Tap gestures
///   onTap: () => print('Tap'),
///   onTapDown: (details) => print('Tap down at ${details.localPosition}'),
///   onTapUp: (details) => print('Tap up'),
///   onTapCancel: () => print('Tap cancelled'),
///
///   // Double tap
///   onDoubleTap: () => print('Double tap'),
///
///   // Long press
///   onLongPress: () => print('Long press'),
///   onLongPressStart: (details) => print('Long press started'),
///   onLongPressEnd: (details) => print('Long press ended'),
///
///   // Pan gestures (drag in any direction)
///   onPanStart: (details) => print('Pan started'),
///   onPanUpdate: (details) => updatePosition(details.delta),
///   onPanEnd: (details) => print('Pan ended'),
///
///   // Scale gestures (pinch to zoom)
///   onScaleStart: (details) => print('Scale started'),
///   onScaleUpdate: (details) => updateScale(details.scale),
///   onScaleEnd: (details) => print('Scale ended'),
///
///   child: MyWidget(),
/// )
/// ```
///
/// **Important notes:**
/// - Continuous events (pan, scale, drag updates) use [HighFrequencyThrottler] for smooth 60fps
/// - If you need custom behavior, wrap individual callbacks with [ThrottledBuilder] instead
/// - This widget is safe to use with [ListView], [GridView], etc.
class ThrottledGestureDetector extends StatefulWidget {
  /// Throttle duration for discrete events (tap, long press, etc).
  ///
  /// Default: 500ms to prevent accidental double-taps.
  final Duration discreteDuration;

  /// Throttle duration for continuous events (pan, scale, drag).
  ///
  /// Controls the sampling rate for movement gestures, balancing smoothness
  /// and performance.
  ///
  /// **Device recommendations:**
  /// - **16ms (60fps)** - Default, works well for all devices
  /// - **8ms (120Hz)** - For high-refresh-rate displays (iPad Pro, flagship phones)
  /// - **32ms (30fps)** - For complex animations or lower-end devices
  ///
  /// **Example - Ultra smooth for premium devices:**
  /// ```dart
  /// ThrottledGestureDetector(
  ///   continuousDuration: ThrottleDuration.ultraSmooth, // 8ms
  ///   onPanUpdate: (details) => animateComplexWidget(details),
  ///   child: widget,
  /// )
  /// ```
  ///
  /// **Example - Conservative for compatibility:**
  /// ```dart
  /// ThrottledGestureDetector(
  ///   continuousDuration: ThrottleDuration.conservative, // 32ms
  ///   onPanUpdate: (details) => heavyComputation(details),
  ///   child: widget,
  /// )
  /// ```
  ///
  /// **Example - Device-adaptive:**
  /// ```dart
  /// final refreshRate = MediaQuery.of(context).devicePixelRatio >= 3.0 ? 120 : 60;
  /// final duration = Duration(milliseconds: (1000 / refreshRate).round());
  /// ```
  ///
  /// Default: 16ms (~60fps) for smooth animations.
  final Duration continuousDuration;

  /// The widget below this widget in the tree.
  final Widget child;

  /// Behavior for hit testing.
  final HitTestBehavior? behavior;

  /// Whether to exclude these gestures from the semantics tree.
  final bool excludeFromSemantics;

  /// Determines the way that drag start behavior is handled.
  final DragStartBehavior dragStartBehavior;

  // ========== TAP GESTURES ==========

  /// A tap has occurred.
  final VoidCallback? onTap;

  /// A pointer has contacted the screen at a particular location.
  final GestureTapDownCallback? onTapDown;

  /// A pointer that will trigger a tap has stopped contacting the screen.
  final GestureTapUpCallback? onTapUp;

  /// The pointer that previously triggered [onTapDown] will not end up causing a tap.
  final VoidCallback? onTapCancel;

  /// A secondary tap has occurred (e.g., right-click).
  final VoidCallback? onSecondaryTap;

  /// A pointer has contacted the screen for a secondary tap.
  final GestureTapDownCallback? onSecondaryTapDown;

  /// A pointer for a secondary tap has stopped contacting the screen.
  final GestureTapUpCallback? onSecondaryTapUp;

  /// A secondary tap cancelled.
  final VoidCallback? onSecondaryTapCancel;

  /// A tertiary tap has occurred (e.g., middle-click).
  final GestureTapDownCallback? onTertiaryTapDown;

  /// A pointer has contacted the screen for a tertiary tap.
  final GestureTapUpCallback? onTertiaryTapUp;

  /// A tertiary tap cancelled.
  final VoidCallback? onTertiaryTapCancel;

  // ========== DOUBLE TAP GESTURES ==========

  /// The user has tapped the screen twice in quick succession.
  final VoidCallback? onDoubleTap;

  /// A pointer has contacted the screen for a double tap.
  final GestureTapDownCallback? onDoubleTapDown;

  /// The pointer that previously triggered [onDoubleTapDown] was cancelled.
  final VoidCallback? onDoubleTapCancel;

  // ========== LONG PRESS GESTURES ==========

  /// A long press has occurred.
  final VoidCallback? onLongPress;

  /// A long press has started.
  final GestureLongPressStartCallback? onLongPressStart;

  /// A pointer is moving after the long press.
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;

  /// The pointer is no longer in contact with the screen.
  final GestureLongPressUpCallback? onLongPressUp;

  /// A long press has ended.
  final GestureLongPressEndCallback? onLongPressEnd;

  /// The pointer that previously triggered [onLongPressStart] was cancelled.
  final VoidCallback? onLongPressCancel;

  /// A secondary long press has occurred.
  final VoidCallback? onSecondaryLongPress;

  /// A secondary long press has started.
  final GestureLongPressStartCallback? onSecondaryLongPressStart;

  /// A pointer is moving after the secondary long press.
  final GestureLongPressMoveUpdateCallback? onSecondaryLongPressMoveUpdate;

  /// The pointer for a secondary long press is no longer in contact with the screen.
  final GestureLongPressUpCallback? onSecondaryLongPressUp;

  /// A secondary long press has ended.
  final GestureLongPressEndCallback? onSecondaryLongPressEnd;

  /// A secondary long press cancelled.
  final VoidCallback? onSecondaryLongPressCancel;

  // ========== VERTICAL DRAG GESTURES ==========

  /// A pointer has contacted the screen and might begin to move vertically.
  final GestureDragDownCallback? onVerticalDragDown;

  /// A pointer has contacted the screen and has begun to move vertically.
  final GestureDragStartCallback? onVerticalDragStart;

  /// A pointer is moving vertically.
  final GestureDragUpdateCallback? onVerticalDragUpdate;

  /// A pointer is no longer in contact with the screen (vertical drag ended).
  final GestureDragEndCallback? onVerticalDragEnd;

  /// The pointer that previously triggered [onVerticalDragStart] was cancelled.
  final VoidCallback? onVerticalDragCancel;

  // ========== HORIZONTAL DRAG GESTURES ==========

  /// A pointer has contacted the screen and might begin to move horizontally.
  final GestureDragDownCallback? onHorizontalDragDown;

  /// A pointer has contacted the screen and has begun to move horizontally.
  final GestureDragStartCallback? onHorizontalDragStart;

  /// A pointer is moving horizontally.
  final GestureDragUpdateCallback? onHorizontalDragUpdate;

  /// A pointer is no longer in contact with the screen (horizontal drag ended).
  final GestureDragEndCallback? onHorizontalDragEnd;

  /// The pointer that previously triggered [onHorizontalDragStart] was cancelled.
  final VoidCallback? onHorizontalDragCancel;

  // ========== PAN GESTURES ==========

  /// A pointer has contacted the screen and might begin to move.
  final GestureDragDownCallback? onPanDown;

  /// A pointer has contacted the screen and has begun to move.
  final GestureDragStartCallback? onPanStart;

  /// A pointer is moving.
  final GestureDragUpdateCallback? onPanUpdate;

  /// A pointer is no longer in contact with the screen (pan ended).
  final GestureDragEndCallback? onPanEnd;

  /// The pointer that previously triggered [onPanStart] was cancelled.
  final VoidCallback? onPanCancel;

  // ========== SCALE GESTURES ==========

  /// The pointers in contact with the screen have established a focal point and initial scale.
  final GestureScaleStartCallback? onScaleStart;

  /// The pointers in contact with the screen have changed scale/rotation.
  final GestureScaleUpdateCallback? onScaleUpdate;

  /// The pointers in contact with the screen are no longer in contact with the screen.
  final GestureScaleEndCallback? onScaleEnd;

  // ========== FORCE PRESS GESTURES ==========

  /// A pointer has pressed with sufficient force to initiate a force press.
  final GestureForcePressStartCallback? onForcePressStart;

  /// A pointer is in contact with the screen and pressing with sufficient force.
  final GestureForcePressPeakCallback? onForcePressPeak;

  /// A pointer's force level has changed while in contact with the screen.
  final GestureForcePressUpdateCallback? onForcePressUpdate;

  /// The pointer is no longer in contact with the screen.
  final GestureForcePressEndCallback? onForcePressEnd;

  const ThrottledGestureDetector({
    super.key,
    required this.child,
    this.discreteDuration = const Duration(milliseconds: 500),
    this.continuousDuration = const Duration(milliseconds: 16),
    this.behavior,
    this.excludeFromSemantics = false,
    this.dragStartBehavior = DragStartBehavior.start,
    // Tap gestures
    this.onTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.onSecondaryTap,
    this.onSecondaryTapDown,
    this.onSecondaryTapUp,
    this.onSecondaryTapCancel,
    this.onTertiaryTapDown,
    this.onTertiaryTapUp,
    this.onTertiaryTapCancel,
    // Double tap
    this.onDoubleTap,
    this.onDoubleTapDown,
    this.onDoubleTapCancel,
    // Long press
    this.onLongPress,
    this.onLongPressStart,
    this.onLongPressMoveUpdate,
    this.onLongPressUp,
    this.onLongPressEnd,
    this.onLongPressCancel,
    this.onSecondaryLongPress,
    this.onSecondaryLongPressStart,
    this.onSecondaryLongPressMoveUpdate,
    this.onSecondaryLongPressUp,
    this.onSecondaryLongPressEnd,
    this.onSecondaryLongPressCancel,
    // Vertical drag
    this.onVerticalDragDown,
    this.onVerticalDragStart,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
    this.onVerticalDragCancel,
    // Horizontal drag
    this.onHorizontalDragDown,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
    this.onHorizontalDragCancel,
    // Pan
    this.onPanDown,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
    this.onPanCancel,
    // Scale
    this.onScaleStart,
    this.onScaleUpdate,
    this.onScaleEnd,
    // Force press
    this.onForcePressStart,
    this.onForcePressPeak,
    this.onForcePressUpdate,
    this.onForcePressEnd,
  });

  @override
  State<ThrottledGestureDetector> createState() =>
      _ThrottledGestureDetectorState();
}

/// Admits or blocks one kind of discrete gesture as a whole.
///
/// The decision is made when a gesture begins and applies to every callback of
/// that gesture, so handlers always see matching down/up or start/end pairs.
/// The throttle window starts when an admitted gesture completes; a cancelled
/// gesture does not start one.
class _GestureGate {
  _GestureGate(Duration duration) : _window = Throttler(duration: duration);

  final Throttler _window;
  bool _admitted = true;

  set duration(Duration value) => _window.duration = value;

  void begin() => _admitted = !_window.isThrottled;

  void complete() {
    if (_admitted) _window.call(() {});
  }

  void run(VoidCallback? callback) {
    if (_admitted) callback?.call();
  }

  /// Runs a cancel callback, unless the gesture it belongs to was blocked.
  void cancel(VoidCallback? callback) {
    run(callback);
    _admitted = true;
  }

  void dispose() => _window.dispose();
}

/// Throttles the updates of one movement gesture without losing distance.
///
/// Skipped updates are merged into the next one that is delivered, so the sum
/// of the reported deltas always matches the real movement. Whatever is still
/// held back when the gesture ends is delivered right before the end callback.
class _MovementThrottle<D> {
  _MovementThrottle(this._merge);

  final D Function(D skipped, D next) _merge;
  D? _skipped;

  void update(HighFrequencyThrottler throttler, D details, void Function(D) f) {
    final skipped = _skipped;
    final merged = skipped == null ? details : _merge(skipped, details);
    _skipped = merged;
    throttler.call(() {
      _skipped = null;
      f(merged);
    });
  }

  void flush(void Function(D)? f) {
    final skipped = _skipped;
    _skipped = null;
    if (skipped != null) f?.call(skipped);
  }

  void clear() => _skipped = null;
}

DragUpdateDetails _mergeDrag(DragUpdateDetails a, DragUpdateDetails b) {
  final primaryA = a.primaryDelta;
  final primaryB = b.primaryDelta;
  return DragUpdateDetails(
    sourceTimeStamp: b.sourceTimeStamp,
    delta: a.delta + b.delta,
    primaryDelta:
        primaryA == null || primaryB == null ? null : primaryA + primaryB,
    globalPosition: b.globalPosition,
    localPosition: b.localPosition,
  );
}

ScaleUpdateDetails _mergeScale(ScaleUpdateDetails a, ScaleUpdateDetails b) =>
    ScaleUpdateDetails(
      focalPoint: b.focalPoint,
      localFocalPoint: b.localFocalPoint,
      scale: b.scale,
      horizontalScale: b.horizontalScale,
      verticalScale: b.verticalScale,
      rotation: b.rotation,
      pointerCount: b.pointerCount,
      focalPointDelta: a.focalPointDelta + b.focalPointDelta,
      sourceTimeStamp: b.sourceTimeStamp,
    );

class _ThrottledGestureDetectorState extends State<ThrottledGestureDetector> {
  // One gate per gesture kind: a tap-down that turns into a long press must not
  // use up the long press's window.
  late final _GestureGate _tap = _GestureGate(widget.discreteDuration);
  late final _GestureGate _secondaryTap = _GestureGate(widget.discreteDuration);
  late final _GestureGate _tertiaryTap = _GestureGate(widget.discreteDuration);
  late final _GestureGate _doubleTap = _GestureGate(widget.discreteDuration);
  late final _GestureGate _longPress = _GestureGate(widget.discreteDuration);
  late final _GestureGate _secondaryLongPress =
      _GestureGate(widget.discreteDuration);
  late final _GestureGate _forcePress = _GestureGate(widget.discreteDuration);

  late final List<_GestureGate> _gates = [
    _tap,
    _secondaryTap,
    _tertiaryTap,
    _doubleTap,
    _longPress,
    _secondaryLongPress,
    _forcePress,
  ];

  final _verticalDrag = _MovementThrottle(_mergeDrag);
  final _horizontalDrag = _MovementThrottle(_mergeDrag);
  final _pan = _MovementThrottle(_mergeDrag);
  final _scale = _MovementThrottle(_mergeScale);

  /// High-frequency throttler for continuous events (pan, scale, drag).
  late HighFrequencyThrottler _continuousThrottler;

  @override
  void initState() {
    super.initState();
    _continuousThrottler =
        HighFrequencyThrottler(duration: widget.continuousDuration);
  }

  @override
  void didUpdateWidget(ThrottledGestureDetector oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Applies to the next window; one that is already running keeps its length.
    if (oldWidget.discreteDuration != widget.discreteDuration) {
      for (final gate in _gates) {
        gate.duration = widget.discreteDuration;
      }
    }

    if (oldWidget.continuousDuration != widget.continuousDuration) {
      _continuousThrottler.dispose();
      _continuousThrottler =
          HighFrequencyThrottler(duration: widget.continuousDuration);
    }
  }

  @override
  void dispose() {
    for (final gate in _gates) {
      gate.dispose();
    }
    _continuousThrottler.dispose();
    super.dispose();
  }

  /// Throttles updates that carry absolute values only, so skipping is safe.
  void Function(D)? _wrapContinuous<D>(
    void Function(D)? callback, {
    required _GestureGate gate,
  }) {
    if (callback == null) return null;
    return (details) =>
        _continuousThrottler.call(() => gate.run(() => callback(details)));
  }

  void Function(D)? _wrapMovement<D>(
    _MovementThrottle<D> movement,
    void Function(D)? callback,
  ) {
    if (callback == null) return null;
    return (details) =>
        movement.update(_continuousThrottler, details, callback);
  }

  /// Delivers held-back movement before [onEnd].
  void Function(E)? _wrapEnd<D, E>(
    _MovementThrottle<D> movement,
    void Function(D)? onUpdate,
    void Function(E)? onEnd,
  ) {
    if (onUpdate == null) return onEnd;
    return (details) {
      movement.flush(onUpdate);
      onEnd?.call(details);
    };
  }

  VoidCallback? _wrapDragCancel(
    _MovementThrottle<DragUpdateDetails> movement,
    GestureDragUpdateCallback? onUpdate,
    VoidCallback? onCancel,
  ) {
    if (onUpdate == null) return onCancel;
    return () {
      movement.clear();
      onCancel?.call();
    };
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    // The begin/complete callbacks of a gesture are registered whenever any
    // handler of that gesture is set, because the gate depends on them.
    final hasTap = w.onTap != null ||
        w.onTapDown != null ||
        w.onTapUp != null ||
        w.onTapCancel != null;
    final hasSecondaryTap = w.onSecondaryTap != null ||
        w.onSecondaryTapDown != null ||
        w.onSecondaryTapUp != null ||
        w.onSecondaryTapCancel != null;
    final hasTertiaryTap = w.onTertiaryTapDown != null ||
        w.onTertiaryTapUp != null ||
        w.onTertiaryTapCancel != null;
    final hasDoubleTap = w.onDoubleTap != null ||
        w.onDoubleTapDown != null ||
        w.onDoubleTapCancel != null;
    final hasLongPress = w.onLongPress != null ||
        w.onLongPressStart != null ||
        w.onLongPressMoveUpdate != null ||
        w.onLongPressUp != null ||
        w.onLongPressEnd != null;
    final hasSecondaryLongPress = w.onSecondaryLongPress != null ||
        w.onSecondaryLongPressStart != null ||
        w.onSecondaryLongPressMoveUpdate != null ||
        w.onSecondaryLongPressUp != null ||
        w.onSecondaryLongPressEnd != null;
    final hasForcePress = w.onForcePressStart != null ||
        w.onForcePressPeak != null ||
        w.onForcePressUpdate != null ||
        w.onForcePressEnd != null;

    return GestureDetector(
      behavior: w.behavior,
      excludeFromSemantics: w.excludeFromSemantics,
      dragStartBehavior: w.dragStartBehavior,
      // Tap: down -> (up -> tap) | cancel
      onTapDown: !hasTap
          ? null
          : (details) {
              _tap.begin();
              _tap.run(() => w.onTapDown?.call(details));
            },
      onTapUp: !hasTap
          ? null
          : (details) {
              _tap.complete();
              _tap.run(() => w.onTapUp?.call(details));
            },
      onTap: w.onTap == null ? null : () => _tap.run(w.onTap),
      onTapCancel: !hasTap ? null : () => _tap.cancel(w.onTapCancel),
      // Secondary tap: down -> (up -> tap) | cancel
      onSecondaryTapDown: !hasSecondaryTap
          ? null
          : (details) {
              _secondaryTap.begin();
              _secondaryTap.run(() => w.onSecondaryTapDown?.call(details));
            },
      onSecondaryTapUp: !hasSecondaryTap
          ? null
          : (details) {
              _secondaryTap.complete();
              _secondaryTap.run(() => w.onSecondaryTapUp?.call(details));
            },
      onSecondaryTap: w.onSecondaryTap == null
          ? null
          : () => _secondaryTap.run(w.onSecondaryTap),
      onSecondaryTapCancel: !hasSecondaryTap
          ? null
          : () => _secondaryTap.cancel(w.onSecondaryTapCancel),
      // Tertiary tap: down -> up | cancel
      onTertiaryTapDown: !hasTertiaryTap
          ? null
          : (details) {
              _tertiaryTap.begin();
              _tertiaryTap.run(() => w.onTertiaryTapDown?.call(details));
            },
      onTertiaryTapUp: !hasTertiaryTap
          ? null
          : (details) {
              _tertiaryTap.complete();
              _tertiaryTap.run(() => w.onTertiaryTapUp?.call(details));
            },
      onTertiaryTapCancel: !hasTertiaryTap
          ? null
          : () => _tertiaryTap.cancel(w.onTertiaryTapCancel),
      // Double tap: second down -> double tap | cancel
      onDoubleTapDown: !hasDoubleTap
          ? null
          : (details) {
              _doubleTap.begin();
              _doubleTap.run(() => w.onDoubleTapDown?.call(details));
            },
      onDoubleTap: !hasDoubleTap
          ? null
          : () {
              _doubleTap.complete();
              _doubleTap.run(w.onDoubleTap);
            },
      onDoubleTapCancel:
          !hasDoubleTap ? null : () => _doubleTap.cancel(w.onDoubleTapCancel),
      // Long press: start -> press -> moves -> end -> up. Cancel is only
      // reported before the start, so there is nothing to pair it with.
      onLongPressStart: !hasLongPress
          ? null
          : (details) {
              _longPress.begin();
              _longPress.run(() => w.onLongPressStart?.call(details));
            },
      onLongPress:
          w.onLongPress == null ? null : () => _longPress.run(w.onLongPress),
      onLongPressMoveUpdate:
          _wrapContinuous(w.onLongPressMoveUpdate, gate: _longPress),
      onLongPressEnd: !hasLongPress
          ? null
          : (details) {
              _longPress.complete();
              _longPress.run(() => w.onLongPressEnd?.call(details));
            },
      onLongPressUp: w.onLongPressUp == null
          ? null
          : () => _longPress.run(w.onLongPressUp),
      onLongPressCancel: w.onLongPressCancel,
      // Secondary long press: same order as the primary one
      onSecondaryLongPressStart: !hasSecondaryLongPress
          ? null
          : (details) {
              _secondaryLongPress.begin();
              _secondaryLongPress
                  .run(() => w.onSecondaryLongPressStart?.call(details));
            },
      onSecondaryLongPress: w.onSecondaryLongPress == null
          ? null
          : () => _secondaryLongPress.run(w.onSecondaryLongPress),
      onSecondaryLongPressMoveUpdate: _wrapContinuous(
        w.onSecondaryLongPressMoveUpdate,
        gate: _secondaryLongPress,
      ),
      onSecondaryLongPressEnd: !hasSecondaryLongPress
          ? null
          : (details) {
              _secondaryLongPress.complete();
              _secondaryLongPress
                  .run(() => w.onSecondaryLongPressEnd?.call(details));
            },
      onSecondaryLongPressUp: w.onSecondaryLongPressUp == null
          ? null
          : () => _secondaryLongPress.run(w.onSecondaryLongPressUp),
      onSecondaryLongPressCancel: w.onSecondaryLongPressCancel,
      // Vertical drag (no throttle start/end, throttle update)
      onVerticalDragDown: w.onVerticalDragDown,
      onVerticalDragStart: w.onVerticalDragStart,
      onVerticalDragUpdate:
          _wrapMovement(_verticalDrag, w.onVerticalDragUpdate),
      onVerticalDragEnd:
          _wrapEnd(_verticalDrag, w.onVerticalDragUpdate, w.onVerticalDragEnd),
      onVerticalDragCancel: _wrapDragCancel(
          _verticalDrag, w.onVerticalDragUpdate, w.onVerticalDragCancel),
      // Horizontal drag (no throttle start/end, throttle update)
      onHorizontalDragDown: w.onHorizontalDragDown,
      onHorizontalDragStart: w.onHorizontalDragStart,
      onHorizontalDragUpdate:
          _wrapMovement(_horizontalDrag, w.onHorizontalDragUpdate),
      onHorizontalDragEnd: _wrapEnd(
          _horizontalDrag, w.onHorizontalDragUpdate, w.onHorizontalDragEnd),
      onHorizontalDragCancel: _wrapDragCancel(
          _horizontalDrag, w.onHorizontalDragUpdate, w.onHorizontalDragCancel),
      // Pan (no throttle start/end, throttle update)
      onPanDown: w.onPanDown,
      onPanStart: w.onPanStart,
      onPanUpdate: _wrapMovement(_pan, w.onPanUpdate),
      onPanEnd: _wrapEnd(_pan, w.onPanUpdate, w.onPanEnd),
      onPanCancel: _wrapDragCancel(_pan, w.onPanUpdate, w.onPanCancel),
      // Scale (no throttle start/end, throttle update)
      onScaleStart: w.onScaleStart,
      onScaleUpdate: _wrapMovement(_scale, w.onScaleUpdate),
      onScaleEnd: _wrapEnd(_scale, w.onScaleUpdate, w.onScaleEnd),
      // Force press: start -> peak/updates -> end
      onForcePressStart: !hasForcePress
          ? null
          : (details) {
              _forcePress.begin();
              _forcePress.run(() => w.onForcePressStart?.call(details));
            },
      onForcePressPeak: w.onForcePressPeak == null
          ? null
          : (details) =>
              _forcePress.run(() => w.onForcePressPeak!.call(details)),
      onForcePressUpdate:
          _wrapContinuous(w.onForcePressUpdate, gate: _forcePress),
      onForcePressEnd: !hasForcePress
          ? null
          : (details) {
              _forcePress.complete();
              _forcePress.run(() => w.onForcePressEnd?.call(details));
            },
      child: w.child,
    );
  }
}
