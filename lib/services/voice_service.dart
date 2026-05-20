import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:viora/services/sound_manager.dart';
import 'package:viora/services/text_processing.dart';
import 'package:viora/services/tts_feedback_service.dart';

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  late final TtsFeedbackService _feedback = TtsFeedbackService(_tts);
  final SoundManager _soundManager = SoundManager.instance;
  Future<void>? _ttsConfigFuture;
  Future<void> _ttsQueue = Future.value();

  static final RegExp _arabicRegex = RegExp(r'[\u0600-\u06FF]');
  static const String _arabicLocale = 'ar-EG';
  static const String _englishLocale = 'en-US';

  VoiceService();

  bool _isListening = false;
  int _retryCount = 0;

  static const double minConfidence = 0.20;
  static const int maxRetries = 1;

  bool get isListening => _isListening;

  Future<void> speak(String text) async {
    if (text.isEmpty) return;
    print("TTS PLAY SKIPPED (using pre-recorded audio) -> $text");
    // Dynamic TTS is disabled to prevent the "old assistant" voice.
  }

  Future<void> _ensureTtsConfigured() {
    _ttsConfigFuture ??= () async {
      await _tts.setSpeechRate(0.5);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
    }();
    return _ttsConfigFuture!;
  }

  Future<void> _setLanguageForText(String text) async {
    final locale = _arabicRegex.hasMatch(text) ? _arabicLocale : _englishLocale;
    await _tts.setLanguage(locale);
  }

  Future<void> stopTts() async {
    await _tts.stop();
  }

  Future<void> stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    _isListening = false;
  }

  Future<void> dispose() async {
    _feedback.dispose();
    await stopListening();
    await stopTts();
  }

  /// Simplified listener for the voice file upload flow.
  /// Does not require a [TextEditingController] — returns recognized text
  /// via [onResult]. Supports Arabic and English locales.
  Future<void> listenForFileName({
    required String locale,
    required void Function(String text, bool isFinal) onResult,
    required VoidCallback onError,
  }) async {
    if (_isListening) return;
    _retryCount = 0;

    print('VOICE UPLOAD -> listenForFileName started (locale: $locale)');
    final available = await _speech.initialize(
      onStatus: (status) => print('STT STATUS -> $status'),
      onError: (error) {
        print('STT ERROR -> $error');
        _isListening = false;
        onError();
      },
    );
    if (available) {
      await _soundManager.play(AppSound.listeningStart);
    }
    _isListening = true;

    _speech.listen(
      localeId: locale,
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
      ),
      onResult: (result) async {
        final text = result.recognizedWords.trim();
        if (text.isEmpty && result.finalResult) {
          print('STT EMPTY FINAL RESULT');
          _isListening = false;
          onError();
          return;
        }
        if (text.isNotEmpty) {
          print('STT RESULT -> $text (final: ${result.finalResult})');
          onResult(text, result.finalResult);
          if (result.finalResult) {
            _isListening = false;
            await _soundManager.play(AppSound.listeningStop);
          }
        }
      },
    );
  }

  Future<void> listenToField({
    required BuildContext context,
    required TextEditingController controller,
    required String fieldName,
    required bool isPassword,
    required bool isEmailField,
    required ProcessedText Function({
      required String rawText,
      required bool isPassword,
      required bool isEmailField,
    }) processText,
    VoidCallback? onFinal,
  }) async {
    if (_isListening) return;
    _retryCount = 0;
    await _startListening(
      context: context,
      controller: controller,
      fieldName: fieldName,
      isPassword: isPassword,
      isEmailField: isEmailField,
      processText: processText,
      onFinal: onFinal,
      announce: true,
    );
  }

  Future<void> _startListening({
    required BuildContext context,
    required TextEditingController controller,
    required String fieldName,
    required bool isPassword,
    required bool isEmailField,
    required ProcessedText Function({
      required String rawText,
      required bool isPassword,
      required bool isEmailField,
    }) processText,
    VoidCallback? onFinal,
    required bool announce,
  }) async {
    print("SIGNUP MIC STARTED -> field: $fieldName");
    final available = await _speech.initialize(
      onStatus: (status) => print("STT STATUS -> $status"),
      onError: (error) {
        print("STT ERROR -> $error");
        _isListening = false;
        _feedback.scheduleSpeechNotUnderstood();
      },
    );
    if (!available) {
      print("STT ERROR -> not available");
      await speak("Speech recognition not available");
      return;
    }

    _isListening = true;
    if (announce) {
      await speak("$fieldName field. Speak now.");
    }

    _speech.listen(
      localeId: Localizations.localeOf(context).toLanguageTag(),
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
      ),
      onResult: (result) async {
        final rawText = result.recognizedWords;
        if (rawText.trim().isEmpty) {
          if (result.finalResult) {
            print("STT EMPTY RESULT");
            await _retryListening(
              context: context,
              controller: controller,
              fieldName: fieldName,
              isPassword: isPassword,
              isEmailField: isEmailField,
              processText: processText,
              onFinal: onFinal,
            );
          }
          return;
        }

        if (!result.finalResult) {
          print("SIGNUP STT RESULT -> $rawText");
        }

        print("RAW STT -> $rawText");
        final processed = processText(
          rawText: rawText,
          isPassword: isPassword,
          isEmailField: isEmailField,
        );
        print("MAPPED TEXT -> ${processed.mappedText}");

        if (!result.finalResult || processed.finalText.isNotEmpty) {
          controller.text = processed.finalText;
        }

        if (result.finalResult) {
          print("SIGNUP STT RESULT -> ${processed.finalText}");
          print("FINAL TEXT -> ${processed.finalText}");

          final confidence = result.confidence;
          if (confidence < minConfidence) {
            print("STT ERROR -> low confidence ($confidence)");
            await _retryListening(
              context: context,
              controller: controller,
              fieldName: fieldName,
              isPassword: isPassword,
              isEmailField: isEmailField,
              processText: processText,
              onFinal: onFinal,
            );
            return;
          }

          _isListening = false;
          await speak(processed.finalText);
          onFinal?.call();
        }
      },
    );
  }

  Future<void> _retryListening({
    required BuildContext context,
    required TextEditingController controller,
    required String fieldName,
    required bool isPassword,
    required bool isEmailField,
    required ProcessedText Function({
      required String rawText,
      required bool isPassword,
      required bool isEmailField,
    }) processText,
    VoidCallback? onFinal,
  }) async {
    if (_retryCount >= maxRetries) {
      _isListening = false;
      _feedback.scheduleSpeechNotUnderstood();
      return;
    }
    _retryCount++;
    await _speech.stop();
    _isListening = false;
    await Future.delayed(const Duration(milliseconds: 300));
    await _startListening(
      context: context,
      controller: controller,
      fieldName: fieldName,
      isPassword: isPassword,
      isEmailField: isEmailField,
      processText: processText,
      onFinal: onFinal,
      announce: false,
    );
  }
}

