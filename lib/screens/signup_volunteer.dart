import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/homePage_screen.dart';

class SignUpVolunteer extends StatefulWidget {
  const SignUpVolunteer({super.key});

  @override
  State<SignUpVolunteer> createState() => _SignUpVolunteerState();
}

class _SignUpVolunteerState extends State<SignUpVolunteer> {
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
  bool _autoNavigated = false;

  // ✅ Backend URL
  static const String baseUrl = 'http://192.168.1.94:5000';

  @override
  void dispose() {
    nameFocus.dispose();
    usernameFocus.dispose();
    passwordFocus.dispose();
    motherFocus.dispose();
    cityFocus.dispose();
    super.dispose();
  }

  // 🔴 SIGNUP FUNCTION
  Future<void> _signupUser() async {
    if (!_formSignupKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final url = Uri.parse('$baseUrl/api/Account/signup');

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': nameController.text.trim(),
          'email': usernameController.text.trim(),
          'password': passwordController.text.trim(),
          'motherName': motherNameController.text.trim(),
          'birthCity': birthCityController.text.trim(),
          'isHelper': 1, // ✅ mark as helper
        }),
      );

      setState(() => _isLoading = false);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('accessToken', data['accessToken']);
        await prefs.setString('refreshToken', data['refreshToken']);

        // Navigate directly to HomeScreen
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
              (_) => false,
        );
      } else {
        String message = 'Signup failed';
        try {
          final data = jsonDecode(response.body);
          if (data['message'] != null) message = data['message'];
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connection error: $e')),
      );
    }
  }

  // ✅ Auto navigation if all fields are filled
  void _checkAutoNavigate() {
    if (_autoNavigated) return;

    if (nameController.text.isNotEmpty &&
        usernameController.text.isNotEmpty &&
        passwordController.text.isNotEmpty &&
        motherNameController.text.isNotEmpty &&
        birthCityController.text.isNotEmpty) {
      _autoNavigated = true;

      Future.delayed(const Duration(milliseconds: 600), _signupUser);
    }
  }

  // 🔹 Normal text field widget
  Widget normalTextField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool obscure = false,
    bool isPasswordField = false,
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
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        obscureText: isPasswordField ? _isPasswordHidden : obscure,
        style: const TextStyle(color: Colors.black),
        onTap: () => FocusScope.of(context).requestFocus(focusNode),
        onChanged: (value) => _checkAutoNavigate(),
        validator: (value) =>
        value == null || value.isEmpty
            ? '${getLang(context, "please_enter")} $label'
            : null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black),
          border: InputBorder.none,
          suffixIcon: isPasswordField
              ? IconButton(
            icon: Icon(
              _isPasswordHidden ? Icons.visibility_off : Icons.visibility,
              color: Colors.black,
            ),
            onPressed: () {
              setState(() => _isPasswordHidden = !_isPasswordHidden);
            },
          )
              : null,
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
                  getLang(context, "signup_volunteer"),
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
//without refresh token
/*
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/login_screen.dart';

class SignUpVolunteer extends StatefulWidget {
  const SignUpVolunteer({super.key});

  @override
  State<SignUpVolunteer> createState() => _SignUpVolunteerState();
}

class _SignUpVolunteerState extends State<SignUpVolunteer> {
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

  // ✅ Backend URL
  static const String baseUrl = 'http://192.168.1.94:5000';

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    motherNameController.dispose();
    birthCityController.dispose();

    nameFocus.dispose();
    usernameFocus.dispose();
    passwordFocus.dispose();
    motherFocus.dispose();
    cityFocus.dispose();

    super.dispose();
  }

  // 🔴 REGISTER VOLUNTEER
  Future<void> _registerVolunteer() async {
    if (!_formSignupKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    final url = Uri.parse('$baseUrl/api/Account/register');

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'displayName': nameController.text.trim(),
          'email': usernameController.text.trim(),
          'password': passwordController.text.trim(),
          'motherName': motherNameController.text.trim(),
          'cityOfBirth': birthCityController.text.trim(),
          'isHelper': true, // ✅ IMPORTANT
        }),
      );

      setState(() {
        _isLoading = false;
      });

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Volunteer Registered Successfully')),
        );

        _navigateToLogin();
      } else if (response.statusCode == 400) {
        String message = 'Failed to register';

        try {
          final data = jsonDecode(response.body);
          if (data['message'] != null) {
            message = data['message'];
          }
        } catch (_) {}

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${response.statusCode}')),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connection error: $e')),
      );
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          username: usernameController.text,
          password: passwordController.text,
        ),
      ),
          (_) => false,
    );
  }

  Widget normalTextField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool obscure = false,
    bool isPasswordField = false,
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
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        obscureText: isPasswordField ? _isPasswordHidden : obscure,
        style: const TextStyle(color: Colors.black),
        onChanged: (value) {},
        validator: (value) =>
        value == null || value.isEmpty
            ? '${getLang(context, "please_enter")} $label'
            : null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black),
          border: InputBorder.none,
          suffixIcon: isPasswordField
              ? IconButton(
            icon: Icon(
              _isPasswordHidden
                  ? Icons.visibility_off
                  : Icons.visibility,
              color: Colors.black,
            ),
            onPressed: () {
              setState(() {
                _isPasswordHidden = !_isPasswordHidden;
              });
            },
          )
              : null,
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
                  getLang(context, "signup_volunteer"),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 40),

                // ✅ FIXED (was wrong before)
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
                    onPressed: _isLoading ? null : _registerVolunteer,
                    child: _isLoading
                        ? const CircularProgressIndicator(
                      color: Colors.white,
                    )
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

 */

