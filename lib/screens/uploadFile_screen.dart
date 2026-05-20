import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/Chat_Screen.dart';
import 'package:viora/services/document_api_service.dart';
import 'package:viora/services/global_gesture_controller.dart';
import 'package:viora/services/voice_file_upload_controller.dart';

/// Voice-first file upload screen for blind users.
///
/// When the screen opens:
/// 1. The assistant speaks a prompt asking for the file name.
/// 2. The user speaks the file name.
/// 3. The assistant confirms what it heard.
/// 4. A local fuzzy/semantic search runs.
/// 5. If one match → auto-upload and navigate to chat.
///    If multiple → read options, user navigates via gestures.
///    If none → ask the user to try again.
///
/// Gestures (multi-match mode):
/// - Single tap  → repeat current option
/// - Double tap  → select current option
/// - Swipe up    → next result
/// - Swipe down  → previous result
/// - Long press  → cancel / go back
/// - Swipe right → fallback manual file picker
class UploadfileScreen extends StatefulWidget {
  const UploadfileScreen({super.key});

  @override
  State<UploadfileScreen> createState() => _UploadfileScreenState();
}

class _UploadfileScreenState extends State<UploadfileScreen>
    with SingleTickerProviderStateMixin {
  late final VoiceFileUploadController _controller;
  late final GlobalGestureController _gestureController;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _controller = VoiceFileUploadController(
      onFileSelected: _navigateToChat,
    );

    _gestureController = GlobalGestureController(
      onSingleTap: _handleSingleTap,
      onDoubleTap: _handleDoubleTap,
      onTripleTap: _handleTripleTap,
      onLongPress: _handleLongPress,
      onSwipeRight: _handleSwipeRight,
      onSwipeUp: _handleSwipeUp,
      onSwipeDown: _handleSwipeDown,
    );

    // Start the voice flow once the widget tree is ready.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.start();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _gestureController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Navigation callback — fires when a file is selected & uploaded
  // ---------------------------------------------------------------------------

  void _navigateToChat({
    required String documentName,
    required int documentId,
    required String filePath,
    String? authToken,
  }) {
    if (!mounted) return;
    debugPrint('NAVIGATION -> intent: open_document document: $documentName');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          intent: 'open_document',
          documentName: documentName,
          documentId: documentId,
          authToken: authToken,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Fallback — manual file picker (swipe right escape hatch)
  // ---------------------------------------------------------------------------

  Future<void> _pickFileManually() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'txt'],
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        final filePath = file.path;
        if (filePath == null || filePath.isEmpty) return;

        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('accessToken');

        final docService = DocumentApiService();
        final documentId = await docService.uploadDocument(
          filePath: filePath,
          authToken: token,
        );

        if (documentId == null) {
          debugPrint('MANUAL UPLOAD -> failed');
          return;
        }

        if (!mounted) return;
        _navigateToChat(
          documentName: file.name,
          documentId: documentId,
          filePath: filePath,
          authToken: token,
        );
      }
    } catch (e) {
      debugPrint('MANUAL PICK ERROR -> $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Gesture handlers
  // ---------------------------------------------------------------------------

  void _handleSingleTap() {
    debugPrint('GESTURE -> single tap (repeat/announce)');
    HapticFeedback.lightImpact();
    _controller.repeatCurrent();
  }

  void _handleDoubleTap() {
    debugPrint('GESTURE -> double tap (select)');
    HapticFeedback.mediumImpact();
    final phase = _controller.state.value.phase;
    if (phase == VoiceUploadPhase.multipleMatches) {
      _controller.selectCurrent();
    } else if (phase == VoiceUploadPhase.notFound ||
        phase == VoiceUploadPhase.error) {
      _controller.restart();
    }
  }

  void _handleTripleTap() {
    debugPrint('GESTURE -> triple tap (restart)');
    HapticFeedback.heavyImpact();
    _controller.restart();
  }

  void _handleLongPress() {
    debugPrint('GESTURE -> long press (go back)');
    HapticFeedback.heavyImpact();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _handleSwipeRight() {
    debugPrint('GESTURE -> swipe right (manual picker)');
    HapticFeedback.mediumImpact();
    _pickFileManually();
  }

  void _handleSwipeUp() {
    debugPrint('GESTURE -> swipe up (next)');
    HapticFeedback.lightImpact();
    _controller.nextResult();
  }

  void _handleSwipeDown() {
    debugPrint('GESTURE -> swipe down (previous)');
    HapticFeedback.lightImpact();
    _controller.previousResult();
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _gestureController.handleTap,
      onLongPress: _gestureController.handleLongPress,
      onHorizontalDragEnd: _gestureController.handleHorizontalDragEnd,
      onVerticalDragEnd: _gestureController.handleVerticalDragEnd,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Semantics(
          label: 'Voice file upload',
          hint:
              'Speak the file name. Swipe up or down to navigate results. Double tap to select. Long press to go back.',
          child: SafeArea(
            child: ValueListenableBuilder<VoiceUploadState>(
              valueListenable: _controller.state,
              builder: (context, uploadState, _) {
                return Column(
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.only(top: 30, bottom: 10),
                      child: Text(
                        getLang(context, "file_upload"),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),

                    // Main content
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: _buildPhaseContent(uploadState),
                        ),
                      ),
                    ),

                    // Bottom status bar
                    _buildBottomBar(uploadState),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Phase-specific content
  // ---------------------------------------------------------------------------

  Widget _buildPhaseContent(VoiceUploadState uploadState) {
    switch (uploadState.phase) {
      case VoiceUploadPhase.idle:
      case VoiceUploadPhase.prompting:
        return _buildPromptingView();

      case VoiceUploadPhase.listening:
        return _buildListeningView(uploadState);

      case VoiceUploadPhase.confirming:
      case VoiceUploadPhase.searching:
        return _buildSearchingView(uploadState);

      case VoiceUploadPhase.found:
        return _buildFoundView(uploadState);

      case VoiceUploadPhase.notFound:
        return _buildNotFoundView();

      case VoiceUploadPhase.multipleMatches:
        return _buildMultipleMatchesView(uploadState);

      case VoiceUploadPhase.uploading:
        return _buildUploadingView(uploadState);

      case VoiceUploadPhase.complete:
        return _buildCompleteView(uploadState);

      case VoiceUploadPhase.error:
        return _buildErrorView(uploadState);
    }
  }

  Widget _buildPromptingView() {
    return Semantics(
      liveRegion: true,
      label: 'Preparing to listen for file name',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _animatedMicIcon(Colors.black54),
          const SizedBox(height: 24),
          const Text(
            'قول اسم الملف...',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListeningView(VoiceUploadState uploadState) {
    return Semantics(
      liveRegion: true,
      label: 'Listening for file name',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _animatedMicIcon(Colors.red),
          const SizedBox(height: 24),
          const Text(
            'بسمعك...',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Colors.red,
            ),
          ),
          if (uploadState.recognizedText != null &&
              uploadState.recognizedText!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                uploadState.recognizedText!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  color: Colors.black54,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchingView(VoiceUploadState uploadState) {
    return Semantics(
      liveRegion: true,
      label: 'Searching for file: ${uploadState.recognizedText}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              color: Colors.black,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'بدور على "${uploadState.recognizedText}"',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoundView(VoiceUploadState uploadState) {
    final name = uploadState.selectedFile?.entry.originalName ?? '';
    return Semantics(
      liveRegion: true,
      label: 'File found: $name',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline,
              size: 64, color: Colors.green),
          const SizedBox(height: 24),
          const Text(
            'لقيت الملف!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotFoundView() {
    return Semantics(
      liveRegion: true,
      label: 'File not found. Listening again.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off, size: 64, color: Colors.orange),
          const SizedBox(height: 24),
          const Text(
            'ملقتش الملف',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Colors.orange,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'هسمعك تاني...',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildMultipleMatchesView(VoiceUploadState uploadState) {
    final results = uploadState.results;
    final selected = uploadState.selectedIndex;

    return Semantics(
      liveRegion: true,
      label:
          'Multiple files found. Currently on ${selected + 1} of ${results.length}.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'لقيت ${results.length} ملفات',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 24),

          // List of results with highlight on selected
          ...results.asMap().entries.map((entry) {
            final index = entry.key;
            final result = entry.value;
            final isSelected = index == selected;

            return Semantics(
              selected: isSelected,
              label:
                  '${index + 1}. ${result.entry.originalName}',
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.black : Colors.white,
                  border: Border.all(
                    color: isSelected ? Colors.black : Colors.grey.shade300,
                    width: isSelected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${index + 1}. ${result.entry.originalName}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight:
                        isSelected ? FontWeight.w700 : FontWeight.w400,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            );
          }),

          const SizedBox(height: 20),
          const Text(
            'سوايب لفوق/تحت للتنقل • ضغطتين للاختيار',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.black45),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadingView(VoiceUploadState uploadState) {
    final name = uploadState.selectedFile?.entry.originalName ?? '';
    return Semantics(
      liveRegion: true,
      label: 'Uploading file: $name',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              color: Colors.black,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'بنرفع $name',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: LinearProgressIndicator(
              value: uploadState.uploadProgress > 0
                  ? uploadState.uploadProgress
                  : null,
              color: Colors.black,
              backgroundColor: Colors.grey.shade200,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompleteView(VoiceUploadState uploadState) {
    final name = uploadState.selectedFile?.entry.originalName ?? '';
    return Semantics(
      liveRegion: true,
      label: 'Upload complete: $name',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_done_outlined,
              size: 64, color: Colors.green),
          const SizedBox(height: 24),
          const Text(
            'تم رفع الملف بنجاح!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(VoiceUploadState uploadState) {
    return Semantics(
      liveRegion: true,
      label: 'Upload error. Double tap to retry.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 24),
          const Text(
            'حصل مشكلة',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Colors.red,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'اضغط مرتين عشان تحاول تاني',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Shared widgets
  // ---------------------------------------------------------------------------

  Widget _animatedMicIcon(Color color) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final scale = 1.0 + (_pulseController.value * 0.15);
        return Transform.scale(
          scale: scale,
          child: Icon(Icons.mic, size: 64, color: color),
        );
      },
    );
  }

  Widget _buildBottomBar(VoiceUploadState uploadState) {
    String statusText;
    switch (uploadState.phase) {
      case VoiceUploadPhase.idle:
      case VoiceUploadPhase.prompting:
        statusText = 'جاهزين نسمعك';
        break;
      case VoiceUploadPhase.listening:
        statusText = 'بسمعك...';
        break;
      case VoiceUploadPhase.confirming:
        statusText = 'فاهمينك...';
        break;
      case VoiceUploadPhase.searching:
        statusText = 'بندور...';
        break;
      case VoiceUploadPhase.found:
        statusText = 'لقينا الملف';
        break;
      case VoiceUploadPhase.notFound:
        statusText = 'ملقيناش الملف';
        break;
      case VoiceUploadPhase.multipleMatches:
        statusText = 'اختار من ${uploadState.results.length} ملفات';
        break;
      case VoiceUploadPhase.uploading:
        statusText = 'بنرفع...';
        break;
      case VoiceUploadPhase.complete:
        statusText = 'تم!';
        break;
      case VoiceUploadPhase.error:
        statusText = 'خطأ';
        break;
    }

    return Semantics(
      label: 'Status: $statusText',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
        ),
        child: Text(
          statusText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
