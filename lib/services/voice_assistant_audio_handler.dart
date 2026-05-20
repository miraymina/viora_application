import 'sound_manager.dart';

enum AssistantState {
  idle,
  listening,
  thinking,
  responding,
}

class VoiceAssistantAudioHandler {
  VoiceAssistantAudioHandler._();
  static final VoiceAssistantAudioHandler instance = VoiceAssistantAudioHandler._();

  final SoundManager _manager = SoundManager.instance;
  AssistantState _currentState = AssistantState.idle;

  AssistantState get state => _currentState;

  Future<void> onListeningStarted() async {
    _currentState = AssistantState.listening;
    await _manager.play(AppSound.listeningStart);
  }

  Future<void> onListeningStopped() async {
    if (_currentState == AssistantState.listening) {
      await _manager.play(AppSound.listeningStop);
    }
  }

  Future<void> onThinkingStarted() async {
    _currentState = AssistantState.thinking;
    await _manager.play(AppSound.thinkingLoop);
  }

  Future<void> onResponseReceived() async {
    await _manager.stopAssistant(); // Stop thinking loop
    await _manager.play(AppSound.responseReady);
    _currentState = AssistantState.responding;
  }

  Future<void> onReset() async {
    await _manager.stopAssistant();
    _currentState = AssistantState.idle;
  }
}
