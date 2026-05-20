import 'package:flutter/material.dart';
import 'sound_manager.dart';

mixin PageSoundController<T extends StatefulWidget> on State<T> {
  AppSound? get ambientSound => null;
  bool get playAmbientOnInit => true;

  @override
  void initState() {
    super.initState();
    if (playAmbientOnInit && ambientSound != null) {
      _playAmbient();
    }
  }

  Future<void> _playAmbient() async {
    await SoundManager.instance.play(ambientSound!);
  }

  @override
  void dispose() {
    if (ambientSound != null) {
      SoundManager.instance.stopAmbient();
    }
    super.dispose();
  }

  /// Utility to play interaction sounds with debounce (simplified)
  DateTime? _lastTap;
  void playInteraction(AppSound sound) {
    final now = DateTime.now();
    if (_lastTap == null || now.difference(_lastTap!) > const Duration(milliseconds: 300)) {
      SoundManager.instance.play(sound);
      _lastTap = now;
    }
  }
}
