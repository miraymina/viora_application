import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:viora/services/debug/log_config.dart';
import 'package:viora/services/debug/log_formatter.dart';

class QueryWatcherManager {
  static Future<T> trackQuery<T>(String name, Future<T> Function() query) async {
    if (!LogConfig.enableQueryLogs) return query();

    final stopwatch = Stopwatch()..start();
    try {
      final result = await query();
      stopwatch.stop();
      _logQuery(name, stopwatch.elapsedMilliseconds, result);
      return result;
    } catch (e) {
      stopwatch.stop();
      _logQuery(name, stopwatch.elapsedMilliseconds, null, error: e);
      rethrow;
    }
  }

  static T trackQuerySync<T>(String name, T Function() query) {
    if (!LogConfig.enableQueryLogs) return query();

    final stopwatch = Stopwatch()..start();
    try {
      final result = query();
      stopwatch.stop();
      _logQuery(name, stopwatch.elapsedMilliseconds, result);
      return result;
    } catch (e) {
      stopwatch.stop();
      _logQuery(name, stopwatch.elapsedMilliseconds, null, error: e);
      rethrow;
    }
  }

  static void _logQuery(String name, int durationMs, dynamic result, {Object? error}) {
    final tag = 'OBJECTBOX_QUERY';
    final buffer = StringBuffer();
    buffer.writeln(LogFormatter.formatHeader(tag, 'QUERY EXECUTED', color: LogFormatter.cyan));
    buffer.writeln(LogFormatter.formatLine(tag, 'Method', name, color: LogFormatter.cyan));
    buffer.writeln(LogFormatter.formatLine(tag, 'Duration', '${durationMs}ms', color: LogFormatter.cyan));
    
    if (error != null) {
      buffer.writeln(LogFormatter.formatLine(tag, 'Error', error, color: LogFormatter.red));
    } else if (result is List) {
      buffer.writeln(LogFormatter.formatLine(tag, 'Results', result.length, color: LogFormatter.cyan));
    } else if (result != null) {
      buffer.writeln(LogFormatter.formatLine(tag, 'Result', '1 object', color: LogFormatter.cyan));
    } else {
      buffer.writeln(LogFormatter.formatLine(tag, 'Results', '0', color: LogFormatter.cyan));
    }

    buffer.write(LogFormatter.formatFooter(tag, color: LogFormatter.cyan));
    debugPrint(buffer.toString());
  }
}
