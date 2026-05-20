import 'package:flutter/material.dart';

class AccessibleAudioBubble extends StatefulWidget {
  final String label;
  final String semanticsLabel;
  final String semanticsHint;
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final bool isLoading;
  final bool hasError;
  final double speed;
  final VoidCallback onSingleTap;
  final VoidCallback onDoubleTap;
  final VoidCallback onLongPress;
  final VoidCallback onStop;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<double> onSpeedChange;
  final VoidCallback onRetry;

  const AccessibleAudioBubble({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.semanticsHint,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.isLoading,
    required this.hasError,
    required this.speed,
    required this.onSingleTap,
    required this.onDoubleTap,
    required this.onLongPress,
    required this.onStop,
    required this.onSeek,
    required this.onSpeedChange,
    required this.onRetry,
  });

  @override
  State<AccessibleAudioBubble> createState() => _AccessibleAudioBubbleState();
}

class _AccessibleAudioBubbleState extends State<AccessibleAudioBubble> {
  final Set<int> _activePointers = <int>{};
  DateTime? _twoFingerDownAt;
  DateTime? _lastTwoFingerTap;
  double _horizontalAccumulator = 0;
  double _verticalAccumulator = 0;

  static const double _pixelsPerSecond = 12;
  static const double _swipeThreshold = 24;

  void _registerTwoFingerTap() {
    final now = DateTime.now();
    if (_lastTwoFingerTap != null &&
        now.difference(_lastTwoFingerTap!) <
            const Duration(milliseconds: 350)) {
      _lastTwoFingerTap = null;
      widget.onStop();
      return;
    }
    _lastTwoFingerTap = now;
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    if (_activePointers.length == 2) {
      _twoFingerDownAt = DateTime.now();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    _activePointers.remove(event.pointer);
    if (_twoFingerDownAt != null && _activePointers.isEmpty) {
      final elapsed = DateTime.now().difference(_twoFingerDownAt!);
      if (elapsed < const Duration(milliseconds: 260)) {
        _registerTwoFingerTap();
      }
      _twoFingerDownAt = null;
    }
  }

  void _handleHorizontalDrag(DragUpdateDetails details) {
    _horizontalAccumulator += details.delta.dx;
    if (_horizontalAccumulator.abs() < _swipeThreshold) return;

    final secondsDelta = _horizontalAccumulator / _pixelsPerSecond;
    final offset = Duration(
      milliseconds: (secondsDelta * 1000).round(),
    );
    widget.onSeek(offset);
    _horizontalAccumulator = 0;
  }

  void _handleVerticalDrag(DragUpdateDetails details) {
    _verticalAccumulator += details.delta.dy;
    if (_verticalAccumulator.abs() < _swipeThreshold) return;

    final delta = _verticalAccumulator < 0 ? 0.25 : -0.25;
    widget.onSpeedChange(delta);
    _verticalAccumulator = 0;
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.duration.inMilliseconds == 0
        ? 0.0
        : (widget.position.inMilliseconds / widget.duration.inMilliseconds)
            .clamp(0.0, 1.0);
    final durationLabel = _formatDuration(widget.duration);
    final positionLabel = _formatDuration(widget.position);

    return Listener(
      onPointerDown: _handlePointerDown,
      onPointerUp: _handlePointerUp,
      child: Semantics(
        label: widget.semanticsLabel,
        hint: widget.semanticsHint,
        button: true,
        focusable: true,
        onTap: widget.onSingleTap,
        onLongPress: widget.onLongPress,
        child: GestureDetector(
          onTap: widget.onSingleTap,
          onDoubleTap: widget.onDoubleTap,
          onLongPress: widget.onLongPress,
          onHorizontalDragUpdate: _handleHorizontalDrag,
          onVerticalDragUpdate: _handleVerticalDrag,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      widget.isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      color: Colors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (widget.isLoading)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    if (widget.hasError)
                      IconButton(
                        onPressed: widget.onRetry,
                        icon: const Icon(Icons.refresh, color: Colors.white),
                        tooltip: 'Retry',
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: progress.isNaN ? 0 : progress,
                  minHeight: 6,
                  color: Colors.white,
                  backgroundColor: Colors.white24,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      positionLabel,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      durationLabel,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      '${widget.speed.toStringAsFixed(1)}x',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.isPlaying ? 'Playing' : 'Paused',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

