import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';
import 'package:viora/components/applocal.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/signup_screen.dart';
import 'package:viora/widgets/custom_scaffold.dart';

import '../services/page_sound_controller.dart';
import '../services/sound_manager.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => null; // We'll manage sounds manually to ensure one-time play and specific timing
  @override
  bool get playAmbientOnInit => false;

  final FlutterTts flutterTts = FlutterTts();
  int tapCount = 0;

  Timer? reminderTimer;
  bool hasSpokenWelcome = false;
  bool _reminderEnabled = true;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.65);
    await flutterTts.setPitch(0.75);
    await flutterTts.awaitSpeakCompletion(true);

    _speakWelcome();
  }

  // First welcome voice
  Future<void> _speakWelcome() async {
    if (hasSpokenWelcome) return;

    hasSpokenWelcome = true;

    // Use SoundManager instead of flutterTts
    await SoundManager.instance.play(AppSound.welcome);

    if (!_reminderEnabled) return;

    // Start reminder AFTER welcome finishes
    _startReminder();
  }

  // Reminder every 15 seconds
  void _startReminder() {
    if (!_reminderEnabled) return;
    reminderTimer = Timer.periodic(
      const Duration(seconds: 15),
          (timer) async {
        if (!mounted || !_reminderEnabled) return;
        await SoundManager.instance.play(AppSound.reminder);
      },
    );
  }

  void _stopReminder() {
    _reminderEnabled = false;
    reminderTimer?.cancel();
    reminderTimer = null;
  }

  // Gestures for blind users
  void _handleTap() async {
    tapCount++;

    // Small vibration feedback
    if (await Vibration.hasVibrator() == true) {
      Vibration.vibrate(duration: 60);
    }

    Future.delayed(const Duration(milliseconds: 280), () async {
      if (!mounted) return;

      if (tapCount == 1) {
        // await flutterTts.stop(); // No longer needed for Welcome sound
        _stopReminder();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SignUpUser()),
        );
      } else if (tapCount == 2) {
        // await flutterTts.stop();
        _stopReminder();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen(username: '', password: '')),
        );
      }

      tapCount = 0;
    });
  }

  @override
  void dispose() {
    flutterTts.stop();
    _stopReminder();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            Flexible(
              flex: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Center(
                  child: RichText(
                    textAlign: TextAlign.center,
                    text:  TextSpan(
                      children: [
                        TextSpan(
                          text: getLang(context, "welcome") + '\n',
                          style: TextStyle(
                            fontSize: 45,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                        TextSpan(
                          text:
                          '\n${getLang(context, "tap_signup")}\n${getLang(context, "tap_login")}',
                          style: TextStyle(fontSize: 20,color: Colors.black),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Buttons
            Flexible(
              flex: 3,
              child: Column(
                children: [
                  const SizedBox(height: 10),

                  // SIGN UP BUTTON
                  SizedBox(
                    width: 230,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        flutterTts.stop();
                        _stopReminder();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SignUpUser()),
                        );
                      },
                      child:  Text(
                        getLang(context, "signup"),
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // LOGIN BUTTON
                  SizedBox(
                    width: 230,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        flutterTts.stop();
                        _stopReminder();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const LoginScreen(username: '', password: '')),
                        );
                      },
                      child: Text(
                        getLang(context, "login"),
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}




//Without ar-en version
/*import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';

import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/signup_screen.dart';
import 'package:viora/widgets/custom_scaffold.dart';

import '../services/page_sound_controller.dart';
import '../services/sound_manager.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => null; // We'll manage sounds manually to ensure one-time play and specific timing
  @override
  bool get playAmbientOnInit => false;

  final FlutterTts flutterTts = FlutterTts();
  int tapCount = 0;

  Timer? reminderTimer;
  bool hasSpokenWelcome = false;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.65);
    await flutterTts.setPitch(0.75);
    await flutterTts.awaitSpeakCompletion(true);

    _speakWelcome();
  }

  // First welcome voice
  Future<void> _speakWelcome() async {
    if (hasSpokenWelcome) return;

    hasSpokenWelcome = true;

    await flutterTts.speak(
      "Welcome to Viora!. Tap once to sign up. Double tap to log in.",
    );

    // Start reminder AFTER welcome finishes
    _startReminder();
  }

  // Reminder every 15 seconds
  void _startReminder() {
    reminderTimer = Timer.periodic(
      const Duration(seconds: 15),
          (timer) async {
        if (!mounted) return;
        await flutterTts.speak(
          "Reminder. Tap once to sign up. Double tap to log in.",
        );
      },
    );
  }

  void _stopReminder() {
    reminderTimer?.cancel();
    reminderTimer = null;
  }

  // Gestures for blind users
  void _handleTap() async {
    tapCount++;

    // Small vibration feedback
    if (await Vibration.hasVibrator() == true) {
      Vibration.vibrate(duration: 60);
    }

    Future.delayed(const Duration(milliseconds: 280), () async {
      if (!mounted) return;

      if (tapCount == 1) {
        await flutterTts.stop();
        _stopReminder();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SignUpScreen()),
        );
      } else if (tapCount == 2) {
        await flutterTts.stop();
        _stopReminder();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen(username: '', password: '')),
        );
      }

      tapCount = 0;
    });
  }

  @override
  void dispose() {
    flutterTts.stop();
    _stopReminder();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: CustomScaffold(
        child: Column(
          children: [
            Flexible(
              flex: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Center(
                  child: RichText(
                    textAlign: TextAlign.center,
                    text: const TextSpan(
                      children: [
                        TextSpan(
                          text: 'Welcome to Viora!\n',
                          style: TextStyle(
                            fontSize: 45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text:
                          '\nTap once to Sign up\nTap twice to Log in',
                          style: TextStyle(fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Buttons
            Flexible(
              flex: 3,
              child: Column(
                children: [
                  const SizedBox(height: 10),

                  // SIGN UP BUTTON
                  SizedBox(
                    width: 230,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        flutterTts.stop();
                        _stopReminder();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SignUpScreen()),
                        );
                      },
                      child: const Text(
                        "Sign Up",
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // LOGIN BUTTON
                  SizedBox(
                    width: 230,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade800,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        flutterTts.stop();
                        _stopReminder();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const LoginScreen(username: '', password: '')),
                        );
                      },
                      child: const Text(
                        "Log In",
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
*/



//Without ar-en version
/*import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';

import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/signup_screen.dart';
import 'package:viora/widgets/custom_scaffold.dart';

import '../services/page_sound_controller.dart';
import '../services/sound_manager.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => null; // We'll manage sounds manually to ensure one-time play and specific timing
  @override
  bool get playAmbientOnInit => false;

  final FlutterTts flutterTts = FlutterTts();
  int tapCount = 0;

  Timer? reminderTimer;
  bool hasSpokenWelcome = false;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.65);
    await flutterTts.setPitch(0.75);
    await flutterTts.awaitSpeakCompletion(true);

    _speakWelcome();
  }

  // First welcome voice
  Future<void> _speakWelcome() async {
    if (hasSpokenWelcome) return;

    hasSpokenWelcome = true;

    await flutterTts.speak(
      "Welcome to Viora!. Tap once to sign up. Double tap to log in.",
    );

    // Start reminder AFTER welcome finishes
    _startReminder();
  }

  // Reminder every 15 seconds
  void _startReminder() {
    reminderTimer = Timer.periodic(
      const Duration(seconds: 15),
          (timer) async {
        if (!mounted) return;
        await flutterTts.speak(
          "Reminder. Tap once to sign up. Double tap to log in.",
        );
      },
    );
  }

  void _stopReminder() {
    reminderTimer?.cancel();
    reminderTimer = null;
  }

  // Gestures for blind users
  void _handleTap() async {
    tapCount++;

    // Small vibration feedback
    if (await Vibration.hasVibrator() == true) {
      Vibration.vibrate(duration: 60);
    }

    Future.delayed(const Duration(milliseconds: 280), () async {
      if (!mounted) return;

      if (tapCount == 1) {
        await flutterTts.stop();
        _stopReminder();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SignUpScreen()),
        );
      } else if (tapCount == 2) {
        await flutterTts.stop();
        _stopReminder();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen(username: '', password: '')),
        );
      }

      tapCount = 0;
    });
  }

  @override
  void dispose() {
    flutterTts.stop();
    _stopReminder();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: CustomScaffold(
        child: Column(
          children: [
            Flexible(
              flex: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Center(
                  child: RichText(
                    textAlign: TextAlign.center,
                    text: const TextSpan(
                      children: [
                        TextSpan(
                          text: 'Welcome to Viora!\n',
                          style: TextStyle(
                            fontSize: 45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text:
                          '\nTap once to Sign up\nTap twice to Log in',
                          style: TextStyle(fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Buttons
            Flexible(
              flex: 3,
              child: Column(
                children: [
                  const SizedBox(height: 10),

                  // SIGN UP BUTTON
                  SizedBox(
                    width: 230,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        flutterTts.stop();
                        _stopReminder();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SignUpScreen()),
                        );
                      },
                      child: const Text(
                        "Sign Up",
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // LOGIN BUTTON
                  SizedBox(
                    width: 230,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade800,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        flutterTts.stop();
                        _stopReminder();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const LoginScreen(username: '', password: '')),
                        );
                      },
                      child: const Text(
                        "Log In",
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
*/

