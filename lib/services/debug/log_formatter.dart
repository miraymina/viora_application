import 'dart:convert';
import 'package:intl/intl.dart';

class LogFormatter {
  static final _dateFormat = DateFormat('HH:mm:ss.SSS');

  // ANSI Color Codes
  static const String reset = '\x1B[0m';
  static const String red = '\x1B[31m';
  static const String green = '\x1B[32m';
  static const String yellow = '\x1B[33m';
  static const String blue = '\x1B[34m';
  static const String cyan = '\x1B[36m';
  static const String magenta = '\x1B[35m';
  static const String gray = '\x1B[90m';

  static String get timestamp => _dateFormat.format(DateTime.now());

  static String formatHeader(String tag, String title, {String color = blue}) {
    return '$color[$tag] [$timestamp] =========================$reset\n'
           '$color[$tag] $title$reset';
  }

  static String formatFooter(String tag, {String color = blue}) {
    return '$color[$tag] =========================$reset';
  }

  static String formatLine(String tag, String label, dynamic value, {String color = blue}) {
    return '$color[$tag] $label: $reset$value';
  }

  static String truncateVector(String jsonString) {
    try {
      final list = jsonDecode(jsonString);
      if (list is! List) return jsonString;
      if (list.length <= 4) return list.toString();
      
      final preview = list.take(3).toList();
      return '[${preview.join(', ')}, ...] (Dim: ${list.length})';
    } catch (_) {
      return 'Invalid vector JSON';
    }
  }

  static String prettyJson(dynamic json) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(json);
  }

  static String formatSize(int bytes) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0;
    double size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(2)} ${suffixes[i]}';
  }
}
