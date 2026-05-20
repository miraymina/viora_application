import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/reset_password.dart';
import 'package:viora/screens/welcome_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final FlutterTts tts = FlutterTts();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController motherNameController = TextEditingController();
  final TextEditingController birthCityController = TextEditingController();

  final FocusNode usernameFocus = FocusNode();
  final FocusNode motherFocus = FocusNode();
  final FocusNode cityFocus = FocusNode();

  String currentFieldName = "";

  late stt.SpeechToText _speech;
  bool _isListening = false;
  bool _autoNavigated = false;

  int tapCount = 0;
  DateTime lastTapTime = DateTime.now();

  static const double _minSttConfidence = 0.20;
  static const int _maxSttRetries = 1;
  int _sttRetryCount = 0;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await tts.speak(
        "Forgot password page. "
            "Tap any field to start speaking. "
            "Long press anywhere to stop recording. "
            "Triple tap to return to welcome page.",
      );
    });
  }

  @override
  void dispose() {
    tts.stop();
    _speech.stop();

    usernameFocus.dispose();
    motherFocus.dispose();
    cityFocus.dispose();

    super.dispose();
  }

  // 🎤 Start listening (same as SignUp)
  Future<void> _listenToField(
      TextEditingController controller, String fieldName, {required bool isEmailField}) async {
    if (_isListening) return;
    _sttRetryCount = 0;
    await _startListening(controller, fieldName, isEmailField, announce: true);
  }

  String _resolveLocaleId() {
    final locale = Localizations.localeOf(context);
    return locale.toLanguageTag();
  }

  String _normalizeSpaces(String text) {
    if (text.isEmpty) return text;
    final buffer = StringBuffer();
    var lastWasSpace = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (ch == ' ') {
        if (!lastWasSpace) {
          buffer.write(' ');
          lastWasSpace = true;
        }
      } else {
        buffer.write(ch);
        lastWasSpace = false;
      }
    }
    var normalized = buffer.toString();
    if (normalized.startsWith(' ')) {
      normalized = normalized.substring(1);
    }
    if (normalized.endsWith(' ')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  String _applyWordSymbolMapping(String text) {
    final words = text.split(' ');
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      if (word == 'at') {
        words[i] = '@';
      } else if (word == 'dot') {
        words[i] = '.';
      } else if (word == 'underscore') {
        words[i] = '_';
      } else if (word == 'dash' || word == 'hyphen') {
        words[i] = '-';
      } else if (word == 'plus') {
        words[i] = '+';
      } else if (word == 'space') {
        words[i] = ' ';
      }
    }
    return words.join(' ');
  }

  String _compactSymbolSpacing(String text) {
    const symbols = ['@', '.', '_', '-', '+'];
    var compacted = text;
    for (final symbol in symbols) {
      compacted = compacted.replaceAll(' $symbol ', symbol);
      compacted = compacted.replaceAll(' $symbol', symbol);
      compacted = compacted.replaceAll('$symbol ', symbol);
    }
    return compacted;
  }

  String _processSttText({
    required String rawText,
    required bool isEmailField,
  }) {
    print("RAW STT -> $rawText");

    final lower = isEmailField ? rawText.toLowerCase() : rawText;
    final mapped = _applyWordSymbolMapping(lower);
    print("MAPPED TEXT -> $mapped");

    final compacted = _compactSymbolSpacing(mapped);
    final finalText = isEmailField
        ? compacted.replaceAll(' ', '')
        : _normalizeSpaces(compacted);

    print("FINAL TEXT -> $finalText");
    return finalText;
  }

  Future<void> _startListening(
    TextEditingController controller,
    String fieldName,
    bool isEmailField, {
    required bool announce,
  }) async {
    print("Listening...");
    bool available = await _speech.initialize(
      onStatus: (status) => print("STT STATUS -> $status"),
      onError: (error) {
        print("STT ERROR -> $error");
        if (mounted) {
          setState(() => _isListening = false);
        }
      },
    );
    if (!available) {
      print("STT ERROR -> not available");
      await tts.speak("Speech recognition not available");
      return;
    }

    currentFieldName = fieldName;

    setState(() => _isListening = true);
    if (announce) {
      await tts.speak(
          "$fieldName field. You may speak or type your answer."
      );
      await tts.speak("Long press anywhere to stop recording.");
    }

    _speech.listen(
      listenMode: stt.ListenMode.dictation,
      localeId: _resolveLocaleId(),
      partialResults: true,
      onResult: (result) async {
        final rawText = result.recognizedWords;
        if (rawText.trim().isEmpty) {
          if (result.finalResult) {
            print("STT EMPTY RESULT");
            await _retryListening(controller, fieldName, isEmailField);
          }
          return;
        }

        if (!result.finalResult) {
          print("PARTIAL STT -> $rawText");
        }

        final processed = _processSttText(
          rawText: rawText,
          isEmailField: isEmailField,
        );

        if (result.finalResult) {
          print("FINAL STT -> $processed");
        }

        if (!result.finalResult || processed.isNotEmpty) {
          setState(() {
            controller.text = processed;
          });
        }

        if (result.finalResult) {
          final confidence = result.confidence;
          if (confidence < _minSttConfidence) {
            print("STT ERROR -> low confidence ($confidence)");
            await _retryListening(controller, fieldName, isEmailField);
            return;
          }
          setState(() => _isListening = false);
          _checkAutoNavigate();
        }
      },
    );
  }

  Future<void> _retryListening(
    TextEditingController controller,
    String fieldName,
    bool isEmailField,
  ) async {
    if (_sttRetryCount >= _maxSttRetries) {
      setState(() => _isListening = false);
      return;
    }
    _sttRetryCount++;
    await _speech.stop();
    setState(() => _isListening = false);
    await Future.delayed(const Duration(milliseconds: 300));
    await _startListening(controller, fieldName, isEmailField, announce: false);
  }

  // ⛔ Stop listening
  Future<void> _stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    setState(() => _isListening = false);
    //await tts.speak("Input recorded");
    await tts.speak("$currentFieldName recorded");
  }

  // ✅ Auto navigation (SAME LOGIC AS SIGNUP)
  void _checkAutoNavigate() {
    if (_autoNavigated) return;

    if (usernameController.text.isNotEmpty &&
        motherNameController.text.isNotEmpty &&
        birthCityController.text.isNotEmpty) {
      _autoNavigated = true;

      Future.delayed(const Duration(milliseconds: 600), () async {
        await tts.speak("All information received. Verification successful.");

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(
              username: usernameController.text,
            ),
          ),
        );
      });
    }
  }

  // 👆 Triple tap → Welcome
  void handleTap() {
    DateTime now = DateTime.now();
    if (now.difference(lastTapTime) < const Duration(milliseconds: 350)) {
      tapCount++;
      if (tapCount == 3) {
        tapCount = 0;
        _goToWelcome();
      }
    } else {
      tapCount = 1;
    }
    lastTapTime = now;
  }

  void _goToWelcome() {
    tts.stop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (_) => false,
    );
  }

  void _goToLogin() {
    tts.stop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
    );
  }

  // 🎙️ Voice-only text field
  Widget voiceTextField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool isEmailField = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withOpacity(0.3), width: 1.5),
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        readOnly: false,
        style: const TextStyle(color: Colors.black),
        onTap: () async {
          FocusScope.of(context).requestFocus(focusNode);
          await _listenToField(controller, label, isEmailField: isEmailField);
        },
        validator: (value) =>
        value == null || value.isEmpty
            ? '${getLang(context, "please_enter")} $label'
            : null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black),
          border: InputBorder.none,
          suffixIcon: Icon(
            _isListening ? Icons.mic : Icons.mic_none,
            color: Colors.black,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: handleTap,
      onLongPress: _stopListening,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  Text(
                    getLang(context, "forgot_password"),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 40),

                  voiceTextField(
                    label: getLang(context, "username"),
                    controller: usernameController,
                    focusNode: usernameFocus,
                    isEmailField: true,
                  ),
                  const SizedBox(height: 25),

                  voiceTextField(
                    label: getLang(context, "mother_name"),
                    controller: motherNameController,
                    focusNode: motherFocus,
                  ),
                  const SizedBox(height: 25),

                  voiceTextField(
                    label: getLang(context, "city_birth"),
                    controller: birthCityController,
                    focusNode: cityFocus,
                  ),
                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ResetPasswordScreen(
                                username: usernameController.text,
                              ),
                            ),
                          );
                        }
                      },
                      child: Text(
                        getLang(context, "verify_identity"),
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}




