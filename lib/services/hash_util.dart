import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:viora/services/logging.dart';

class HashUtil {
  static Future<String> sha256OfFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        AppLogger.log('HASH', 'File missing for hash: $filePath');
        return '';
      }
      final digest = await sha256.bind(file.openRead()).first;
      return digest.toString();
    } catch (error, stackTrace) {
      AppLogger.error('HASH', 'Failed to hash file: $filePath', error: error, stackTrace: stackTrace);
      return '';
    }
  }

  static String sha256OfString(String value) {
    final bytes = utf8.encode(value);
    return sha256.convert(bytes).toString();
  }
}

