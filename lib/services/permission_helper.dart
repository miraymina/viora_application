import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:viora/services/logging.dart';

class PermissionHelper {
  static Future<bool> ensureStoragePermission({bool silent = false}) async {
    if (!Platform.isAndroid) return true;

    final deviceInfo = DeviceInfoPlugin();
    final androidInfo = await deviceInfo.androidInfo;
    final sdkInt = androidInfo.version.sdkInt;

    AppLogger.log('PERMISSION', 'Checking storage permission (sdk=$sdkInt)');

    if (sdkInt >= 30) {
      final manageStatus = await Permission.manageExternalStorage.status;
      if (manageStatus.isGranted) {
        AppLogger.log('PERMISSION', 'MANAGE_EXTERNAL_STORAGE granted');
        return true;
      }

      if (silent) {
        AppLogger.log('PERMISSION', 'Silent check failed for MANAGE_EXTERNAL_STORAGE');
        return false;
      }

      final result = await Permission.manageExternalStorage.request();
      if (result.isGranted) {
        AppLogger.log('PERMISSION', 'MANAGE_EXTERNAL_STORAGE granted after request');
        return true;
      }

      AppLogger.log('PERMISSION', 'MANAGE_EXTERNAL_STORAGE denied, falling back to storage');
    }

    final storageStatus = await Permission.storage.status;
    if (storageStatus.isGranted) {
      AppLogger.log('PERMISSION', 'READ_EXTERNAL_STORAGE granted');
      return true;
    }

    if (silent) {
      AppLogger.log('PERMISSION', 'Silent check failed for READ_EXTERNAL_STORAGE');
      return false;
    }

    final requestStatus = await Permission.storage.request();
    if (requestStatus.isGranted) {
      AppLogger.log('PERMISSION', 'READ_EXTERNAL_STORAGE granted after request');
      return true;
    }

    if (requestStatus.isPermanentlyDenied) {
      AppLogger.log('PERMISSION', 'Permission permanently denied; opening settings');
      await openAppSettings();
    }

    AppLogger.log('PERMISSION', 'Storage permission denied');
    return false;
  }
}

