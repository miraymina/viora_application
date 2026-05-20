import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:viora/services/logging.dart';

class FileWatcherService {
  FileWatcherService._();

  static final FileWatcherService instance = FileWatcherService._();

  final Map<String, StreamSubscription<FileSystemEvent>> _subscriptions = {};
  final StreamController<String> _events = StreamController<String>.broadcast();
  final Set<String> _debounceSet = <String>{};
  Timer? _debounceTimer;

  Stream<String> get events => _events.stream;

  void startWatching(List<String> directories) {
    for (final dir in directories) {
      if (_subscriptions.containsKey(dir)) continue;
      final directory = Directory(dir);
      if (!directory.existsSync()) continue;

      AppLogger.log('FILE_WATCHER', 'Watching directory: $dir');
      final subscription = directory.watch(recursive: true).listen(
        (event) {
          final path = event.path;
          if (p.extension(path).toLowerCase() != '.pdf') return;
          _debounceSet.add(path);
          _scheduleDebounce();
        },
        onError: (error) {
          AppLogger.error('FILE_WATCHER', 'Watcher error in $dir', error: error);
        },
      );
      _subscriptions[dir] = subscription;
    }
  }

  void stopWatching() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  void _scheduleDebounce() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 3), () {
      for (final path in _debounceSet) {
        _events.add(path);
        AppLogger.log('FILE_WATCHER', 'File event detected: $path');
      }
      _debounceSet.clear();
    });
  }
}
