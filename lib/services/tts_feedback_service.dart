import 'package:flutter/foundation.dart';
import 'package:viora/services/sound_manager.dart';

class TtsFeedbackService {
  TtsFeedbackService(this._tts); // Keep for compatibility if needed elsewhere, but we'll use SoundManager

  final dynamic _tts; // Placeholder
  final SoundManager _soundManager = SoundManager.instance;

  bool _disposed = false;

  Future<void> scheduleFileUploadSuccess({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.fileUploadedResponse);
  }

  Future<void> scheduleSpeechNotUnderstood({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.handlingErrorResponse);
  }

  Future<void> scheduleProcessingStarted({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.fileWaitResponse1);
  }

  Future<void> scheduleFilePrompt({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.reminder); // Use reminder as prompt
  }

  Future<void> scheduleFileConfirmation(
      String fileName, {
        Duration delay = Duration.zero,
      }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    // For specific file name confirmation, we might still need TTS or just a sound
    await _soundManager.play(AppSound.transition);
  }

  Future<void> scheduleFileFound({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.success);
  }

  Future<void> scheduleFileNotFound({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.error);
  }

  Future<void> scheduleMultipleMatches({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.handlingErrorResponse);
  }

  Future<void> scheduleUploadComplete({
    Duration delay = Duration.zero,
  }) async {
    await Future.delayed(delay);
    if (_disposed) return;
    await _soundManager.play(AppSound.fileUploadedResponse);
  }

  Future<void> speakNow(String text) async {
    // If it's a dynamic text, we might still need TTS, 
    // but the user wants to avoid the "old assistant" voice.
    // For now, let's play a generic "success" or "transition" sound if it's brief.
    debugPrint('TTS_FEEDBACK -> Skipping TTS for: $text');
  }

  void cancelPending() {
    debugPrint('TTS FEEDBACK -> cancel pending');
  }

  void dispose() {
    _disposed = true;
  }
}
