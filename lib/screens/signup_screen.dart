import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/homePage_screen.dart';
import 'package:viora/services/character_speech_helper.dart';
import 'package:viora/services/text_processing.dart';
import 'package:viora/services/voice_service.dart';

class SignUpUser extends StatefulWidget {
  const SignUpUser({super.key});

  @override
  State<SignUpUser> createState() => _SignUpUserState();
}

class _SignUpUserState extends State<SignUpUser> {
  final _formSignupKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController motherNameController = TextEditingController();
  final TextEditingController birthCityController = TextEditingController();

  final FocusNode nameFocus = FocusNode();
  final FocusNode usernameFocus = FocusNode();
  final FocusNode passwordFocus = FocusNode();
  final FocusNode motherFocus = FocusNode();
  final FocusNode cityFocus = FocusNode();

  bool _isPasswordHidden = true;
  bool _isLoading = false;

  final VoiceService _voiceService = VoiceService();
  final CharacterSpeechHelper _characterSpeechHelper = CharacterSpeechHelper();
  final Map<TextEditingController, String> _lastValidationMessage = {};
  bool _longPressActive = false;

  static const String baseUrl = 'http://192.168.1.94:5000';

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _attachFocusHint(nameFocus, getLang(context, "name"));
      _attachFocusHint(usernameFocus, getLang(context, "username"));
      _attachFocusHint(passwordFocus, getLang(context, "password"));
      _attachFocusHint(motherFocus, getLang(context, "mother_name"));
      _attachFocusHint(cityFocus, getLang(context, "city_birth"));
    });
  }

  void _attachFocusHint(FocusNode focusNode, String label) {
    focusNode.addListener(() {
      if (focusNode.hasFocus) {
        final hint = '${getLang(context, "enter")} $label';
        _voiceService.speak(hint);
      }
    });
  }

  void _speakValidationError(TextEditingController controller, String message) {
    if (_lastValidationMessage[controller] == message) return;
    _lastValidationMessage[controller] = message;
    _voiceService.speak(message);
  }

  Future<void> _signupUser() async {
    if (!_formSignupKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final url = Uri.parse('$baseUrl/api/Account/register');

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "displayName": nameController.text.trim(),
          "email": usernameController.text.trim(),
          "password": passwordController.text.trim(),
          "motherName": motherNameController.text.trim(),
          "cityOfBirth": birthCityController.text.trim(),
          "isHelper": true, // Regular user
        }),
      );

      setState(() => _isLoading = false);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('accessToken', data['accessToken']);
        await prefs.setString('refreshToken', data['refreshToken']);

        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
              (_) => false,
        );
      } else {
        debugPrint('SIGNUP FAILED -> status: ${response.statusCode}');
        debugPrint('SIGNUP FAILED -> body: ${response.body}');
        String message = 'Signup failed';
        try {
          final data = jsonDecode(response.body);
          if (data['message'] != null) message = data['message'];
        } catch (e) {
          debugPrint('SIGNUP FAILED -> response parse error: $e');
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('SIGNUP FAILED -> request error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connection error: $e')),
      );
    }
  }

  Future<void> _startVoiceInput({
    required TextEditingController controller,
    required String fieldName,
    required bool isPasswordField,
    required bool isEmailField,
  }) async {
    await _voiceService.listenToField(
      context: context,
      controller: controller,
      fieldName: fieldName,
      isPassword: isPasswordField,
      isEmailField: isEmailField,
      processText: ({
        required String rawText,
        required bool isPassword,
        required bool isEmailField,
      }) {
        return TextProcessing.processWithSteps(
          rawText: rawText,
          isPassword: isPassword,
          isEmailField: isEmailField,
        );
      },
      onFinal: () {
        _formSignupKey.currentState?.validate();
      },
    );
  }

  void _handleLongPress(TextEditingController controller) {
    print("LONG PRESS DETECTED");
    _longPressActive = true;
    final character = _characterSpeechHelper.characterForLongPress(controller);
    if (character == null) return;
    final spoken = _characterSpeechHelper.describeCharacter(character);
    print("CHAR SPOKEN -> $spoken");
    _voiceService.speak(spoken);
  }

  void _handleLongPressEnd() {
    _longPressActive = false;
  }

  @override
  void dispose() {
    _voiceService.dispose();
    nameFocus.dispose();
    usernameFocus.dispose();
    passwordFocus.dispose();
    motherFocus.dispose();
    cityFocus.dispose();
    super.dispose();
  }

  Widget normalTextField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool obscure = false,
    bool isPasswordField = false,
    bool isEmailField = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.black.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: GestureDetector(
        onLongPressStart: (_) => _handleLongPress(controller),
        onLongPressEnd: (_) => _handleLongPressEnd(),
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          obscureText: isPasswordField ? _isPasswordHidden : obscure,
          style: const TextStyle(color: Colors.black),
          onTap: () => FocusScope.of(context).requestFocus(focusNode),
          onChanged: (value) {
            if (_longPressActive) {
              _handleLongPress(controller);
            }
          },
          validator: (value) {
            if (value == null || value.isEmpty) {
              final message = '${getLang(context, "please_enter")} $label';
              _speakValidationError(controller, message);
              return message;
            }
            return null;
          },
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: Colors.black),
            border: InputBorder.none,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isPasswordField)
                  IconButton(
                    icon: Icon(
                      _isPasswordHidden ? Icons.visibility_off : Icons.visibility,
                      color: Colors.black,
                    ),
                    onPressed: () {
                      setState(() => _isPasswordHidden = !_isPasswordHidden);
                    },
                  ),
                IconButton(
                  icon: Icon(
                    _voiceService.isListening ? Icons.mic : Icons.mic_none,
                    color: Colors.black,
                  ),
                  onPressed: () => _startVoiceInput(
                    controller: controller,
                    fieldName: label,
                    isPasswordField: isPasswordField,
                    isEmailField: isEmailField,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 60),
        child: SingleChildScrollView(
          child: Form(
            key: _formSignupKey,
            child: Column(
              children: [
                Text(
                  getLang(context, "signup_user"),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 40),

                normalTextField(
                  label: getLang(context, "name"),
                  controller: nameController,
                  focusNode: nameFocus,
                ),
                const SizedBox(height: 25),

                normalTextField(
                  label: getLang(context, "username"),
                  controller: usernameController,
                  focusNode: usernameFocus,
                  isEmailField: true,
                ),
                const SizedBox(height: 25),

                normalTextField(
                  label: getLang(context, "password"),
                  controller: passwordController,
                  focusNode: passwordFocus,
                  obscure: true,
                  isPasswordField: true,
                ),
                const SizedBox(height: 25),

                normalTextField(
                  label: getLang(context, "mother_name"),
                  controller: motherNameController,
                  focusNode: motherFocus,
                ),
                const SizedBox(height: 25),

                normalTextField(
                  label: getLang(context, "city_birth"),
                  controller: birthCityController,
                  focusNode: cityFocus,
                ),
                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isLoading ? null : _signupUser,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                      getLang(context, "signup"),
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
    );
  }
}

