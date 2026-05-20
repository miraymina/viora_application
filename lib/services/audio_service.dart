import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  // Primary players for different types of audio
  final AudioPlayer _sfxPlayer = AudioPlayer();
  final AudioPlayer _ambientPlayer = AudioPlayer();
  final AudioPlayer _assistantPlayer = AudioPlayer();

  final List<String> _sfxQueue = [];
  bool _isProcessingQueue = false;

  bool _isMuted = false;
  double _volume = 1.0;

  bool get isMuted => _isMuted;
  double get volume => _volume;

  /// Plays a short sound effect. If [queue] is true, it waits for the previous one.
  Future<void> playSfx(String assetPath, {bool loop = false, bool queue = false}) async {
    if (_isMuted) return;

    if (queue) {
      _sfxQueue.add(assetPath);
      _processQueue();
      return;
    }

    try {
      debugPrint('AUDIO_SERVICE -> Playing SFX: $assetPath');
      // Using a dedicated player for SFX to ensure it plays
      await _sfxPlayer.stop();
      await _sfxPlayer.setAsset(assetPath);
      await _sfxPlayer.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      await _sfxPlayer.play();
    } catch (e) {
      debugPrint('AUDIO_SERVICE ERROR -> playSfx ($assetPath): $e');
    }
  }

  Future<void> _processQueue() async {
    if (_isProcessingQueue || _sfxQueue.isEmpty) return;
    _isProcessingQueue = true;

    while (_sfxQueue.isNotEmpty) {
      final path = _sfxQueue.removeAt(0);
      try {
        await _sfxPlayer.stop();
        await _sfxPlayer.setAsset(path);
        await _sfxPlayer.play();
        // Wait for it to finish before next one
        await _sfxPlayer.processingStateStream
            .firstWhere((state) => state == ProcessingState.completed);
      } catch (e) {
        debugPrint('AUDIO_SERVICE ERROR -> Queue item $path: $e');
      }
    }

    _isProcessingQueue = false;
  }

  /// Plays an ambient sound with optional fade.
  Future<void> playAmbient(String assetPath, {bool fade = true}) async {
    if (_isMuted) return;
    try {
      debugPrint('AUDIO_SERVICE -> Playing Ambient: $assetPath');
      await _ambientPlayer.stop();
      if (fade) {
        await _ambientPlayer.setVolume(0);
      }
      await _ambientPlayer.setAsset(assetPath);
      await _ambientPlayer.setLoopMode(LoopMode.one);
      await _ambientPlayer.play();
      if (fade) {
        _fadeIn(_ambientPlayer);
      }
    } catch (e) {
      debugPrint('AUDIO_SERVICE ERROR -> playAmbient ($assetPath): $e');
    }
  }

  /// Plays assistant-specific sounds (listening, thinking).
  Future<void> playAssistant(String assetPath, {bool loop = false}) async {
    if (_isMuted) return;
    try {
      debugPrint('AUDIO_SERVICE -> Playing Assistant Sound: $assetPath');
      await _assistantPlayer.stop();
      await _assistantPlayer.setAsset(assetPath);
      await _assistantPlayer.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      await _assistantPlayer.play();
    } catch (e) {
      debugPrint('AUDIO_SERVICE ERROR -> playAssistant ($assetPath): $e');
    }
  }

  Future<void> stopAmbient({bool fade = true}) async {
    if (fade) {
      await _fadeOut(_ambientPlayer);
    }
    await _ambientPlayer.stop();
  }

  Future<void> stopAssistant() async {
    await _assistantPlayer.stop();
  }

  Future<void> stopAll() async {
    await Future.wait([
      _sfxPlayer.stop(),
      _ambientPlayer.stop(),
      _assistantPlayer.stop(),
    ]);
  }

  void setMute(bool muted) {
    _isMuted = muted;
    final vol = muted ? 0.0 : _volume;
    _sfxPlayer.setVolume(vol);
    _ambientPlayer.setVolume(vol);
    _assistantPlayer.setVolume(vol);
  }

  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
    if (!_isMuted) {
      _sfxPlayer.setVolume(_volume);
      _ambientPlayer.setVolume(_volume);
      _assistantPlayer.setVolume(_volume);
    }
  }

  Future<void> _fadeIn(AudioPlayer player) async {
    for (double i = 0; i <= _volume; i += 0.1) {
      if (i > 1.0) i = 1.0;
      await player.setVolume(i);
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<void> _fadeOut(AudioPlayer player) async {
    final startVol = player.volume;
    for (double i = startVol; i >= 0; i -= 0.1) {
      if (i < 0) i = 0;
      await player.setVolume(i);
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  void dispose() {
    _sfxPlayer.dispose();
    _ambientPlayer.dispose();
    _assistantPlayer.dispose();
  }
}