//without backend
/*import 'dart:async';
import 'package:flutter/material.dart';
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/welcome_screen.dart';

class SignUpVolunteer extends StatefulWidget {
  const SignUpVolunteer({super.key});

  @override
  State<SignUpVolunteer> createState() => _SignUpVolunteerState();
}

class _SignUpVolunteerState extends State<SignUpVolunteer> {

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

  bool _autoNavigated = false;
  bool _isPasswordHidden = true;

  @override
  void dispose() {

    nameFocus.dispose();
    usernameFocus.dispose();
    passwordFocus.dispose();
    motherFocus.dispose();
    cityFocus.dispose();

    super.dispose();
  }

  /// ✅ Auto Navigation
  void _checkAutoNavigate() {

    if (_autoNavigated) return;

    if (nameController.text.isNotEmpty &&
        usernameController.text.isNotEmpty &&
        passwordController.text.isNotEmpty &&
        motherNameController.text.isNotEmpty &&
        birthCityController.text.isNotEmpty) {

      _autoNavigated = true;

      Future.delayed(const Duration(seconds: 1), () {
        _navigateToLogin();
      });
    }
  }

  void _navigateToLogin() {

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          username: usernameController.text,
          password: passwordController.text,
        ),
      ),
          (_) => false,
    );
  }

  Widget normalTextField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool obscure = false,
    bool isPasswordField = false,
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

      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        obscureText: isPasswordField ? _isPasswordHidden : obscure,
        style: const TextStyle(color: Colors.black),

        onTap: () {
          FocusScope.of(context).requestFocus(focusNode);
        },

        onChanged: (value) {
          _checkAutoNavigate();
        },

        validator: (value) =>
        value == null || value.isEmpty
            ? '${getLang(context, "please_enter")} $label'
            : null,

        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black),
          border: InputBorder.none,

          suffixIcon: isPasswordField
              ? IconButton(
            icon: Icon(
              _isPasswordHidden
                  ? Icons.visibility_off
                  : Icons.visibility,
              color: Colors.black,
            ),
            onPressed: () {
              setState(() {
                _isPasswordHidden = !_isPasswordHidden;
              });
            },
          )
              : null,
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
                  getLang(context, "signup_volunteer"),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),

                const SizedBox(height: 40),

                normalTextField(
                  label: getLang(context, "name"),
                  controller: usernameController,
                  focusNode: usernameFocus,
                ),

                const SizedBox(height: 25),

                normalTextField(
                  label: getLang(context, "username"),
                  controller: usernameController,
                  focusNode: usernameFocus,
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

                    onPressed: () {

                      if (_formSignupKey.currentState!.validate()) {
                        _navigateToLogin();
                      }

                    },

                    child: Text(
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

 */