/*import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/reset_password.dart';
import 'package:viora/screens/welcome_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final FlutterTts tts = FlutterTts();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController fatherNameController = TextEditingController();
  final TextEditingController motherNameController = TextEditingController();
  final TextEditingController birthCityController = TextEditingController();

  int tapCount = 0;
  DateTime lastTapTime = DateTime.now();
  Timer? reminderTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 300));
      _speakInstructions();
      _startReminder();
    });
  }

  @override
  void dispose() {
    reminderTimer?.cancel();
    tts.stop();
    super.dispose();
  }

  Future<void> _speakInstructions() async {
    await tts.speak(
        "You are now in the forgot password page. "
            "Fill in your username, father's name, mother's name, and city of birth. "
            "Triple tap to go back to the welcome page. "
            "Long press to return to the login page."
    );
  }

  void _startReminder() {
    reminderTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _speakInstructions();
    });
  }

  void handleTap() {
    DateTime now = DateTime.now();
    if (now.difference(lastTapTime) < const Duration(milliseconds: 350)) {
      tapCount++;
      if (tapCount == 3) {
        tapCount = 0;
        _goToWelcome();
      }
    } else {
      tapCount = 1;
    }
    lastTapTime = now;
  }

  void _goToWelcome() {
    reminderTimer?.cancel();
    tts.stop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (route) => false,
    );
  }

  void _goToLogin() {
    reminderTimer?.cancel();
    tts.stop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
    );
  }

  /// Speech for missing fields
  Future<void> _speakMissingFields(List<String> missing) async {
    if (missing.isEmpty) return;

    String fieldsText = missing.join(", ");
    await tts.speak(
        "You did not fill the following fields: $fieldsText. "
            "Please complete the missing fields to continue verification."
    );
  }

  Widget transparentTextField({
    required String label,
    required TextEditingController controller,
    bool obscure = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withOpacity(0.3),
        width: 1.5,
        ),
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        style: const TextStyle(color: Colors.black),
        validator: (value) =>
        value == null || value.isEmpty ? '${getLang(context, "please_enter")} $label' : null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black),
          border: InputBorder.none,
          hintText: '${getLang(context, "enter")} $label',
          hintStyle: const TextStyle(color: Colors.black),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: handleTap,
      onLongPress: _goToLogin,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
          backgroundColor: Colors.white,
          body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                   Text(
                    getLang(context, "forgot_password"),
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Username
                  transparentTextField(
                    label: getLang(context, "username"),
                    controller: usernameController,
                  ),
                  const SizedBox(height: 25),

                  // Father's Name
                  transparentTextField(
                    label: getLang(context, "father_name"),
                    controller: fatherNameController,
                  ),
                  const SizedBox(height: 25),

                  // Mother's Name
                  transparentTextField(
                    label: getLang(context, "mother_name"),
                    controller: motherNameController,
                  ),
                  const SizedBox(height: 25),

                  // City of Birth
                  transparentTextField(
                    label: getLang(context, "city_birth"),
                    controller: birthCityController,
                  ),
                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () async {
                        List<String> missingFields = [];

                        if (usernameController.text.isEmpty) {
                          missingFields.add(getLang(context, "username"));
                        }
                        if (fatherNameController.text.isEmpty) {
                          missingFields.add(getLang(context, "father_name"));
                        }
                        if (motherNameController.text.isEmpty) {
                          missingFields.add(getLang(context, "mother_name"));
                        }
                        if (birthCityController.text.isEmpty) {
                          missingFields.add(getLang(context, "city_birth"));
                        }

                        if (missingFields.isNotEmpty) {
                          await _speakMissingFields(missingFields);

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                "${getLang(context, "missing_fields")} ${missingFields.join(', ')}",
                              ),
                            ),
                          );
                          return;
                        }

                        // If all fields are filled
                        ScaffoldMessenger.of(context).showSnackBar(
                           SnackBar(
                            content: Text(
                             getLang(context, "answers_submitted"),
                            ),
                          ),
                        );

                        // Later you will navigate to ResetPasswordScreen
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ResetPasswordScreen(
                              username: usernameController.text,
                            ),
                          ),
                        );
                      },
                      child:  Text(
                        getLang(context, "verify_identity"),
                        style: const TextStyle(
                            fontSize: 18,
                        color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

 */


