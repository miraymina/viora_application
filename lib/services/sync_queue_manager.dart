import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:viora/domain/repositories/pdf_embedding_repository.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/services/connectivity_monitor.dart';
import 'package:viora/services/embedding_sync_service.dart';
import 'package:viora/services/logging.dart';
import 'package:viora/services/debug/log_config.dart';
import 'package:viora/services/debug/log_formatter.dart';

class SyncQueueManager {
  SyncQueueManager._(this._repository, this._syncService);

  static SyncQueueManager? _instance;

  final PdfEmbeddingRepository _repository;
  final EmbeddingSyncService _syncService;
  Timer? _timer;
  bool _isProcessing = false;

  static void initialize(PdfEmbeddingRepository repository, EmbeddingSyncService syncService) {
    _instance = SyncQueueManager._(repository, syncService);
  }

  static SyncQueueManager get instance {
    final instance = _instance;
    if (instance == null) {
      throw StateError('SyncQueueManager not initialized');
    }
    return instance;
  }

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => processQueueOnce());
    processQueueOnce();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void addTask({required String filePath, required String fileHash}) {
    final existing = _repository.getPendingByPath(filePath);
    if (existing != null && existing.status != 'failed' && existing.fileHash == fileHash) {
      AppLogger.log('SYNC_QUEUE', 'Task already queued: $filePath');
      return;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final task = PendingEmbeddingTask(
      id: existing?.id ?? 0,
      filePath: filePath,
      fileHash: fileHash,
      createdAt: existing?.createdAt ?? now,
      retryCount: existing?.retryCount ?? 0,
      status: existing?.status ?? 'pending',
      lastError: existing?.lastError,
      nextRetryAt: now,
    );
    _repository.upsertPendingTask(task);
    AppLogger.log('SYNC_QUEUE', 'Task added: $filePath');
  }

  List<PendingEmbeddingTask> nextBatch({required int batchSize}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _repository.findPendingSync(limit: batchSize, now: now);
  }

  void markTaskStatus(PendingEmbeddingTask task, String status,
      {String? lastError, int? nextRetryAt, int? retryCount}) {
    final updated = PendingEmbeddingTask(
      id: task.id,
      filePath: task.filePath,
      fileHash: task.fileHash,
      createdAt: task.createdAt,
      retryCount: retryCount ?? task.retryCount,
      status: status,
      lastError: lastError ?? task.lastError,
      nextRetryAt: nextRetryAt ?? task.nextRetryAt,
    );
    _repository.upsertPendingTask(updated);
  }

  Future<void> processQueueOnce() async {
    if (_isProcessing) return;
    _isProcessing = true;
    try {
      if (!ConnectivityMonitor.instance.isOnline) {
        AppLogger.log('SYNC_QUEUE', 'Waiting for internet');
        return;
      }
      AppLogger.log('SYNC_QUEUE', 'Processing queue');
      final tasks = nextBatch(batchSize: 5);
      if (tasks.isEmpty) {
        AppLogger.log('SYNC_QUEUE', 'No pending tasks');
        return;
      }

      for (final task in tasks) {
        markTaskStatus(task, 'syncing');
        if (LogConfig.enableSyncLogs) {
           debugPrint('${LogFormatter.yellow}[OBJECTBOX_SYNC] Upload started: ${task.filePath}${LogFormatter.reset}');
        }
        AppLogger.log('SYNC_QUEUE', 'Upload started: ${task.filePath}');
      }

      try {
        final stopwatch = Stopwatch()..start();
        await _syncService.syncTasks(tasks);
        stopwatch.stop();
        for (final task in tasks) {
          if (LogConfig.enableSyncLogs) {
             debugPrint('${LogFormatter.green}[OBJECTBOX_SYNC] Upload success: ${task.filePath} (${stopwatch.elapsedMilliseconds}ms)${LogFormatter.reset}');
          }
          AppLogger.log('SYNC_QUEUE', 'Upload success: ${task.filePath}');
        }
      } catch (error) {
        final now = DateTime.now();
        for (final task in tasks) {
          final retryCount = task.retryCount + 1;
          if (retryCount > 4) {
            markTaskStatus(
              task,
              'failed',
              lastError: error.toString(),
              retryCount: retryCount,
              nextRetryAt: now.add(const Duration(hours: 24)).millisecondsSinceEpoch,
            );
            if (LogConfig.enableSyncLogs) {
               debugPrint('${LogFormatter.red}[OBJECTBOX_SYNC] Upload failed permanently: ${task.filePath} - $error${LogFormatter.reset}');
            }
            AppLogger.log('SYNC_QUEUE', 'Upload failed permanently: ${task.filePath}');
            continue;
          }
          final nextRetryAt = _nextRetryAt(now, retryCount);
          markTaskStatus(
            task,
            'retrying',
            lastError: error.toString(),
            retryCount: retryCount,
            nextRetryAt: nextRetryAt.millisecondsSinceEpoch,
          );
          if (LogConfig.enableSyncLogs) {
             debugPrint('${LogFormatter.yellow}[OBJECTBOX_SYNC] Upload retry #$retryCount scheduled for ${task.filePath}${LogFormatter.reset}');
          }
          AppLogger.log('SYNC_QUEUE', 'Upload retry #$retryCount scheduled for ${task.filePath}');
        }
      }
    } finally {
      _isProcessing = false;
    }
  }

  DateTime _nextRetryAt(DateTime now, int retryCount) {
    if (retryCount <= 1) {
      return now.add(const Duration(minutes: 1));
    }
    if (retryCount == 2) {
      return now.add(const Duration(minutes: 5));
    }
    if (retryCount == 3) {
      return now.add(const Duration(minutes: 15));
    }
    return now.add(const Duration(hours: 1));
  }
}






