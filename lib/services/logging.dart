import 'package:flutter/foundation.dart';

class AppLogger {
  static void log(String tag, String message) {
    debugPrint('[$tag] $message');
  }

  static void error(String tag, String message, {Object? error, StackTrace? stackTrace}) {
    debugPrint('[$tag] ERROR: $message');
    if (error != null) {
      debugPrint('[$tag] ERROR: $error');
    }
    if (stackTrace != null) {
      debugPrint('[$tag] STACK: $stackTrace');
    }
  }
}

