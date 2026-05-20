import 'package:flutter/foundation.dart';
import 'package:viora/services/logging.dart';
import 'package:viora/services/startup_manager.dart';

class PdfSyncViewModel extends ChangeNotifier {
  bool _isReady = false;

  bool get isReady => _isReady;

  Future<void> initialize() async {
    if (_isReady) return;
    AppLogger.log('VIEWMODEL', 'Initializing PDF sync view model');
    await StartupManager.instance.initializeApp();
    _isReady = true;
    notifyListeners();
  }
}

