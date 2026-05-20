import 'package:flutter/foundation.dart';

class LogConfig {
  static bool enableObjectBoxLogs = kDebugMode;
  static bool enableVerboseLogs = kDebugMode;
  static bool enableQueryLogs = kDebugMode;
  static bool enableSyncLogs = kDebugMode;
  static bool enableWatcherLogs = kDebugMode;
  static bool enablePerformanceLogs = kDebugMode;

  static const int snapshotIntervalSeconds = 60;
}