/*import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/welcome_screen.dart';

class SignUpVolunteer extends StatefulWidget {
  const SignUpVolunteer({super.key});

  @override
  State<SignUpVolunteer> createState() => _SignUpVolunteerState();
}

class _SignUpVolunteerState extends State<SignUpVolunteer> {

  final FlutterTts tts = FlutterTts();
  final _formSignupKey = GlobalKey<FormState>();

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController motherNameController = TextEditingController();
  final TextEditingController birthCityController = TextEditingController();

  final FocusNode usernameFocus = FocusNode();
  final FocusNode passwordFocus = FocusNode();
  final FocusNode motherFocus = FocusNode();
  final FocusNode cityFocus = FocusNode();

  late stt.SpeechToText _speech;
  bool _isListening = false;
  bool _autoNavigated = false;
  bool _isPasswordHidden = true;

  int tapCount = 0;
  DateTime lastTapTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await tts.speak(
          "Volunteer signup page. Tap a field to type or press the microphone to speak. "
              "Long press anywhere to stop recording. "
              "Triple tap to return to welcome page."
      );
    });
  }

  @override
  void dispose() {
    tts.stop();
    _speech.stop();

    usernameFocus.dispose();
    passwordFocus.dispose();
    motherFocus.dispose();
    cityFocus.dispose();

    super.dispose();
  }

  /// 🎤 Voice input
  Future<void> _listenToField(
      TextEditingController controller, String fieldName) async {

    if (_isListening) return;

    bool available = await _speech.initialize();
    if (!available) {
      await tts.speak("Speech recognition not available");
      return;
    }

    setState(() => _isListening = true);

    await tts.speak("$fieldName field. Speak now.");

    _speech.listen(
      listenMode: stt.ListenMode.dictation,
      onResult: (result) {
        setState(() {
          controller.text = result.recognizedWords;
        });

        _checkAutoNavigate();
      },
    );
  }

  /// ⛔ Stop listening
  Future<void> _stopListening() async {
    if (!_isListening) return;

    await _speech.stop();
    setState(() => _isListening = false);

    await tts.speak("Input recorded");
  }

  /// ✅ Auto Navigation
  void _checkAutoNavigate() {

    if (_autoNavigated) return;

    if (usernameController.text.isNotEmpty &&
        passwordController.text.isNotEmpty &&
        motherNameController.text.isNotEmpty &&
        birthCityController.text.isNotEmpty) {

      _autoNavigated = true;

      Future.delayed(const Duration(seconds: 1), () async {
        await tts.speak("All information received.");
        _navigateToLogin();
      });
    }
  }

  /// 👆 Triple Tap
  void handleTap() {

    DateTime now = DateTime.now();

    if (now.difference(lastTapTime) < const Duration(milliseconds: 350)) {
      tapCount++;

      if (tapCount == 3) {
        tapCount = 0;
        _navigateToWelcome();
      }

    } else {
      tapCount = 1;
    }

    lastTapTime = now;
  }

  void _navigateToWelcome() {

    tts.stop();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (_) => false,
    );
  }

  void _navigateToLogin() {

    tts.stop();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          username: usernameController.text,
          password: passwordController.text,
        ),
      ),
          (_) => false,
    );
  }

  Widget voiceTextField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool obscure = false,
    bool isPasswordField = false,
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

      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        obscureText: isPasswordField ? _isPasswordHidden : obscure,

        style: const TextStyle(color: Colors.black),

        onTap: () {
          FocusScope.of(context).requestFocus(focusNode);
        },

        onChanged: (value) {
          _checkAutoNavigate();
        },

        validator: (value) =>
        value == null || value.isEmpty
            ? '${getLang(context, "please_enter")} $label'
            : null,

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
                    _isPasswordHidden
                        ? Icons.visibility_off
                        : Icons.visibility,
                    color: Colors.black,
                  ),
                  onPressed: () {
                    setState(() {
                      _isPasswordHidden = !_isPasswordHidden;
                    });
                  },
                ),

              IconButton(
                icon: Icon(
                  _isListening
                      ? Icons.mic
                      : Icons.mic_none,
                  color: Colors.black,
                ),
                onPressed: () async {
                  await _listenToField(controller, label);
                },
              ),
            ],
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

              key: _formSignupKey,

              child: Column(
                children: [

                  Text(
                    getLang(context, "signup_volunteer"),
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 40),

                  voiceTextField(
                    label: getLang(context, "username"),
                    controller: usernameController,
                    focusNode: usernameFocus,
                  ),

                  const SizedBox(height: 25),

                  voiceTextField(
                    label: getLang(context, "password"),
                    controller: passwordController,
                    focusNode: passwordFocus,
                    obscure: true,
                    isPasswordField: true,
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
                    height: 55,

                    child: ElevatedButton(

                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),

                      onPressed: () {

                        if (_formSignupKey.currentState!.validate()) {
                          _navigateToLogin();
                        }
                      },

                      child: Text(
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
      ),
    );
  }
}
*/