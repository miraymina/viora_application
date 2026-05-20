import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:viora/services/account_service.dart';

import 'package:viora/services/page_sound_controller.dart';
import 'package:viora/services/sound_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => AppSound.homeAmbient;

  final FlutterTts tts = FlutterTts();
  final AccountService accountService = AccountService();

  @override
  void initState() {
    super.initState();

    tts.setLanguage("en-US");
    tts.setSpeechRate(0.45);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await speak("You are now at the home page screen");
      await speak("Touch an icon to hear its name. Double tap to open it.");
    });
  }

  Future<void> speak(String text) async {
    await tts.stop();
    await tts.speak(text);
  }

  // Widget accessibleButton({
  //   required String imagePath,
  //   required String label,
  //   VoidCallback? onNavigate,
  // }) {
  //   return Column(
  //     mainAxisSize: MainAxisSize.min,
  //     children: [
  //
  //       // ✅ FIX: InkWell gives proper touch detection
  //       Material(
  //         color: Colors.transparent,
  //         child: InkWell(
  //           onTap: () {
  //             speak(label); // touch → speak
  //           },
  //           onDoubleTap: () {
  //             speak("Opening $label");
  //             if (onNavigate != null) onNavigate();
  //           },
  //           borderRadius: BorderRadius.circular(12),
  //
  //           child: Padding(
  //             padding: const EdgeInsets.all(12), // 🔥 increases touch area
  //             child: Semantics(
  //               label: label,
  //               hint: "Touch to hear name, double tap to open",
  //               button: true,
  //               child: Image.asset(
  //                 imagePath,
  //                 width: 70,
  //                 height: 70,
  //               ),
  //             ),
  //           ),
  //         ),
  //       ),
  //
  //       const SizedBox(height: 8),
  //
  //       Text(label),
  //     ],
  //   );
  // }
  Widget accessibleButton({
    required String imagePath,
    required String label,
    VoidCallback? onNavigate,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [

        // 🔊 ONLY ICON IS INTERACTIVE
        GestureDetector(
          onTap: () {
            playInteraction(AppSound.transition);
            speak(label); // touch icon → speak only
          },
          onDoubleTap: () {
            playInteraction(AppSound.transition);
            speak("Opening $label");
            if (onNavigate != null) onNavigate();
          },
          child: Semantics(
            label: label,
            hint: "Touch to hear name, double tap to open",
            button: true,
            child: Image.asset(
              imagePath,
              width: 70,
              height: 70,
            ),
          ),
        ),

        const SizedBox(height: 8),

        // 📌 Label is NOT clickable anymore
        Text(label),
      ],
    );
  }

  Future<void> logoutUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString("refreshToken");

      if (refreshToken != null && refreshToken.isNotEmpty) {
        await accountService.logout(refreshToken);
      }

      await prefs.clear();

      if (!mounted) return;

      Navigator.pushReplacementNamed(context, '/welcome');
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (!mounted) return;

      Navigator.pushReplacementNamed(context, '/welcome');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [

            // 🔥 LOGIN-STYLE TITLE (NO APPBAR)
            Text(
              "Home Page",
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                accessibleButton(
                  imagePath: "assets/images/File.jpg",
                  label: "File",
                  onNavigate: () =>
                      Navigator.pushNamed(context, '/upload_file'),
                ),
                accessibleButton(
                  imagePath: "assets/images/Summary.jpeg",
                  label: "Summary",
                  onNavigate: () =>
                      Navigator.pushNamed(context, '/upload_file'),
                ),
              ],
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                accessibleButton(
                  imagePath: "assets/images/Q&A.jpg",
                  label: "Q and A",
                  onNavigate: () =>
                      Navigator.pushNamed(context, '/upload_file'),
                ),
                accessibleButton(
                  imagePath: "assets/images/camera.jpeg",
                  label: "Scene Understanding",
                  onNavigate: () =>
                      Navigator.pushNamed(context, '/scene_understanding'),
                ),
              ],
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                accessibleButton(
                  imagePath: "assets/images/Focus.jpg",
                  label: "Focus",
                  onNavigate: () {},
                ),

                accessibleButton(
                  imagePath: "assets/images/logout.png",
                  label: "Log out",
                  onNavigate: logoutUser,
                ),
              ],
            ),
            if (kDebugMode)
              ElevatedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/objectbox_debug'),
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('ObjectBox Debug'),
              ),
          ],
        ),
      ),
    );
  }
}

