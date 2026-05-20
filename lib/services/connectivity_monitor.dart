import 'dart:async';
import 'dart:io';

import 'package:viora/services/logging.dart';

class ConnectivityMonitor {
  ConnectivityMonitor._();

  static final ConnectivityMonitor instance = ConnectivityMonitor._();

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  Timer? _timer;
  bool _isOnline = false;

  bool get isOnline => _isOnline;

  Stream<bool> get onStatusChanged => _controller.stream;

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 15), (_) => _check());
    _check();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _check() async {
    final previous = _isOnline;
    _isOnline = await _hasInternet();
    if (previous != _isOnline) {
      AppLogger.log('CONNECTIVITY', 'Internet status changed: $_isOnline');
      _controller.add(_isOnline);
    }
  }

  Future<bool> _hasInternet() async {
    try {
      final result = await InternetAddress.lookup('example.com');
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

