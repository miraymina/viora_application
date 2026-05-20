import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/screens/Chat_Screen.dart';
import 'package:viora/screens/QandA_screen.dart';
import 'package:viora/screens/homePage_screen.dart';
import 'package:viora/screens/originalFile_screen.dart';
import 'package:viora/screens/sceneUnderstanding_screen.dart';
import 'package:viora/screens/summarizedFile_screen.dart';
import 'package:viora/screens/uploadFile_screen.dart';
import 'package:viora/screens/welcome_screen.dart';
import 'package:viora/theme/theme.dart';
import 'package:viora/components/applocal.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:viora/services/file_index_repository.dart';
import 'package:viora/services/sound_manager.dart';
import 'package:viora/services/startup_manager.dart';


void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SoundManager.instance.initialize();
    await FileIndexRepository.instance.initialize();
    await StartupManager.instance.initializeApp();
  } catch (_) {
    // Continue app launch even if indexing fails.
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<Widget> _getStartScreen() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    if (token != null && token.isNotEmpty) {
      return const HomeScreen(); // ✅ stay logged in
    } else {
      return const HomeScreen(); // ❌ not logged in
    }
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Viora App',
      theme: lightMode,
      //   initialRoute: '/',
      home: FutureBuilder<Widget>(
        future: _getStartScreen(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return snapshot.data!;
        },
      ),

      routes: {
        //  '/': (context) => const WelcomeScreen(),
        '/welcome': (context) => const WelcomeScreen(), // 👈 ADD THIS
        '/upload_file': (context) => const UploadfileScreen(),
        '/original_file': (context) => const OriginalFileScreen(),
        '/summarized_file': (context) => const SummarizedFileScreen(),
        '/qa_file': (context) => const QandAScreen(),
        '/home_page': (context) => const HomeScreen(),
        '/scene_understanding': (context) => const SceneUnderstandingScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/chat') {
          final args = settings.arguments as Map<String, dynamic>? ?? {};
          final intent = args['intent']?.toString() ?? 'open_document';
          final documentName = args['documentName']?.toString() ?? '';
          final chatId = args['chatId']?.toString();
          final authToken = args['authToken']?.toString();

          return MaterialPageRoute(
            builder: (_) => ChatScreen(
              intent: intent,
              documentName: documentName,
              chatId: chatId,
              authToken: authToken,
            ),
          );
        }
        return null;
      },

      localizationsDelegates: [
        AppLocale.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: [
        Locale("en", ""),
        Locale("ar", ""),
      ],
      localeResolutionCallback: (currentLang, supportLang){
        if (currentLang != null) {
          for (Locale locale in supportLang) {
            if (locale.languageCode == currentLang.languageCode) {
              return currentLang;
            }
          }
        }
        return supportLang.first;
      },
    );
  }
}


/*import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:viora/screens/QandA_screen.dart';
import 'package:viora/screens/login_screen.dart';
import 'package:viora/screens/originalFile_screen.dart';
import 'package:viora/screens/signup_screen.dart';
import 'package:viora/screens/summarizedFile_screen.dart';
import 'package:viora/screens/uploadFile_screen.dart';
import 'package:viora/screens/welcome_screen.dart';
import 'package:viora/theme/theme.dart';
import 'package:viora/components/applocal.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  await loadLang();
  //await Firebase.initializeApp(
  //  options: DefaultFirebaseOptions.currentPlatform,
  //);
  runApp(MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}
class _MyAppState extends State<MyApp> {

  @override
  void initState(){
    FirebaseAuth.instance
        .authStateChanges()
        .listen((User? user) {
      if (user == null) {
        print('===============User is currently signed out!');
      } else {
        print('===============User is signed in!');
      }
    });
    super.initState();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Viora App',
      theme: lightMode,
      initialRoute: '/',
      routes: {
        '/': (context) => WelcomeScreen(),
        "signup" : (context) => SignUpScreen(),
        "login" : (context) => LoginScreen(),
        '/upload_file': (context) => UploadfileScreen(),
        '/original_file': (context) => OriginalFileScreen(),
        '/summarized_file': (context) => SummarizedFileScreen(),
        '/qa_file': (context) => QandAScreen(),
      },

      localizationsDelegates: [
        AppLocale.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: [
        Locale("en", ""),
        Locale("ar", ""),
      ],
      localeResolutionCallback: (currentLang, supportLang){
        if (currentLang != null) {
          for (Locale locale in supportLang) {
            if (locale.languageCode == currentLang.languageCode) {
              return currentLang;
            }
          }
        }
        return supportLang.first;
      },
    );
  }
}
 */