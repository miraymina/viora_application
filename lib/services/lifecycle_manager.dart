import 'package:flutter/widgets.dart';
import 'package:viora/services/file_watcher_service.dart';
import 'package:viora/services/logging.dart';
import 'package:viora/services/sync_queue_manager.dart';
import 'package:viora/services/startup_manager.dart';
import 'package:viora/services/debug/objectbox_console_monitor.dart';

class LifecycleManager with WidgetsBindingObserver {
  LifecycleManager._();

  static final LifecycleManager instance = LifecycleManager._();

  bool _isStarted = false;

  void start() {
    if (_isStarted) return;
    WidgetsBinding.instance.addObserver(this);
    _isStarted = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppLogger.log('LIFECYCLE', 'App lifecycle changed: $state');
    if (state == AppLifecycleState.paused) {
      SyncQueueManager.instance.stop();
      FileWatcherService.instance.stopWatching();
      ObjectBoxConsoleMonitor.instance.stop();
    }
    if (state == AppLifecycleState.resumed) {
      SyncQueueManager.instance.start();
      StartupManager.instance.resumeFileWatcher();
      ObjectBoxConsoleMonitor.instance.start();
    }
  }
}


