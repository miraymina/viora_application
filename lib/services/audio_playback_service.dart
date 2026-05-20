import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vibration/vibration.dart';

import '../models/chat_message.dart';

class AudioPlaybackState {
  final String messageKey;
  final bool isPlaying;
  final bool isLoading;
  final bool hasError;
  final Duration position;
  final Duration duration;
  final double speed;
  final String? errorMessage;

  const AudioPlaybackState({
    required this.messageKey,
    required this.isPlaying,
    required this.isLoading,
    required this.hasError,
    required this.position,
    required this.duration,
    required this.speed,
    this.errorMessage,
  });

  factory AudioPlaybackState.initial(String messageKey) {
    return AudioPlaybackState(
      messageKey: messageKey,
      isPlaying: false,
      isLoading: false,
      hasError: false,
      position: Duration.zero,
      duration: Duration.zero,
      speed: 1.0,
    );
  }

  AudioPlaybackState copyWith({
    bool? isPlaying,
    bool? isLoading,
    bool? hasError,
    Duration? position,
    Duration? duration,
    double? speed,
    String? errorMessage,
  }) {
    return AudioPlaybackState(
      messageKey: messageKey,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class PreparedAudio {
  final String? cachedPath;
  final Duration? duration;
  final bool fromCache;

  const PreparedAudio({
    required this.cachedPath,
    required this.duration,
    required this.fromCache,
  });
}

class AudioPlaybackService {
  AudioPlaybackService._();

  static final AudioPlaybackService instance = AudioPlaybackService._();

  final AudioPlayer _player = AudioPlayer();
  final Dio _dio = Dio();
  final Map<String, ValueNotifier<AudioPlaybackState>> _states = {};

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  String? _activeMessageKey;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    _bindPlayerStreams();
    _initialized = true;
  }

  ValueListenable<AudioPlaybackState> watch(String messageKey) {
    return _states.putIfAbsent(
      messageKey,
      () => ValueNotifier(AudioPlaybackState.initial(messageKey)),
    );
  }

  Future<void> playOrPause({
    required ChatMessage message,
    required String authToken,
    PreparedAudio? prepared,
  }) async {
    final messageKey = _messageKey(message);
    await initialize();

    if (_activeMessageKey != null && _activeMessageKey != messageKey) {
      await _stopActive(announce: false);
    }

    final state = _stateFor(messageKey);
    if (state.value.isPlaying) {
      await _player.pause();
      _setState(messageKey, state.value.copyWith(isPlaying: false));
      _announce('Paused');
      await HapticFeedback.lightImpact();
      debugPrint('PLAYBACK -> paused for $messageKey');
      return;
    }

    prepared ??= await _ensurePrepared(message: message, authToken: authToken);

    if (_activeMessageKey != messageKey) {
      await _setSourceForMessage(messageKey, message, prepared: prepared);
      _activeMessageKey = messageKey;
    }

    await _player.play();
    _setState(messageKey, state.value.copyWith(isPlaying: true));
    _announce('Playing');
    await HapticFeedback.lightImpact();
    debugPrint('PLAYBACK -> started for $messageKey');
  }

  Future<void> replay({
    required ChatMessage message,
    required String authToken,
    PreparedAudio? prepared,
  }) async {
    final messageKey = _messageKey(message);
    await initialize();

    prepared ??= await _ensurePrepared(message: message, authToken: authToken);

    if (_activeMessageKey != messageKey) {
      await _stopActive(announce: false);
      await _setSourceForMessage(messageKey, message, prepared: prepared);
      _activeMessageKey = messageKey;
    }

    await _player.seek(Duration.zero);
    await _player.play();

    _setState(
      messageKey,
      _stateFor(messageKey).value.copyWith(
            position: Duration.zero,
            isPlaying: true,
          ),
    );

    _announce('Replay started');
    await HapticFeedback.mediumImpact();
    debugPrint('PLAYBACK -> replay for $messageKey');
  }

  Future<void> seekBy({
    required ChatMessage message,
    required Duration offset,
  }) async {
    if (_activeMessageKey == null) return;
    final messageKey = _messageKey(message);
    if (_activeMessageKey != messageKey) return;

    final position = _player.position;
    final duration = _player.duration ?? Duration.zero;
    final next = (position + offset);
    final clamped = next < Duration.zero
        ? Duration.zero
        : (next > duration ? duration : next);

    await _player.seek(clamped);
    _setState(
      messageKey,
      _stateFor(messageKey).value.copyWith(position: clamped),
    );
    debugPrint('PLAYBACK -> seek ${offset.inMilliseconds}ms');
  }

  Future<void> adjustSpeed({
    required ChatMessage message,
    required double delta,
  }) async {
    final messageKey = _messageKey(message);
    if (_activeMessageKey != messageKey) return;

    final current = _player.speed;
    final next = (current + delta).clamp(0.5, 2.5);
    await _player.setSpeed(next);

    _setState(messageKey, _stateFor(messageKey).value.copyWith(speed: next));
    _announce('Speed ${next.toStringAsFixed(1)}x');
    debugPrint('PLAYBACK -> speed $next');
  }

  Future<void> stopAll({bool announce = true}) async {
    await _stopActive(announce: announce);
  }

  Future<PreparedAudio> prepareIfNeeded({
    required ChatMessage message,
    required String authToken,
  }) async {
    await initialize();
    return _ensurePrepared(message: message, authToken: authToken);
  }

  void announceMessageInfo({
    required ChatMessage message,
  }) {
    final messageKey = _messageKey(message);
    final state = _stateFor(messageKey).value;
    final durationLabel = _formatDuration(state.duration);
    final hint = state.isPlaying
        ? 'Double tap to pause'
        : 'Double tap to play';
    _announce('Voice message, $durationLabel, $hint');
    debugPrint('ACCESSIBILITY -> announce info for $messageKey');
  }

  void dispose() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _playerStateSub?.cancel();
    _playbackEventSub?.cancel();
    _player.dispose();
  }

  Future<PreparedAudio> _ensurePrepared({
    required ChatMessage message,
    required String authToken,
  }) async {
    final messageKey = _messageKey(message);
    final state = _stateFor(messageKey);

    _setState(messageKey, state.value.copyWith(isLoading: true));

    try {
      final cachedPath = await _resolveCachedPath(message);
      if (cachedPath != null && await File(cachedPath).exists()) {
        debugPrint('CACHE -> hit for $messageKey');
        _setState(messageKey, state.value.copyWith(isLoading: false));
        return PreparedAudio(
          cachedPath: cachedPath,
          duration: null,
          fromCache: true,
        );
      }

      final audioUrl = message.audioUrl;
      if (audioUrl == null || audioUrl.isEmpty) {
        throw StateError('Missing audio URL');
      }

      final targetPath = await _buildCachePath(messageKey);
      final bytes = await _downloadAudioBytes(
        audioUrl,
        authToken: authToken,
      );
      final file = File(targetPath);
      await file.writeAsBytes(bytes, flush: true);

      debugPrint('CACHE -> saved $targetPath');
      _setState(messageKey, state.value.copyWith(isLoading: false));
      return PreparedAudio(
        cachedPath: targetPath,
        duration: null,
        fromCache: false,
      );
    } catch (e) {
      _setState(
        messageKey,
        state.value.copyWith(
          isLoading: false,
          hasError: true,
          errorMessage: e.toString(),
        ),
      );
      _announce('Audio error');
      await _warnVibration();
      debugPrint('PLAYBACK ERROR -> $e');
      rethrow;
    }
  }

  Future<void> _setSourceForMessage(
    String messageKey,
    ChatMessage message, {
    PreparedAudio? prepared,
  }) async {
    final cachedPath = prepared?.cachedPath ?? await _resolveCachedPath(message);
    if (cachedPath == null || cachedPath.isEmpty) {
      throw StateError('Missing cached audio for $messageKey');
    }

    await _player.setFilePath(cachedPath);
    debugPrint('PLAYBACK -> source set $cachedPath');
  }

  Future<void> _stopActive({required bool announce}) async {
    if (_activeMessageKey == null) return;
    await _player.stop();
    final activeKey = _activeMessageKey!;
    _setState(
      activeKey,
      _stateFor(activeKey).value.copyWith(
            isPlaying: false,
            position: Duration.zero,
          ),
    );
    _activeMessageKey = null;
    if (announce) {
      _announce('Stopped');
    }
    debugPrint('PLAYBACK -> stopped');
  }

  String? get activeMessageKey => _activeMessageKey;

  bool get hasActivePlayback => _activeMessageKey != null;

  bool get isActivePlaying {
    final key = _activeMessageKey;
    if (key == null) return false;
    return _stateFor(key).value.isPlaying;
  }

  Future<bool> toggleActivePlayback({bool announce = true}) async {
    final key = _activeMessageKey;
    if (key == null) return false;
    final state = _stateFor(key);
    if (state.value.isPlaying) {
      await _player.pause();
      _setState(key, state.value.copyWith(isPlaying: false));
      if (announce) {
        _announce('Paused');
      }
      debugPrint('PLAYBACK -> paused for $key');
      return false;
    }

    await _player.play();
    _setState(key, state.value.copyWith(isPlaying: true));
    if (announce) {
      _announce('Playing');
    }
    debugPrint('PLAYBACK -> resumed for $key');
    return true;
  }

  Future<double?> adjustActiveSpeed(double delta, {bool announce = true}) async {
    final key = _activeMessageKey;
    if (key == null) return null;
    final current = _player.speed;
    final next = (current + delta).clamp(0.5, 2.5);
    await _player.setSpeed(next);
    _setState(key, _stateFor(key).value.copyWith(speed: next));
    if (announce) {
      _announce('Speed ${next.toStringAsFixed(1)}x');
    }
    debugPrint('PLAYBACK -> speed $next');
    return next;
  }

  ValueNotifier<AudioPlaybackState> _stateFor(String messageKey) {
    return _states.putIfAbsent(
      messageKey,
      () => ValueNotifier(AudioPlaybackState.initial(messageKey)),
    );
  }

  void _setState(String messageKey, AudioPlaybackState state) {
    final notifier = _stateFor(messageKey);
    notifier.value = state;
  }

  String _messageKey(ChatMessage message) {
    return message.messageId ?? message.localId;
  }

  Future<String?> _resolveCachedPath(ChatMessage message) async {
    final explicitPath = message.localCachedPath;
    if (explicitPath != null && explicitPath.isNotEmpty) {
      return explicitPath;
    }

    final messageKey = _messageKey(message);
    final cachePath = await _buildCachePath(messageKey);
    if (await File(cachePath).exists()) {
      return cachePath;
    }

    return null;
  }

  Future<String> _buildCachePath(String messageKey) async {
    final dir = await getApplicationSupportDirectory();
    final cacheDir = Directory('${dir.path}/audio_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return '${cacheDir.path}/$messageKey.wav';
  }

  Future<List<int>> _downloadAudioBytes(
    String audioUrl, {
    required String authToken,
  }) async {
    debugPrint('AUDIO FETCH -> $audioUrl');
    final response = await _dio.get<List<int>>(
      audioUrl,
      options: Options(
        responseType: ResponseType.bytes,
        headers: {
          'Authorization': 'Bearer $authToken',
          'Accept': 'audio/wav',
        },
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    if (response.statusCode != 200 || response.data == null) {
      throw StateError('Audio download failed (${response.statusCode})');
    }

    return response.data!;
  }

  void _bindPlayerStreams() {
    _positionSub = _player.positionStream.listen((position) {
      if (_activeMessageKey == null) return;
      final key = _activeMessageKey!;
      _setState(
        key,
        _stateFor(key).value.copyWith(position: position),
      );
    });

    _durationSub = _player.durationStream.listen((duration) {
      if (_activeMessageKey == null || duration == null) return;
      final key = _activeMessageKey!;
      _setState(
        key,
        _stateFor(key).value.copyWith(duration: duration),
      );
    });

    _playerStateSub = _player.playerStateStream.listen((state) {
      if (_activeMessageKey == null) return;
      final key = _activeMessageKey!;
      final isPlaying = state.playing;
      _setState(
        key,
        _stateFor(key).value.copyWith(isPlaying: isPlaying),
      );

      if (state.processingState == ProcessingState.completed) {
        _setState(
          key,
          _stateFor(key).value.copyWith(
                isPlaying: false,
                position: _stateFor(key).value.duration,
              ),
        );
        _announce('Audio finished');
      }
    });

    _playbackEventSub = _player.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace stackTrace) async {
        if (_activeMessageKey == null) return;
        final key = _activeMessageKey!;
        _setState(
          key,
          _stateFor(key).value.copyWith(
                hasError: true,
                isLoading: false,
                isPlaying: false,
                errorMessage: error.toString(),
              ),
        );
        _announce('Audio error');
        await _warnVibration();
        debugPrint('PLAYBACK STREAM ERROR -> $error');
      },
    );
  }

  void _announce(String message) {
    SemanticsService.announce(message, TextDirection.ltr);
    debugPrint('ACCESSIBILITY -> $message');
  }

  Future<void> _warnVibration() async {
    final canVibrate = await Vibration.hasVibrator() ?? false;
    if (!canVibrate) return;
    await Vibration.vibrate(duration: 200);
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

