import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http_parser/http_parser.dart';
import 'package:viora/models/chat_message.dart';
import 'package:viora/services/audio_playback_service.dart';
import 'package:viora/services/chat_api_service.dart';
import 'package:viora/services/global_gesture_controller.dart';
import 'package:viora/services/voice_service.dart';
import 'package:viora/widgets/accessible_audio_bubble.dart';
import 'package:viora/services/page_sound_controller.dart';
import 'package:viora/services/sound_manager.dart';
import 'package:viora/services/voice_assistant_audio_handler.dart';

class ChatScreen extends StatefulWidget {
  final String intent;
  final String documentName;
  final int? documentId;
  final String? chatId;
  final String? authToken;

  const ChatScreen({
    super.key,
    required this.intent,
    required this.documentName,
    this.documentId,
    this.chatId,
    this.authToken,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => AppSound.homeAmbient;

  final List<ChatMessage> messages = [];
  final List<ChatSummary> _chatHistory = [];

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Dio _dio = Dio();
  final AudioRecorder _recorder = AudioRecorder();
  final ChatApiService _chatApiService = ChatApiService();
  final AudioPlaybackService _audioPlaybackService =
      AudioPlaybackService.instance;

  final VoiceAssistantAudioHandler _assistantAudio =
      VoiceAssistantAudioHandler.instance;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final VoiceService _voiceService = VoiceService();
  late final GlobalGestureController _gestureController;

  final List<String> _playbackHistory = [];
  int _playbackHistoryIndex = -1;
  int _focusedChatIndex = 0;
  bool _isDrawerOpen = false;

  bool _isListening = false;
  bool _isLoading = false;
  bool _isRecordingPaused = false;
  bool _isChatHistoryLoading = false;
  bool _hasLoadedChatHistory = false;
  bool _isChatAudioLoading = false;
  bool _hasLoadedChatAudio = false;
  String? _lastLoadedChatId;
  String? _chatId;
  String? _authToken;
  String _documentName = '';
  String _intent = '';
  String? _lastPickedDocumentName;
  int _localMessageSeed = 0;

  static const String _apiBaseUrl = 'http://192.168.1.94:5000';
  static const String _transcribeEndpointPath = '/api/Speech/transcribe';
  static const String _ttsEndpointPath = '/api/Speech/tts';

  String get _transcribeUrl => '$_apiBaseUrl$_transcribeEndpointPath';
  String get _ttsUrl => '$_apiBaseUrl$_ttsEndpointPath';

  @override
  void initState() {
    super.initState();
    _documentName = widget.documentName;
    _intent = widget.intent;
    _chatId = widget.chatId;
    _authToken = widget.authToken;
    _audioPlaybackService.initialize();

    _gestureController = GlobalGestureController(
      onSingleTap: _handleSingleTap,
      onDoubleTap: _handleDoubleTap,
      onTripleTap: _handleTripleTap,
      onLongPress: _handleLongPress,
      onSwipeRight: _handleSwipeRight,
      onSwipeUp: _handleSwipeUp,
      onSwipeDown: _handleSwipeDown,
    );

    _addMessage(
      ChatSender.assistant,
      'Hello! How can I help you with your studies today? I can read your textbooks or explain complex topics in a simple way.',
      triggerTts: false,
    );

    debugPrint('NAVIGATION -> intent: $_intent document: $_documentName');
    if (widget.documentId != null && _documentName.isNotEmpty) {
      _lastPickedDocumentName = _documentName;
      _addMessage(ChatSender.user, 'Uploaded file: $_documentName');
    }
    _loadAuthToken();
    if ((_authToken ?? '').isNotEmpty) {
      _fetchChatHistory();
      _loadChatAudioHistory();
    }
  }

  Future<void> _loadAuthToken() async {
    if ((_authToken ?? '').isNotEmpty) {
      _fetchChatHistory();
      _loadChatAudioHistory();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    if ((token ?? '').isNotEmpty) {
      setState(() => _authToken = token);
      await _fetchChatHistory();
      await _loadChatAudioHistory();
    }
  }

  Future<void> _fetchChatHistory({bool force = false}) async {
    if (!force && (_hasLoadedChatHistory || _isChatHistoryLoading)) return;
    final token = _authToken ?? widget.authToken;
    if ((token ?? '').isEmpty) {
      debugPrint('CHAT HISTORY -> missing auth token');
      return;
    }

    _isChatHistoryLoading = true;
    try {
      final chats = await _chatApiService.fetchAllChats(authToken: token!);
      if (!mounted) return;
      setState(() {
        _chatHistory
          ..clear()
          ..addAll(chats);
      });
    } catch (e, stackTrace) {
      debugPrint('CHAT HISTORY ERROR -> $e $stackTrace');
    } finally {
      _isChatHistoryLoading = false;
      _hasLoadedChatHistory = true;
    }
  }

  Future<void> _refreshChatHistory() async {
    await _fetchChatHistory(force: true);
  }

  @override
  void dispose() {
    _gestureController.dispose();
    _voiceService.dispose();
    _textController.dispose();
    _scrollController.dispose();
    _recorder.dispose();
    _audioPlaybackService.stopAll(announce: false);
    super.dispose();
  }

  Future<void> _openDocument() async {
    if (_lastPickedDocumentName == null) {
      _addMessage(ChatSender.assistant, 'No document selected.');
      return;
    }

    debugPrint("OPENING FILE -> $_lastPickedDocumentName");

    _addMessage(
      ChatSender.assistant,
      'Opening $_lastPickedDocumentName...',
    );

    // TODO: add real file viewer or navigation here
  }

  Future<void> _handleIntent(String? intent, Map<String, dynamic> data) async {
    if (intent == null) return;

    debugPrint("INTENT RECEIVED -> $intent");

    switch (intent) {
      case 'open_document':
        await _openDocument();
        break;
    }
  }

  int _addMessage(
    ChatSender sender,
    String text, {
    bool triggerTts = true,
    String? messageId,
    bool isAudio = false,
    String? audioUrl,
    String? localCachedPath,
    List<double>? embedding,
  }) {
    final index = messages.length;
    final message = ChatMessage(
      localId: _newLocalId(),
      sender: sender,
      text: text,
      messageId: messageId,
      isAudio: isAudio,
      audioUrl: audioUrl,
      localCachedPath: localCachedPath,
      embedding: embedding,
    );

    setState(() {
      messages.add(message);
    });
    _scrollToBottom();

    if (sender == ChatSender.assistant && triggerTts) {
      _sendTtsRequestForMessage(messageText: text, messageIndex: index);
    }

    if (sender == ChatSender.assistant) {
      _refreshChatHistory();
    }

    return index;
  }

  String _newLocalId() {
    _localMessageSeed += 1;
    return 'local_${DateTime.now().millisecondsSinceEpoch}_$_localMessageSeed';
  }

  int _findMessageIndex(String messageKey) {
    return messages.indexWhere(
      (message) => (message.messageId ?? message.localId) == messageKey,
    );
  }

  void _updateMessageAt(int index, ChatMessage updated) {
    if (!mounted || index < 0 || index >= messages.length) return;
    setState(() {
      messages[index] = updated;
    });
  }

  void _syncMessage(ChatMessage updated) {
    final messageKey = updated.messageId ?? updated.localId;
    final index = _findMessageIndex(messageKey);
    if (index >= 0) {
      _updateMessageAt(index, updated);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<String> _saveAudioBytes(
    Uint8List bytes, {
    String extension = 'mp3',
  }) async {
    final tempDir = await getTemporaryDirectory();
    final file = File(
      '${tempDir.path}/viora_audio_${DateTime.now().millisecondsSinceEpoch}.$extension',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> _sendTtsRequestForMessage({
    required String messageText,
    required int messageIndex,
  }) async {
    debugPrint('ASSISTANT TEXT -> $messageText');
    debugPrint('TTS REQUEST -> sending');

    final token = _authToken ?? widget.authToken;
    if ((token ?? '').isEmpty) {
      debugPrint('WARNING -> Missing auth token for TTS');
      return;
    }

    try {
      final response = await _dio.post(
        _ttsUrl,
        data: jsonEncode(messageText),
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'audio/mpeg',
            'Authorization': 'Bearer $token',
          },
          responseType: ResponseType.bytes,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      debugPrint('TTS STATUS -> ${response.statusCode}');

      final rawBytes = response.data is List<int>
          ? Uint8List.fromList(response.data as List<int>)
          : Uint8List(0);
      if (response.statusCode != 200 || rawBytes.isEmpty) {
        debugPrint('ERROR -> TTS failed');
        return;
      }

      final audioPath = await _saveAudioBytes(rawBytes, extension: 'mp3');
      debugPrint('AUDIO RECEIVED -> saved');

      if (messageIndex < messages.length) {
        final updated = messages[messageIndex].copyWith(
          isAudio: true,
          localCachedPath: audioPath,
        );
        _updateMessageAt(messageIndex, updated);
        await _playOrPauseMessage(updated, restart: true);
      }
    } catch (e, stackTrace) {
      debugPrint('ERROR -> $e $stackTrace');
    }
  }

  Future<void> _startRecording() async {
    final permissionStatus = await Permission.microphone.status;
    if (!permissionStatus.isGranted) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) {
        debugPrint('ERROR -> Microphone permission not granted');
        _addMessage(
          ChatSender.assistant,
          'Microphone permission is required.',
        );
        return;
      }
    }

    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      debugPrint('ERROR -> Recorder permission check failed');
      _addMessage(
        ChatSender.assistant,
        'Microphone permission is required.',
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final audioPath =
        '${tempDir.path}/viora_record_${DateTime.now().millisecondsSinceEpoch}.wav';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        bitRate: 128000,
      ),
      path: audioPath,
    );

    await _assistantAudio.onListeningStarted();

    debugPrint('RECORD START');
    setState(() {
      _isListening = true;
      _isRecordingPaused = false;
    });
  }

  Future<void> _pauseRecording() async {
    await _recorder.pause();
    debugPrint('RECORD PAUSE');
    setState(() => _isRecordingPaused = true);
  }

  Future<void> _stopRecordingAndSend() async {
    await _assistantAudio.onListeningStopped();
    final audioPath = await _recorder.stop();
    setState(() {
      _isListening = false;
      _isRecordingPaused = false;
    });

    if (audioPath == null || audioPath.isEmpty) return;
    final audioFile = File(audioPath);
    if (!await audioFile.exists()) {
      debugPrint('ERROR -> Audio file not found: $audioPath');
      _addMessage(ChatSender.assistant, 'No audio captured. Please try again.');
      return;
    }
    final audioSize = await audioFile.length();
    if (audioSize == 0) {
      debugPrint('ERROR -> Audio file is empty');
      _addMessage(ChatSender.assistant, 'No audio captured. Please try again.');
      return;
    }

    _addMessage(ChatSender.user, 'Voice message sent');
    debugPrint("STEP 1 → AUDIO RECORDED");
    await _sendTranscribeRequest(audioPath: audioPath);
  }

  Future<void> _restartRecording() async {
    if (_isListening) {
      await _recorder.stop();
    }
    debugPrint('RECORD RESTART');
    await _startRecording();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      if (_isRecordingPaused) {
        await _stopRecordingAndSend();
      } else {
        await _pauseRecording();
      }
      return;
    }

    await _startRecording();
  }

  Future<void> _pickDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'txt'],
      );

      if (result == null || result.files.isEmpty) return;
      final selectedFile = result.files.first;
      _documentName = selectedFile.name;
      _lastPickedDocumentName = selectedFile.name;
      debugPrint('DOCUMENT PICKED -> $_documentName');
      _addMessage(
        ChatSender.assistant,
        'Selected document: $_documentName',
      );

      await _handleSend(
        text: 'open document $_documentName',
        overrideIntent: 'open_document',
      );
    } catch (e, stackTrace) {
      debugPrint('ERROR -> $e $stackTrace');
    }
  }

  String _resolveDocumentName(String message) {
    final lower = message.toLowerCase();
    if (_lastPickedDocumentName != null && lower.contains('open file')) {
      final candidate = _lastPickedDocumentName!;
      if (lower.contains(candidate.toLowerCase())) {
        return candidate;
      }
    }
    return _documentName;
  }

  Future<void> _handleSend({String? text, String? overrideIntent}) async {
    final messageText = (text ?? _textController.text).trim();
    if (messageText.isEmpty) return;

    _textController.clear();
    _addMessage(ChatSender.user, messageText);

    final resolvedDocument = _resolveDocumentName(messageText);
    debugPrint(
        'TEXT INPUT -> intent: ${overrideIntent ?? _intent} document: $resolvedDocument');

    _addMessage(
      ChatSender.assistant,
      'Text received. Press the mic to send your request.',
    );
  }

  int? _tryParseInt(String? value) {
    if (value == null || value.isEmpty) return null;
    return int.tryParse(value);
  }

  MediaType _audioContentType(String path) {
    final extension = path.split('.').last.toLowerCase();
    switch (extension) {
      case 'm4a':
        return MediaType('audio', 'mp4');
      case 'mp3':
        return MediaType('audio', 'mpeg');
      case 'aac':
        return MediaType('audio', 'aac');
      case 'wav':
      default:
        return MediaType('audio', 'wav');
    }
  }

  Future<void> _sendTranscribeRequest({required String audioPath}) async {
    debugPrint("STEP 2 → TRANSCRIBE START");

    final token = _authToken ?? widget.authToken;
    if ((token ?? '').isEmpty) {
      debugPrint('ERROR -> Missing auth token');
      _addMessage(ChatSender.assistant, 'Please log in to continue.');
      return;
    }

    setState(() => _isLoading = true);
    await _assistantAudio.onThinkingStarted();

    try {
      final audioFile = File(audioPath);
      final fileName = audioPath.split(Platform.pathSeparator).last;
      final audioSize = await audioFile.length();
      final chatIdInt = _tryParseInt(_chatId);
      final formData = FormData.fromMap({
        'Intent': _intent,
        if (_documentName.isNotEmpty) 'DocumentName': _documentName,
        if (chatIdInt != null) 'ChatId': chatIdInt.toString(),
        if (widget.documentId != null)
          'DocumentId': widget.documentId.toString(),
        'AudioFile': await MultipartFile.fromFile(
          audioPath,
          filename: fileName,
          contentType: _audioContentType(audioPath),
        ),
      });

      final headers = <String, dynamic>{
        'Accept': 'application/json, audio/mpeg, audio/wav',
        'Authorization': 'Bearer $token',
      };

      final response = await _dio.post(
        _transcribeUrl,
        data: formData,
        options: Options(
          headers: headers,
          responseType: ResponseType.bytes,
          validateStatus: (status) => status != null && status < 600,
        ),
      );

      if (response.statusCode! >= 500) {
        debugPrint("STOP → API error");
        await _assistantAudio.onReset();
        await SoundManager.instance.play(AppSound.error);
        _addMessage(ChatSender.assistant, 'Server error. Please try again later.',
            triggerTts: false);
        return;
      }

      if (response.statusCode != 200) {
        debugPrint("STOP → Transcribe failed");
        await _assistantAudio.onReset();
        await SoundManager.instance.play(AppSound.error);
        _addMessage(ChatSender.assistant, 'Transcription failed.',
            triggerTts: false);
        return;
      }

      final contentType = response.headers.value('content-type') ?? '';
      final rawBytes = response.data is List<int>
          ? Uint8List.fromList(response.data as List<int>)
          : Uint8List(0);

      if (rawBytes.isEmpty) {
        debugPrint("STOP → Invalid response from backend");
        await _assistantAudio.onReset();
        _addMessage(
          ChatSender.assistant,
          'No response received. Please try again.',
        );
        return;
      }

      if (contentType.contains('application/json')) {
        final jsonText = utf8.decode(rawBytes);
        final jsonData = jsonDecode(jsonText) as Map<String, dynamic>;
        final responseText =
            jsonData['message']?.toString() ?? jsonData['text']?.toString();
        final audioUrl = jsonData['audioUrl']?.toString();
        final messageId = jsonData['messageId']?.toString() ??
            jsonData['id']?.toString();
        final intent = jsonData['intent']?.toString();
        final embeddingRaw = jsonData['embedding'];
        List<double>? embedding;
        if (embeddingRaw is List) {
          embedding = embeddingRaw.map((e) => (e as num).toDouble()).toList();
        }

        await _assistantAudio.onResponseReceived();

        if (audioUrl != null && audioUrl.isNotEmpty) {
          final index = _addMessage(
            ChatSender.assistant,
            responseText ?? 'Voice message',
            triggerTts: false,
            messageId: messageId,
            isAudio: true,
            audioUrl: audioUrl,
            embedding: embedding,
          );
          await _playOrPauseMessage(messages[index], restart: true);
          return;
        }

        final text = responseText ?? 'Done';
        _addMessage(ChatSender.assistant, text, embedding: embedding);
        await _handleIntent(intent, jsonData);
        return;
      }

      if (contentType.contains('audio/')) {
        await _assistantAudio.onResponseReceived();
        await _handleAudioResponse(rawBytes);
        return;
      }

      await _assistantAudio.onReset();
      _addMessage(
        ChatSender.assistant,
        'Unexpected response type: $contentType',
      );
    } catch (e, stackTrace) {
      debugPrint('ERROR -> $e $stackTrace');
      await _assistantAudio.onReset();
      _addMessage(ChatSender.assistant, 'Something went wrong.',
          triggerTts: false);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleAudioResponse(Uint8List bytes) async {
    final audioPath = await _saveAudioBytes(bytes, extension: 'wav');
    final index = _addMessage(
      ChatSender.assistant,
      'Voice message',
      triggerTts: false,
      isAudio: true,
      localCachedPath: audioPath,
    );
    await _playOrPauseMessage(messages[index], restart: true);
  }

  Future<void> _playOrPauseMessage(
    ChatMessage message, {
    bool restart = false,
  }) async {
    final token = _authToken ?? widget.authToken ?? '';
    try {
      final prepared = await _audioPlaybackService.prepareIfNeeded(
        message: message,
        authToken: token,
      );
      final updated = prepared.cachedPath != null
          ? message.copyWith(localCachedPath: prepared.cachedPath)
          : message;
      _syncMessage(updated);

      if (restart) {
        await _audioPlaybackService.replay(
          message: updated,
          authToken: token,
          prepared: prepared,
        );
      } else {
        await _audioPlaybackService.playOrPause(
          message: updated,
          authToken: token,
          prepared: prepared,
        );
      }
      _recordPlayback(updated);
    } catch (_) {
      // Errors are handled in the audio service with announcements.
    }
  }

  Future<void> _loadChatAudioHistory({bool force = false}) async {
    final token = _authToken ?? widget.authToken;
    if ((token ?? '').isEmpty || (_chatId ?? '').isEmpty) return;
    if (_isChatAudioLoading) return;
    if (!force && _hasLoadedChatAudio && _lastLoadedChatId == _chatId) {
      return;
    }

    _isChatAudioLoading = true;
    try {
      final refs = await _chatApiService.fetchChatAudioReferences(
        authToken: token!,
        chatId: _chatId!,
      );
      for (final ref in refs) {
        final streamUrl = _chatApiService.resolveAudioStreamUrl(ref);
        _attachAudioReference(ref.messageId, streamUrl);
      }
      debugPrint('AUDIO HISTORY -> loaded ${refs.length} items');
    } catch (e, stackTrace) {
      debugPrint('AUDIO HISTORY ERROR -> $e $stackTrace');
    } finally {
      _isChatAudioLoading = false;
      _hasLoadedChatAudio = true;
      _lastLoadedChatId = _chatId;
    }
  }

  void _attachAudioReference(String messageId, String audioUrl) {
    final index = messages.indexWhere((m) => m.messageId == messageId);
    if (index >= 0) {
      final updated = messages[index].copyWith(
        isAudio: true,
        audioUrl: audioUrl,
      );
      _updateMessageAt(index, updated);
      return;
    }

    _addMessage(
      ChatSender.assistant,
      'Voice message',
      triggerTts: false,
      messageId: messageId,
      isAudio: true,
      audioUrl: audioUrl,
    );
  }

  String _formatDuration(Duration duration) {
    if (duration == Duration.zero) return 'duration unknown';
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _speak(String text) async {
    await _voiceService.speak(text);
  }

  Future<void> _announceNoAudio() async {
    await _speak('مفيش صوت يتعاد حالياً');
  }

  void _recordPlayback(ChatMessage message) {
    final key = message.messageId ?? message.localId;
    if (_playbackHistory.isEmpty || _playbackHistory.last != key) {
      _playbackHistory.add(key);
    }
    _playbackHistoryIndex = _playbackHistory.length - 1;
  }

  ChatMessage? _findMessageByKey(String key) {
    for (final message in messages) {
      final messageKey = message.messageId ?? message.localId;
      if (messageKey == key) return message;
    }
    return null;
  }

  bool _isAudioMessage(ChatMessage message) {
    return message.isAudio ||
        (message.audioUrl ?? '').isNotEmpty ||
        (message.localCachedPath ?? '').isNotEmpty;
  }

  ChatMessage? _latestAssistantAudioMessage() {
    for (var i = messages.length - 1; i >= 0; i--) {
      final message = messages[i];
      if (message.sender == ChatSender.assistant && _isAudioMessage(message)) {
        return message;
      }
    }
    return null;
  }

  Future<void> _playLatestAssistantAudio() async {
    final message = _latestAssistantAudioMessage();
    if (message == null) {
      await _announceNoAudio();
      return;
    }
    debugPrint('GESTURE ACTION -> play latest assistant audio');
    await _playOrPauseMessage(message, restart: true);
    _recordPlayback(message);
  }

  Future<void> _playPreviousAudio() async {
    if (_playbackHistoryIndex <= 0) {
      await _speak('مفيش تسجيل أقدم');
      return;
    }
    _playbackHistoryIndex -= 1;
    final key = _playbackHistory[_playbackHistoryIndex];
    final message = _findMessageByKey(key);
    if (message == null) {
      await _speak('مفيش تسجيل أقدم');
      return;
    }
    debugPrint('GESTURE ACTION -> replay previous audio');
    await _playOrPauseMessage(message, restart: true);
  }

  Future<void> _togglePlayback() async {
    if (!_audioPlaybackService.hasActivePlayback) {
      await _announceNoAudio();
      return;
    }
    final isPlaying = await _audioPlaybackService.toggleActivePlayback(
      announce: false,
    );
    await HapticFeedback.lightImpact();
    await _speak(isPlaying ? 'تم الاستكمال' : 'تم الإيقاف');
  }

  Future<void> _stopAllAudio() async {
    await _audioPlaybackService.stopAll(announce: false);
    await HapticFeedback.mediumImpact();
    await _speak('تم إيقاف الصوت');
  }

  void _handleSingleTap() {
    debugPrint('GESTURE ACTION -> single tap');
    if (_isDrawerOpen) {
      _announceFocusedChat();
      return;
    }
    _playLatestAssistantAudio();
  }

  void _handleDoubleTap() {
    debugPrint('GESTURE ACTION -> double tap');
    if (_isDrawerOpen) {
      _openFocusedChat();
      return;
    }
    if (_audioPlaybackService.hasActivePlayback) {
      _togglePlayback();
      return;
    }
    _playLatestAssistantAudio();
    _speak('تم تشغيل الصوت');
  }

  void _handleTripleTap() {
    debugPrint('GESTURE ACTION -> triple tap');
    _playPreviousAudio();
  }

  void _handleLongPress() {
    debugPrint('GESTURE ACTION -> long press');
    _stopAllAudio();
  }

  void _handleSwipeRight() {
    debugPrint('GESTURE ACTION -> open drawer');
    if (_isDrawerOpen) return;
    _scaffoldKey.currentState?.openDrawer();
    HapticFeedback.mediumImpact();
    _speak('تم فتح قائمة المحادثات');
  }

  void _handleSwipeUp() {
    debugPrint('GESTURE ACTION -> swipe up');
    if (_isDrawerOpen) {
      _moveChatFocus(1);
      return;
    }
    _adjustSpeed(0.1);
  }

  void _handleSwipeDown() {
    debugPrint('GESTURE ACTION -> swipe down');
    if (_isDrawerOpen) {
      _moveChatFocus(-1);
      return;
    }
    _adjustSpeed(-0.1);
  }

  Future<void> _adjustSpeed(double delta) async {
    final next = await _audioPlaybackService.adjustActiveSpeed(
      delta,
      announce: false,
    );
    if (next == null) {
      await _announceNoAudio();
      return;
    }
    await HapticFeedback.lightImpact();
    await _speak('سرعة التشغيل ${next.toStringAsFixed(1)}');
  }

  void _onDrawerChanged(bool isOpen) {
    setState(() => _isDrawerOpen = isOpen);
    debugPrint('DRAWER -> ${isOpen ? 'opened' : 'closed'}');
    if (isOpen) {
      _focusChat(0, announce: true);
    }
  }

  void _moveChatFocus(int delta) {
    if (_chatHistory.isEmpty) {
      _speak('لا توجد محادثات');
      return;
    }
    final nextIndex = (_focusedChatIndex + delta).clamp(0, _chatHistory.length - 1);
    _focusChat(nextIndex, announce: true);
  }

  void _focusChat(int index, {required bool announce}) {
    if (_chatHistory.isEmpty) return;
    setState(() => _focusedChatIndex = index);
    if (announce) {
      _announceFocusedChat();
    }
  }

  void _announceFocusedChat() {
    if (_chatHistory.isEmpty) {
      _speak('لا توجد محادثات');
      return;
    }
    final chat = _chatHistory[_focusedChatIndex];
    final label = chat.title.isNotEmpty ? chat.title : 'رقم ${chat.id}';
    _speak('شات $label');
  }

  Future<void> _openFocusedChat() async {
    if (_chatHistory.isEmpty) {
      await _speak('لا توجد محادثات');
      return;
    }
    final chat = _chatHistory[_focusedChatIndex];
    setState(() => _chatId = chat.id);
    if (_isDrawerOpen && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    await _loadChatAudioHistory(force: true);
    await _speak('تم فتح المحادثة');
    await Future.delayed(const Duration(milliseconds: 300));
    await _playLatestAssistantAudio();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _gestureController.handleTap,
      onLongPress: _gestureController.handleLongPress,
      onHorizontalDragEnd: _gestureController.handleHorizontalDragEnd,
      onVerticalDragEnd: _gestureController.handleVerticalDragEnd,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.white,
        onDrawerChanged: _onDrawerChanged,
        drawer: Drawer(
          child: SafeArea(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Previous Chats',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ..._chatHistory.asMap().entries.map(
                  (entry) {
                    final index = entry.key;
                    final chat = entry.value;
                    final title = chat.title.isNotEmpty
                        ? chat.title
                        : 'Chat ${chat.id}';
                    return GestureDetector(
                      onDoubleTap: () {
                        setState(() {
                          _focusedChatIndex = index;
                          _chatId = chat.id;
                        });
                        _openFocusedChat();
                      },
                      child: ListTile(
                        leading: const Icon(Icons.chat_bubble_outline),
                        title: Text(title),
                        selected: index == _focusedChatIndex,
                        selectedTileColor: Colors.black12,
                        onTap: () {
                          setState(() => _focusedChatIndex = index);
                          _announceFocusedChat();
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        appBar: AppBar(
          elevation: 1,
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () {
                _refreshChatHistory();
                Scaffold.of(context).openDrawer();
              },
            ),
          ),
          title: const Text(
            'CHAT',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: false,
        ),
        body: Semantics(
          label: 'Voice chat controller',
          hint: 'Use gestures to control playback and chat navigation',
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isAssistant = message.sender == ChatSender.assistant;
                    final messageKey = message.messageId ?? message.localId;
                    final showAudio = message.isAudio ||
                        (message.audioUrl ?? '').isNotEmpty ||
                        (message.localCachedPath ?? '').isNotEmpty;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAssistant ? 'ASSISTANT' : 'YOU',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (message.text.isNotEmpty)
                          Semantics(
                            label:
                                '${isAssistant ? 'Assistant' : 'User'} message: ${message.text}',
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.85,
                              ),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                                color: Colors.white,
                              ),
                              child: Text(
                                message.text,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                        if (showAudio)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: ValueListenableBuilder<AudioPlaybackState>(
                              valueListenable:
                                  _audioPlaybackService.watch(messageKey),
                              builder: (context, state, _) {
                                final durationLabel = _formatDuration(state.duration);
                                final semanticsLabel =
                                    'Voice message, $durationLabel';
                                final hintCore = state.isPlaying
                                    ? 'Double tap to pause'
                                    : 'Double tap to play';
                                final hint = state.hasError
                                    ? 'Double tap to retry. Long press to replay. Swipe left or right to seek. Swipe up or down to change speed. Two-finger double tap to stop.'
                                    : '$hintCore. Long press to replay. Swipe left or right to seek. Swipe up or down to change speed. Two-finger double tap to stop.';

                                return AccessibleAudioBubble(
                                  label: message.text.isNotEmpty
                                      ? message.text
                                      : 'Voice message',
                                  semanticsLabel: semanticsLabel,
                                  semanticsHint: hint,
                                  position: state.position,
                                  duration: state.duration,
                                  isPlaying: state.isPlaying,
                                  isLoading: state.isLoading,
                                  hasError: state.hasError,
                                  speed: state.speed,
                                  onSingleTap: () {
                                    _audioPlaybackService.announceMessageInfo(
                                      message: message,
                                    );
                                  },
                                  onDoubleTap: () {
                                    _playOrPauseMessage(message);
                                  },
                                  onLongPress: () {
                                    _playOrPauseMessage(message, restart: true);
                                  },
                                  onStop: () {
                                    _audioPlaybackService.stopAll();
                                  },
                                  onSeek: (offset) {
                                    _audioPlaybackService.seekBy(
                                      message: message,
                                      offset: offset,
                                    );
                                  },
                                  onSpeedChange: (delta) {
                                    _audioPlaybackService.adjustSpeed(
                                      message: message,
                                      delta: delta,
                                    );
                                  },
                                  onRetry: () {
                                    _playOrPauseMessage(message, restart: true);
                                  },
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 24),
                      ],
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: _isLoading ? null : _pickDocument,
                            icon: const Icon(Icons.attach_file),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _textController,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _handleSend(),
                              decoration: const InputDecoration(
                                hintText: 'Type your message',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : IconButton(
                                  onPressed: _handleSend,
                                  icon: const Icon(Icons.send),
                                ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onLongPressStart: (_) {
                          if (!_isListening) {
                            _startRecording();
                          }
                        },
                        onLongPressEnd: (_) {
                          if (_isListening) {
                            _stopRecordingAndSend();
                          }
                        },
                        child: InkWell(
                          onTap: _toggleListening,
                          onDoubleTap: _restartRecording,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 20,
                              horizontal: 18,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.black54, width: 1.5),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(_isListening ? Icons.mic : Icons.mic_none,
                                    size: 30),
                                const SizedBox(width: 12),
                                Text(
                                  _isListening ? 'LISTENING...' : 'PRESS TO SPEAK',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
