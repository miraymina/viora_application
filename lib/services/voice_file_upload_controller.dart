import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/models/file_search_result.dart';
import 'package:viora/services/document_api_service.dart';
import 'package:viora/services/file_index_repository.dart';
import 'package:viora/services/semantic_file_search_service.dart';
import 'package:viora/services/sound_manager.dart';
import 'package:viora/services/tts_feedback_service.dart';
import 'package:viora/services/voice_service.dart';

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

enum VoiceUploadPhase {
  idle,
  prompting,
  listening,
  confirming,
  searching,
  found,
  notFound,
  multipleMatches,
  uploading,
  complete,
  error,
}

class VoiceUploadState {
  final VoiceUploadPhase phase;
  final String? recognizedText;
  final List<FileSearchResult> results;
  final int selectedIndex;
  final FileSearchResult? selectedFile;
  final double uploadProgress;
  final String? errorMessage;

  const VoiceUploadState({
    this.phase = VoiceUploadPhase.idle,
    this.recognizedText,
    this.results = const [],
    this.selectedIndex = 0,
    this.selectedFile,
    this.uploadProgress = 0.0,
    this.errorMessage,
  });

  VoiceUploadState copyWith({
    VoiceUploadPhase? phase,
    String? recognizedText,
    List<FileSearchResult>? results,
    int? selectedIndex,
    FileSearchResult? selectedFile,
    double? uploadProgress,
    String? errorMessage,
  }) {
    return VoiceUploadState(
      phase: phase ?? this.phase,
      recognizedText: recognizedText ?? this.recognizedText,
      results: results ?? this.results,
      selectedIndex: selectedIndex ?? this.selectedIndex,
      selectedFile: selectedFile ?? this.selectedFile,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

// ---------------------------------------------------------------------------
// Callback for navigation after successful upload
// ---------------------------------------------------------------------------

typedef OnFileSelected = void Function({
  required String documentName,
  required int documentId,
  required String filePath,
  String? authToken,
});

// ---------------------------------------------------------------------------
// Controller
// ---------------------------------------------------------------------------

class VoiceFileUploadController {
  VoiceFileUploadController({
    required this.onFileSelected,
    VoiceService? voiceService,
    SemanticFileSearchService? searchService,
    DocumentApiService? documentApiService,
    FileIndexRepository? repository,
  })  : _voiceService = voiceService ?? VoiceService(),
        _searchService = searchService ?? SemanticFileSearchService(),
        _documentApiService = documentApiService ?? DocumentApiService(),
        _repository = repository ?? FileIndexRepository.instance {
    _feedback = TtsFeedbackService(_tts);
  }

  // Dependencies
  final VoiceService _voiceService;
  final SemanticFileSearchService _searchService;
  final DocumentApiService _documentApiService;
  final FileIndexRepository _repository;
  final FlutterTts _tts = FlutterTts();
  late final TtsFeedbackService _feedback;
  final SoundManager _sfx = SoundManager.instance;

  // Callback
  final OnFileSelected onFileSelected;

  // State
  final ValueNotifier<VoiceUploadState> state =
      ValueNotifier(const VoiceUploadState());

  bool _disposed = false;

  // Debounce
  Timer? _debounceTimer;
  String? _lastProcessedText;

  // STT locale
  static const String _sttLocale = 'en-US';

  // -------------------------------------------------------------------------
  // Lifecycle
  // -------------------------------------------------------------------------

  /// Call once the screen is ready. Kicks off the prompt → listen flow.
  Future<void> start() async {
    if (_disposed) return;
    debugPrint('VOICE UPLOAD -> screen opened');

    // Make sure the index is initialized & cached.
    try {
      await _repository.initialize();
    } catch (_) {
      debugPrint('VOICE UPLOAD -> index init skipped');
    }

    await _promptForFileName();
  }

  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _voiceService.stopListening();
    _feedback.dispose();
    _tts.stop();
    state.dispose();
    debugPrint('VOICE UPLOAD -> disposed');
  }

  // -------------------------------------------------------------------------
  // Phase 1 — Prompt
  // -------------------------------------------------------------------------

  Future<void> _promptForFileName() async {
    if (_disposed) return;
    _emit(const VoiceUploadState(phase: VoiceUploadPhase.prompting));
    debugPrint('VOICE UPLOAD -> prompting user');

    await _feedback.scheduleFilePrompt();

    // Small pause so TTS finishes before mic opens.
    await Future.delayed(const Duration(milliseconds: 400));

    if (_disposed) return;
    await _startListening();
  }

  // -------------------------------------------------------------------------
  // Phase 2 — Listen
  // -------------------------------------------------------------------------

  Future<void> _startListening() async {
    if (_disposed) return;
    _emit(state.value.copyWith(phase: VoiceUploadPhase.listening));
    debugPrint('VOICE UPLOAD -> listening started');

    await _voiceService.listenForFileName(
      locale: _sttLocale,
      onResult: _onSpeechResult,
      onError: _onSpeechError,
    );
  }

  void _onSpeechResult(String text, bool isFinal) {
    if (_disposed) return;
    debugPrint('VOICE UPLOAD -> speech recognized: "$text" (final: $isFinal)');

    // Update partial text live.
    _emit(state.value.copyWith(recognizedText: text));

    if (!isFinal) return;

    // Debounce: prevent duplicate processing for the same text.
    if (_lastProcessedText == text) {
      debugPrint('VOICE UPLOAD -> duplicate text ignored');
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _lastProcessedText = text;
      _confirmAndSearch(text);
    });
  }

  void _onSpeechError() {
    if (_disposed) return;
    debugPrint('VOICE UPLOAD -> speech error / empty');
    _feedback.scheduleSpeechNotUnderstood();

    // Auto-retry after a brief pause.
    Future.delayed(const Duration(seconds: 2), () {
      if (_disposed) return;
      debugPrint('VOICE UPLOAD -> retry triggered');
      _promptForFileName();
    });
  }

  // -------------------------------------------------------------------------
  // Phase 3 — Confirm + Phase 4 — Search
  // -------------------------------------------------------------------------

  Future<void> _confirmAndSearch(String spokenText) async {
    if (_disposed) return;

    // Phase 3 — Confirm
    _emit(state.value.copyWith(
      phase: VoiceUploadPhase.confirming,
      recognizedText: spokenText,
    ));
    debugPrint('VOICE UPLOAD -> confirming: "$spokenText"');

    await _feedback.scheduleFileConfirmation(spokenText);
    await Future.delayed(const Duration(milliseconds: 300));

    if (_disposed) return;

    // Phase 4 — Search
    _emit(state.value.copyWith(phase: VoiceUploadPhase.searching));
    debugPrint('VOICE UPLOAD -> search started for: "$spokenText"');

    final results = await _searchService.search(spokenText, limit: 5);
    debugPrint('VOICE UPLOAD -> search returned ${results.length} results');

    if (_disposed) return;

    if (results.isEmpty) {
      _handleNotFound();
    } else if (results.length == 1) {
      _handleSingleMatch(results.first);
    } else {
      _handleMultipleMatches(results);
    }
  }

  // -------------------------------------------------------------------------
  // Phase 5 — File Found (single match)
  // -------------------------------------------------------------------------

  Future<void> _handleSingleMatch(FileSearchResult result) async {
    if (_disposed) return;
    _emit(state.value.copyWith(
      phase: VoiceUploadPhase.found,
      selectedFile: result,
      results: [result],
      selectedIndex: 0,
    ));
    debugPrint('VOICE UPLOAD -> file found: ${result.entry.originalName}');

    await _feedback.scheduleFileFound();
    await Future.delayed(const Duration(milliseconds: 300));

    if (_disposed) return;
    await _uploadFile(result);
  }

  // -------------------------------------------------------------------------
  // Phase 6 — File Not Found
  // -------------------------------------------------------------------------

  Future<void> _handleNotFound() async {
    if (_disposed) return;
    _emit(state.value.copyWith(
      phase: VoiceUploadPhase.notFound,
      results: [],
    ));
    debugPrint('VOICE UPLOAD -> file not found');

    await _feedback.scheduleFileNotFound();

    // Auto-restart listening after announcement finishes.
    await Future.delayed(const Duration(seconds: 2));
    if (_disposed) return;
    debugPrint('VOICE UPLOAD -> retry triggered (not found)');
    _lastProcessedText = null;
    await _startListening();
  }

  // -------------------------------------------------------------------------
  // Phase 7 — Multiple Matches
  // -------------------------------------------------------------------------

  Future<void> _handleMultipleMatches(List<FileSearchResult> results) async {
    if (_disposed) return;
    _emit(state.value.copyWith(
      phase: VoiceUploadPhase.multipleMatches,
      results: results,
      selectedIndex: 0,
    ));
    debugPrint('VOICE UPLOAD -> multiple matches: ${results.length}');

    await _feedback.scheduleMultipleMatches();
    await Future.delayed(const Duration(milliseconds: 400));

    if (_disposed) return;

    // Read out each result name.
    for (var i = 0; i < results.length; i++) {
      if (_disposed) return;
      final name = results[i].entry.originalName;
      await _feedback.speakNow('${i + 1}. $name');
      await Future.delayed(const Duration(milliseconds: 200));
    }

    // Announce gesture instructions.
    if (!_disposed) {
      await _feedback.speakNow(
        'Swipe up or down to navigate. Double tap to select.',
      );
    }
  }

  /// Navigate to the next result in multi-match mode.
  void nextResult() {
    if (state.value.phase != VoiceUploadPhase.multipleMatches) return;
    final results = state.value.results;
    if (results.isEmpty) return;

    final next = (state.value.selectedIndex + 1) % results.length;
    _emit(state.value.copyWith(selectedIndex: next));
    debugPrint('VOICE UPLOAD -> navigate next: $next');

    final name = results[next].entry.originalName;
    _feedback.speakNow('${next + 1}. $name');
  }

  /// Navigate to the previous result in multi-match mode.
  void previousResult() {
    if (state.value.phase != VoiceUploadPhase.multipleMatches) return;
    final results = state.value.results;
    if (results.isEmpty) return;

    final prev = (state.value.selectedIndex - 1 + results.length) %
        results.length;
    _emit(state.value.copyWith(selectedIndex: prev));
    debugPrint('VOICE UPLOAD -> navigate previous: $prev');

    final name = results[prev].entry.originalName;
    _feedback.speakNow('${prev + 1}. $name');
  }

  /// Select the currently focused result in multi-match mode.
  Future<void> selectCurrent() async {
    if (state.value.phase != VoiceUploadPhase.multipleMatches) return;
    final results = state.value.results;
    if (results.isEmpty) return;

    final selected = results[state.value.selectedIndex];
    debugPrint(
      'VOICE UPLOAD -> selected: ${selected.entry.originalName}',
    );
    _emit(state.value.copyWith(
      phase: VoiceUploadPhase.found,
      selectedFile: selected,
    ));

    await _feedback.scheduleFileFound();
    await Future.delayed(const Duration(milliseconds: 300));

    if (_disposed) return;
    await _uploadFile(selected);
  }

  /// Re-announce the current item in multi-match mode (single tap).
  void repeatCurrent() {
    if (state.value.phase == VoiceUploadPhase.multipleMatches) {
      final results = state.value.results;
      if (results.isEmpty) return;
      final name = results[state.value.selectedIndex].entry.originalName;
      _feedback.speakNow(name);
    } else {
      // In any other phase, re-announce the current state.
      _announceCurrentPhase();
    }
  }

  /// Restart the entire flow from scratch.
  Future<void> restart() async {
    _lastProcessedText = null;
    _debounceTimer?.cancel();
    await _voiceService.stopListening();
    await _promptForFileName();
  }

  // -------------------------------------------------------------------------
  // Upload
  // -------------------------------------------------------------------------

  Future<void> _uploadFile(FileSearchResult result) async {
    if (_disposed) return;
    _emit(state.value.copyWith(
      phase: VoiceUploadPhase.uploading,
      selectedFile: result,
      uploadProgress: 0.0,
    ));
    debugPrint('VOICE UPLOAD -> uploading: ${result.entry.originalName}');

    // Play file-processing sound effect.
    await _sfx.play(AppSound.fileProcess);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');

      // Simulate upload progress for better UX feedback.
      _emit(state.value.copyWith(uploadProgress: 0.3));

      final documentId = await _documentApiService.uploadDocument(
        filePath: result.entry.path,
        authToken: token,
      );

      if (_disposed) return;

      if (documentId == null) {
        debugPrint('VOICE UPLOAD -> upload failed (null documentId)');
        await _sfx.play(AppSound.uploadError);
        _emit(state.value.copyWith(
          phase: VoiceUploadPhase.error,
          errorMessage: 'Upload failed',
        ));
        await _feedback.speakNow('Upload failed. Please try again.');
        return;
      }

      _emit(state.value.copyWith(
        phase: VoiceUploadPhase.complete,
        uploadProgress: 1.0,
      ));
      debugPrint('VOICE UPLOAD -> upload complete, documentId: $documentId');

      // Play upload-success sound effect.
      await _sfx.play(AppSound.uploadSuccess);

      // Update last-opened timestamp.
      if (result.entry.id != null) {
        await _repository.updateLastOpened(result.entry.id!, DateTime.now());
      }

      await _feedback.scheduleUploadComplete();
      await Future.delayed(const Duration(milliseconds: 500));

      if (_disposed) return;

      // Notify the screen to navigate.
      debugPrint('VOICE UPLOAD -> file uploaded, navigating to chat');
      onFileSelected(
        documentName: result.entry.originalName,
        documentId: documentId,
        filePath: result.entry.path,
        authToken: token,
      );
    } catch (e) {
      debugPrint('VOICE UPLOAD -> upload error: $e');
      if (_disposed) return;
      await _sfx.play(AppSound.uploadError);
      _emit(state.value.copyWith(
        phase: VoiceUploadPhase.error,
        errorMessage: e.toString(),
      ));
      await _feedback.speakNow('Upload failed. Please try again.');
    }
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  void _emit(VoiceUploadState next) {
    if (_disposed) return;
    state.value = next;
  }

  void _announceCurrentPhase() {
    switch (state.value.phase) {
      case VoiceUploadPhase.idle:
      case VoiceUploadPhase.prompting:
        _feedback.speakNow('Getting ready to listen');
        break;
      case VoiceUploadPhase.listening:
        _feedback.speakNow('Listening now. Say the file name.');
        break;
      case VoiceUploadPhase.confirming:
      case VoiceUploadPhase.searching:
        _feedback.speakNow('Searching for the file');
        break;
      case VoiceUploadPhase.found:
        final name = state.value.selectedFile?.entry.originalName ?? '';
        _feedback.speakNow('Found $name');
        break;
      case VoiceUploadPhase.notFound:
        _feedback.speakNow('File not found');
        break;
      case VoiceUploadPhase.multipleMatches:
        final count = state.value.results.length;
        _feedback.speakNow('$count files found');
        break;
      case VoiceUploadPhase.uploading:
        _feedback.speakNow('Uploading the file');
        break;
      case VoiceUploadPhase.complete:
        _feedback.speakNow('File uploaded successfully');
        break;
      case VoiceUploadPhase.error:
        _feedback.speakNow('Something went wrong. Please try again.');
        break;
    }
  }
}
