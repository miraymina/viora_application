import 'dart:io';

import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'homePage_screen.dart';

class SceneUnderstandingScreen extends StatefulWidget {
  const SceneUnderstandingScreen({super.key});

  @override
  State<SceneUnderstandingScreen> createState() =>
      _SceneUnderstandingScreenState();
}

class _SceneUnderstandingScreenState extends State<SceneUnderstandingScreen> {
  CameraController? _controller;

  final Dio _dio = Dio();
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _isLoading = false;
  String? _token;

  final String baseUrl = "http://192.168.1.94:5000";

  String get uploadUrl => "$baseUrl/api/Document/upload-image";

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _initCamera();
    await _initTts();
    await _loadToken();
  }

  // ================= TOKEN =================
  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString("accessToken");

    debugPrint("TOKEN -> $_token");

    if (_token == null || _token!.isEmpty) {
      await _speak("You are not logged in");
    }
  }

  // ================= TTS =================
  Future<void> _initTts() async {
    await _tts.setLanguage("en-US");
    await _tts.setSpeechRate(0.5);
    await _speak("Scene mode ready. Double tap to capture image. Long press to return to Home page.");
  }

  Future<void> _speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }

  // ================= CAMERA =================
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      final backCamera = cameras.first;

      _controller = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await _controller!.initialize();

      if (mounted) setState(() {});
    } catch (e) {
      debugPrint("CAMERA ERROR: $e");
      await _speak("Camera failed");
    }
  }

  // ================= CAPTURE =================
  Future<void> _captureImage() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    try {
      setState(() => _isLoading = true);

      await HapticFeedback.mediumImpact();
      await _speak("Capturing image");

      final image = await _controller!.takePicture();

      debugPrint("IMAGE PATH -> ${image.path}");

      await _uploadImage(File(image.path));
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint("CAPTURE ERROR: $e");
      await _speak("Capture failed");
    }
  }

  // ================= UPLOAD IMAGE =================
  Future<void> _uploadImage(File imageFile) async {
    if (_token == null || _token!.isEmpty) {
      setState(() => _isLoading = false);
      await _speak("Please login first");
      return;
    }

    try {
      debugPrint("START UPLOAD");

      final formData = FormData.fromMap({
        "file": await MultipartFile.fromFile(
          imageFile.path,
          filename: "image.jpg",
        ),
      });

      final response = await _dio.post(
        uploadUrl,
        data: formData,
        options: Options(
          headers: {
            "Authorization": "Bearer $_token",
          },
          contentType: "multipart/form-data",
          responseType: ResponseType.bytes, // IMPORTANT (your backend returns audio)
          validateStatus: (status) => status != null && status < 600,
        ),
      );

      setState(() => _isLoading = false);

      debugPrint("UPLOAD STATUS -> ${response.statusCode}");

      if (response.statusCode == null) {
        await _speak("No response from server");
        return;
      }

      if (response.statusCode != 200) {
        debugPrint("UPLOAD FAILED BODY -> ${response.data}");
        await _speak("Server error occurred");
        return;
      }

      final bytes = response.data;

      if (bytes == null || bytes is! List<int>) {
        await _speak("Invalid audio response");
        return;
      }

      final file = File(
        "${Directory.systemTemp.path}/scene_${DateTime.now().millisecondsSinceEpoch}.mp3",
      );

      await file.writeAsBytes(bytes, flush: true);

      await _playAudio(file);

      await _speak("Done");
    } catch (e, stack) {
      setState(() => _isLoading = false);

      debugPrint("NETWORK ERROR: $e");
      debugPrint("STACK: $stack");

      await _speak("Network error occurred");
    }
  }

  // ================= PLAY AUDIO =================
  Future<void> _playAudio(File file) async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(DeviceFileSource(file.path));
    } catch (e) {
      debugPrint("AUDIO ERROR: $e");
      await _speak("Cannot play audio");
    }
  }

  // ================= CLEANUP =================
  @override
  void dispose() {
    _controller?.dispose();
    _tts.stop();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _goToHome() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const HomeScreen(),
      ),
    );
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _controller == null || !_controller!.value.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : GestureDetector(
        onDoubleTap: _captureImage,
        onLongPress: _goToHome,
        child: Stack(
          children: [
            SizedBox.expand(
              child: CameraPreview(_controller!),
            ),
            if (_isLoading)
              const Center(child: CircularProgressIndicator()),
            const Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  "Double tap to capture",
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}