// import 'package:flutter/material.dart';
// import 'package:flutter_tts/flutter_tts.dart';
// import 'package:shared_preferences/shared_preferences.dart';
//
// import'package:viora/services/account_service.dart';
//
// class HomeScreen extends StatefulWidget {
//   const HomeScreen({super.key});
//
//   @override
//   State<HomeScreen> createState() => _HomeScreenState();
// }
//
// class _HomeScreenState extends State<HomeScreen> {
//   final FlutterTts tts = FlutterTts();
//   final AccountService accountService = AccountService();
//
//   @override
//   void initState() {
//     super.initState();
//     tts.setLanguage("en-US");
//     tts.setSpeechRate(0.45);
//   }
//
//   Future<void> speak(String text) async {
//     await tts.stop();
//     await tts.speak(text);
//   }
//
//   Widget accessibleButton({
//     required String imagePath,
//     required String label,
//     VoidCallback? onTap,
//   }) {
//     return Semantics(
//       label: label,
//       hint: "Double tap to open $label",
//       button: true,
//       child: Focus(
//         onFocusChange: (hasFocus) {
//           if (hasFocus) speak(label);
//         },
//         child: InkWell(
//           onTap: () {
//             speak(label);
//             if (onTap != null) onTap();
//           },
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Image.asset(imagePath, width: 70, height: 70),
//               const SizedBox(height: 8),
//               Text(label),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   // =========================
//   // ✅ FULL FIXED LOGOUT (WORKING)
//   // =========================
//   Future<void> logoutUser() async {
//     try {
//       final prefs = await SharedPreferences.getInstance();
//       final refreshToken = prefs.getString("refreshToken");
//
//       print("REFRESH TOKEN = $refreshToken");
//
//       if (refreshToken != null && refreshToken.isNotEmpty) {
//         await accountService.logout(refreshToken);
//       }
//
//       await prefs.clear();
//
//       if (!mounted) return;
//
//       Navigator.pushReplacementNamed(context, '/welcome');
//     } catch (e) {
//       print("❌ LOGOUT ERROR: $e");
//
//       final prefs = await SharedPreferences.getInstance();
//       await prefs.clear();
//
//       if (!mounted) return;
//
//       Navigator.pushReplacementNamed(context, '/welcome');
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.white,
//       appBar: AppBar(
//         title: const Text("Home Page"),
//         centerTitle: true,
//       ),
//       body: Padding(
//         padding: const EdgeInsets.all(24),
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           children: [
//
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceAround,
//               children: [
//                 accessibleButton(
//                   imagePath: "assets/images/File.jpg",
//                   label: "File",
//                   onTap: () => Navigator.pushNamed(context, '/upload_file'),
//                 ),
//                 accessibleButton(
//                   imagePath: "assets/images/Summary.jpg",
//                   label: "Summary",
//                   onTap: () => Navigator.pushNamed(context, '/upload_file'),
//                 ),
//               ],
//             ),
//
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceAround,
//               children: [
//
//                 accessibleButton(
//                   imagePath: "assets/images/Q&A.jpg",
//                   label: "Q and A",
//                   onTap: () => Navigator.pushNamed(context, '/upload_file'),
//                 ),
//                 accessibleButton(
//                   imagePath: "assets/images/camera.jpeg",
//                   label: "Scene Understanding",
//                   onTap: () => Navigator.pushNamed(context, '/scene_understanding'),
//                 ),
//               ],
//             ),
//
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceAround,
//               children: [
//                 accessibleButton(
//                   imagePath: "assets/images/Focus.jpg",
//                   label: "Focus",
//                   onTap: () {},
//                 ),
//
//                 // 🔥 ONLY LOGOUT BUTTON
//                 accessibleButton(
//                   imagePath: "assets/images/Logout.jpg",
//                   label: "Log out",
//                   onTap: logoutUser,
//                 ),
//               ],
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

//wihout logout refresh token apis
// import 'package:flutter/material.dart';
// import 'package:flutter_tts/flutter_tts.dart';
//
// class HomeScreen extends StatefulWidget {
//   const HomeScreen({super.key});
//
//   @override
//   State<HomeScreen> createState() => _HomeScreenState();
// }
//
// class _HomeScreenState extends State<HomeScreen> {
//   final FlutterTts tts = FlutterTts();
//
//   @override
//   void initState() {
//     super.initState();
//     tts.setLanguage("en-US");
//     tts.setSpeechRate(0.45);
//   }
//
//   Future<void> speak(String text) async {
//     await tts.stop();
//     await tts.speak(text);
//   }
//
//   /// ✅ Fixed accessible button
//   Widget accessibleButton({
//     required String imagePath,
//     required String label,
//     VoidCallback? onTap,
//   }) {
//     return Semantics(
//       label: label,
//       hint: "Double tap to open $label",
//       button: true,
//       child: Focus(
//         onFocusChange: (hasFocus) {
//           if (hasFocus) {
//             speak(label); // 🔊 speak on focus (TalkBack)
//           }
//         },
//         child: InkWell(
//           onTap: () {
//             speak(label); // 🔊 speak on tap
//             if (onTap != null) {
//               onTap();
//             }
//           },
//           borderRadius: BorderRadius.circular(12),
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Image.asset(
//                 imagePath,
//                 width: 70,
//                 height: 70,
//               ),
//               const SizedBox(height: 8),
//               Text(
//                 label,
//                 style: const TextStyle(
//                   fontSize: 16,
//                   color: Colors.black,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.white,
//       appBar: AppBar(
//         title: const Text(
//           "Home Page",
//           style: TextStyle(color: Colors.black),
//         ),
//         centerTitle: true,
//         backgroundColor: Colors.white,
//         elevation: 0,
//       ),
//       body: Padding(
//         padding: const EdgeInsets.all(24),
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           children: [
//             /// Row 1
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceAround,
//               children: [
//                 accessibleButton(
//                   imagePath: "assets/images/File.jpg",
//                   label: "File",
//                   onTap: () {
//                     Navigator.pushNamed(context, '/upload_file');
//                   },
//                 ),
//                 accessibleButton(
//                   imagePath: "assets/images/Summary.jpg",
//                   label: "Summary",
//                   onTap: () {
//                     Navigator.pushNamed(context, '/upload_file');
//                   },
//                 ),
//               ],
//             ),
//
//             /// Row 2
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceAround,
//               children: [
//                 accessibleButton(
//                   imagePath: "assets/images/ask.png",
//                   label: "Ask Teacher",
//                   onTap: () {},
//                 ),
//                 accessibleButton(
//                   imagePath: "assets/images/Q&A.jpg",
//                   label: "Q and A",
//                   onTap: () {
//                     Navigator.pushNamed(context, '/upload_file');
//                   },
//                 ),
//               ],
//             ),
//
//             /// Row 3 (Focus + Logout)
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceAround,
//               children: [
//                 accessibleButton(
//                   imagePath: "assets/images/Focus.jpg",
//                   label: "Focus",
//                   onTap: () {},
//                 ),
//                 accessibleButton(
//                   imagePath: "assets/images/Logout.jpg",
//                   label: "Log out",
//                   onTap: () {
//                     Navigator.pushReplacementNamed(context, '/welcome');
//                   },
//                 ),
//               ],
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }



//without logout
/*import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:viora/components/applocal.dart';

import 'package:viora/services/page_sound_controller.dart';
import 'package:viora/services/sound_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => AppSound.homeAmbient;

  final FlutterTts tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    tts.setLanguage("en-US");
    tts.setSpeechRate(0.45);

    // Announce home page when entering
    WidgetsBinding.instance.addPostFrameCallback((_) {
      speak("You are now at the home page");
    });
  }

  // Speak the provided text
  void speak(String text) async {
    await tts.stop(); // stop previous speech if any
    await tts.speak(text);
  }

  // Accessible button widget
  Widget accessibleButton({
    required String imagePath,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      label: "$label button",
      hint: "Double tap to activate",
      button: true,
      child: GestureDetector(
        onTapDown: (_) {
          // Speak button name when touched
          speak(label);
        },
        onTap: onTap, // Navigate on tap
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              imagePath,
              width: 70,
              height: 70,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 70, bottom: 30),
              child: Text(
                getLang(context, "home_page"),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  /// Row 1
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      accessibleButton(
                        imagePath: "assets/images/File.jpg",
                        label: getLang(context, "file"),
                        onTap: () {
                          Navigator.pushNamed(context, '/upload_file');
                        },
                      ),
                      accessibleButton(
                        imagePath: "assets/images/Summary.jpg",
                        label: getLang(context, "summary"),
                        onTap: () {
                          Navigator.pushNamed(context, '/upload_file');
                        },
                      ),
                    ],
                  ),

                  /// Row 2
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      accessibleButton(
                        imagePath: "assets/images/ask.png",
                        label: getLang(context, "ask_teacher"),
                        onTap: () {
                          Navigator.pushNamed(context, '/ask_teacher');
                        },
                      ),
                      accessibleButton(
                        imagePath: "assets/images/Q&A.jpg",
                        label: getLang(context, "q&a"),
                        onTap: () {
                          Navigator.pushNamed(context, '/upload_file');
                        },
                      ),
                    ],
                  ),

                  /// Focus Button
                  accessibleButton(
                    imagePath: "assets/images/Focus.jpg",
                    label: getLang(context, "focus"),
                    onTap: () {
                      Navigator.pushNamed(context, '/focus');
                    },
                  ),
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

/*import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:viora/components/applocal.dart';

import 'package:viora/services/page_sound_controller.dart';
import 'package:viora/services/sound_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => AppSound.homeAmbient;

  final FlutterTts tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    tts.setLanguage("en-US");
    tts.setSpeechRate(0.45);
  }

  // Speak the provided text
  void speak(String text) async {
    await tts.stop(); // stop previous speech if any
    await tts.speak(text);
  }

  // Accessible button widget
  Widget accessibleButton({
    required String imagePath,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      label: "$label button",
      hint: "Double tap to activate",
      button: true,
      child: GestureDetector(
        onTapDown: (_) {
          // Speak button name when touched
          speak(label);
        },
        onTap: onTap, // Navigate on tap
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              imagePath,
              width: 70,
              height: 70,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 70, bottom: 30),
              child: Text(
                "Home Page",
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  /// Row 1
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      accessibleButton(
                        imagePath: "assets/images/File.jpg",
                        label: "File",
                        onTap: () {
                          Navigator.pushNamed(context, '/upload_file');
                        },
                      ),
                      accessibleButton(
                        imagePath: "assets/images/Summary.jpg",
                        label: "Summary",
                        onTap: () {
                          Navigator.pushNamed(context, '/upload_file'); // Same as File
                        },
                      ),
                    ],
                  ),

                  /// Row 2
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      accessibleButton(
                        imagePath: "assets/images/ask.png",
                        label: "Ask Teacher",
                        onTap: () {
                          Navigator.pushNamed(context, '/ask_teacher');
                        },
                      ),
                      accessibleButton(
                        imagePath: "assets/images/Q&A.jpg",
                        label: "Q and A",
                        onTap: () {
                          Navigator.pushNamed(context, '/upload_file'); // Same as File
                        },
                      ),
                    ],
                  ),

                  /// Focus Button
                  accessibleButton(
                    imagePath: "assets/images/Focus.jpg",
                    label: "Focus",
                    onTap: () {
                      Navigator.pushNamed(context, '/focus');
                    },
                  ),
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



/*import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:viora/components/applocal.dart';

import 'package:viora/services/page_sound_controller.dart';
import 'package:viora/services/sound_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with PageSoundController {
  @override
  AppSound? get ambientSound => AppSound.homeAmbient;

  final FlutterTts tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    tts.setLanguage("en-US");
    tts.setSpeechRate(0.45);
  }

  void speak(String text) async {
    await tts.stop();
    await tts.speak("You are now at the home page");
  }

  Widget accessibleButton({
    required String imagePath,
    required String label,
    VoidCallback? onTap,
  }) {
    return Semantics(
      label: "$label button",
      hint: "Double tap to activate",
      button: true,
      child: GestureDetector(
        onTapDown: (_) => speak("$label button"),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              imagePath,
              width: 70,
              height: 70,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top:70, bottom: 30),
              child: Text(
                "Home Page",
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
            Expanded(child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [

            /// Row 1
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                accessibleButton(
                  imagePath: "assets/images/File.jpg",
                  label: "File",
                  onTap: () {
                    Navigator.pushNamed(context, '/upload_file');
                  },
                ),
                accessibleButton(
                  imagePath: "assets/images/Summary.jpg",
                  label: "Summary",
                  onTap: () {
                    Navigator.pushNamed(context, '/upload_file');
                  },
                ),
              ],
            ),

            /// Row 2
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                accessibleButton(
                  imagePath: "assets/images/ask.png",
                  label: "Ask Teacher",
                  onTap: null, // button only for now
                ),
                accessibleButton(
                  imagePath: "assets/images/Q&A.jpg",
                  label: "Q and A",
                  onTap: () {
                    Navigator.pushNamed(context, '/upload_file');
                  },
                ),
              ],
            ),

            /// Focus Button
            accessibleButton(
              imagePath: "assets/images/Focus.jpg",
              label: "Focus",
              onTap: null, // button only
            ),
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

