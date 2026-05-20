import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

class GlobalGestureController {
  GlobalGestureController({
    required this.onSingleTap,
    required this.onDoubleTap,
    required this.onTripleTap,
    required this.onLongPress,
    required this.onSwipeRight,
    required this.onSwipeUp,
    required this.onSwipeDown,
    this.tapTimeout = const Duration(milliseconds: 320),
    this.cooldown = const Duration(milliseconds: 350),
    this.horizontalSwipeVelocity = 600,
    this.verticalSwipeVelocity = 600,
  });

  final VoidCallback onSingleTap;
  final VoidCallback onDoubleTap;
  final VoidCallback onTripleTap;
  final VoidCallback onLongPress;
  final VoidCallback onSwipeRight;
  final VoidCallback onSwipeUp;
  final VoidCallback onSwipeDown;

  final Duration tapTimeout;
  final Duration cooldown;
  final double horizontalSwipeVelocity;
  final double verticalSwipeVelocity;

  int _tapCount = 0;
  Timer? _tapTimer;
  DateTime _lastAction = DateTime.fromMillisecondsSinceEpoch(0);

  void dispose() {
    _tapTimer?.cancel();
  }

  void handleTap() {
    if (_isCoolingDown()) return;
    _tapCount += 1;
    _tapTimer?.cancel();
    _tapTimer = Timer(tapTimeout, _flushTap);
  }

  void handleLongPress() {
    if (_isCoolingDown()) return;
    _trigger(onLongPress, 'LONG_PRESS');
  }

  void handleHorizontalDragEnd(DragEndDetails details) {
    if (_isCoolingDown()) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    if (velocity >= horizontalSwipeVelocity) {
      _trigger(onSwipeRight, 'SWIPE_RIGHT');
    }
  }

  void handleVerticalDragEnd(DragEndDetails details) {
    if (_isCoolingDown()) return;
    final velocity = details.velocity.pixelsPerSecond.dy;
    if (velocity <= -verticalSwipeVelocity) {
      _trigger(onSwipeUp, 'SWIPE_UP');
    } else if (velocity >= verticalSwipeVelocity) {
      _trigger(onSwipeDown, 'SWIPE_DOWN');
    }
  }

  bool _isCoolingDown() {
    final now = DateTime.now();
    return now.difference(_lastAction) < cooldown;
  }

  void _flushTap() {
    final count = _tapCount;
    _tapCount = 0;
    if (count <= 0) return;
    if (count == 1) {
      _trigger(onSingleTap, 'SINGLE_TAP');
    } else if (count == 2) {
      _trigger(onDoubleTap, 'DOUBLE_TAP');
    } else {
      _trigger(onTripleTap, 'TRIPLE_TAP');
    }
  }

  void _trigger(VoidCallback callback, String label) {
    _lastAction = DateTime.now();
    debugPrint('GESTURE -> $label');
    callback();
  }
}
