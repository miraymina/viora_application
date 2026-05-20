import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_service.dart';

enum SoundCategory {
  sounds,
}

enum AppSound {
  welcome,
  reminder,
  loginPage,
  fileWaitResponse1,
  fileWaitResponse2,
  fileWaitResponse3,
  fileUploadedResponse,
  resetPassword,
  forgetPass,
  handlingErrorResponse,
  sceneUnderstand,
  
  // High-level event mappings
  error,
  success,
  transition,
  homeAmbient,
  listeningStart,
  listeningStop,
  thinkingLoop,
  responseReady,
  fileProcess,
  uploadSuccess,
  uploadError,
}

class SoundManager {
  SoundManager._();
  static final SoundManager instance = SoundManager._();

  final AudioService _audio = AudioService.instance;
  SharedPreferences? _prefs;

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    final isMuted = _prefs?.getBool('isMuted') ?? false;
    final volume = _prefs?.getDouble('volume') ?? 1.0;
    _audio.setMute(isMuted);
    _audio.setVolume(volume);
  }

  // Mapping events to ACTUAL file names in assets/sounds/
  static const Map<AppSound, String> _soundPaths = {
    AppSound.welcome: 'assets/sounds/welcomeEnglish.wav',
    AppSound.reminder: 'assets/sounds/reminderEnglish.wav',
    AppSound.loginPage: 'assets/sounds/loginPageEnglish.wav',
    AppSound.fileWaitResponse1: 'assets/sounds/fileWaitResponse1.mp3',
    AppSound.fileWaitResponse2: 'assets/sounds/fileWaitResponse2.mp3',
    AppSound.fileWaitResponse3: 'assets/sounds/fileWaitResponse3.mp3',
    AppSound.fileUploadedResponse: 'assets/sounds/FileUploadedResponse.mp3',
    AppSound.resetPassword: 'assets/sounds/resetPasswordEnglish.wav',
    AppSound.forgetPass: 'assets/sounds/forgetpassEnglish (1).wav',
    AppSound.handlingErrorResponse: 'assets/sounds/HandlingErrorResponse.mp3',
    AppSound.sceneUnderstand: 'assets/sounds/sceneUnderstandEnglish.wav',

    // Mapping states to the best matching files available
    AppSound.homeAmbient: 'assets/sounds/welcomeEnglish.wav', // Using welcome as ambient for now
    AppSound.listeningStart: 'assets/sounds/loginPageEnglish.wav',
    AppSound.listeningStop: 'assets/sounds/FileUploadedResponse.mp3',
    AppSound.thinkingLoop: 'assets/sounds/fileWaitResponse1.mp3',
    AppSound.responseReady: 'assets/sounds/FileUploadedResponse.mp3',
    AppSound.error: 'assets/sounds/HandlingErrorResponse.mp3',
    AppSound.success: 'assets/sounds/FileUploadedResponse.mp3',
    AppSound.transition: 'assets/sounds/loginPageEnglish.wav',
    AppSound.fileProcess: 'assets/sounds/fileWaitResponse2.mp3',
    AppSound.uploadSuccess: 'assets/sounds/FileUploadedResponse.mp3',
    AppSound.uploadError: 'assets/sounds/HandlingErrorResponse.mp3',
  };

  /// Plays a specific sound by event.
  Future<void> play(AppSound sound, {bool loop = false, bool queue = false}) async {
    final path = _soundPaths[sound];
    if (path == null) {
      debugPrint('SOUND_MANAGER -> No path defined for sound: $sound');
      return;
    }

    debugPrint('SOUND_MANAGER -> Attempting to play: $path (AppSound: $sound)');

    if (sound == AppSound.thinkingLoop || sound == AppSound.fileProcess) {
      await _audio.playAssistant(path, loop: true);
    } else if (sound == AppSound.welcome) {
      // Use playSfx for welcome to ensure it triggers correctly without loop logic interference
      await _audio.playSfx(path, loop: false);
    } else if (sound == AppSound.homeAmbient) {
      await _audio.playAmbient(path, fade: true);
    } else {
      await _audio.playSfx(path, loop: loop, queue: queue);
    }
  }

  Future<void> stopAmbient() => _audio.stopAmbient();
  Future<void> stopAssistant() => _audio.stopAssistant();

  /// Volume control
  void setVolume(double volume) {
    _audio.setVolume(volume);
    _prefs?.setDouble('volume', volume);
  }

  void setMute(bool muted) {
    _audio.setMute(muted);
    _prefs?.setBool('isMuted', muted);
  }

  bool get isMuted => _audio.isMuted;
}