/*without sound during missing data
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/welcome_screen.dart';
import 'package:viora/widgets/custom_scaffold.dart';
import 'package:viora/theme/theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final FlutterTts tts = FlutterTts();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController fatherNameController = TextEditingController();
  final TextEditingController motherNameController = TextEditingController();
  final TextEditingController birthCityController = TextEditingController();

  int tapCount = 0;
  DateTime lastTapTime = DateTime.now();
  Timer? reminderTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 300));
      _speakInstructions();
      _startReminder();
    });
  }

  @override
  void dispose() {
    reminderTimer?.cancel();
    tts.stop();
    super.dispose();
  }

  Future<void> _speakInstructions() async {
    await tts.speak(
        "You are now in the forgot password page. "
            "Fill in your username, father's name, mother's name, and city of birth. "
            "Triple tap to go back to the welcome page. "
            "Long press to return to the login page."
    );
  }

  void _startReminder() {
    reminderTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _speakInstructions();
    });
  }

  void handleTap() {
    DateTime now = DateTime.now();
    if (now.difference(lastTapTime) < const Duration(milliseconds: 350)) {
      tapCount++;
      if (tapCount == 3) {
        tapCount = 0;
        _goToWelcome();
      }
    } else {
      tapCount = 1;
    }
    lastTapTime = now;
  }

  void _goToWelcome() {
    reminderTimer?.cancel();
    tts.stop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (route) => false,
    );
  }

  void _goToLogin() {
    reminderTimer?.cancel();
    tts.stop();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
    );
  }

  Widget transparentTextField({
    required String label,
    required TextEditingController controller,
    bool obscure = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        style: const TextStyle(color: Colors.white),
        validator: (value) =>
        value == null || value.isEmpty ? 'Please enter $label' : null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white70),
          border: InputBorder.none,
          hintText: 'Enter $label',
          hintStyle: const TextStyle(color: Colors.white54),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: handleTap,
      onLongPress: _goToLogin,
      behavior: HitTestBehavior.opaque,
      child: CustomScaffold(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  const Text(
                    "Forgot Password",
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Username
                  transparentTextField(
                    label: "Username",
                    controller: usernameController,
                  ),
                  const SizedBox(height: 25),

                  // Father's Name
                  transparentTextField(
                    label: "Father's Name",
                    controller: fatherNameController,
                  ),
                  const SizedBox(height: 25),

                  // Mother's Name
                  transparentTextField(
                    label: "Mother's Name",
                    controller: motherNameController,
                  ),
                  const SizedBox(height: 25),

                  // City of Birth
                  transparentTextField(
                    label: "City of Birth",
                    controller: birthCityController,
                  ),
                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          // later we check answers from Firebase
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                "Answers submitted. You will proceed to reset password.",
                              ),
                            ),
                          );
                        }
                      },
                      child: const Text(
                        "Verify Identity",
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}*/
