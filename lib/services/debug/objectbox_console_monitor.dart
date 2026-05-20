import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/objectbox/objectbox_service.dart';
import 'package:viora/services/debug/database_watcher_service.dart';
import 'package:viora/services/debug/log_config.dart';
import 'package:viora/services/debug/log_formatter.dart';
import 'package:viora/objectbox.g.dart';

class ObjectBoxConsoleMonitor {
  ObjectBoxConsoleMonitor._();
  static final ObjectBoxConsoleMonitor instance = ObjectBoxConsoleMonitor._();

  Timer? _snapshotTimer;

  void start() {
    if (!LogConfig.enableObjectBoxLogs) return;

    debugPrint('${LogFormatter.magenta}[OBJECTBOX_MONITOR] Starting real-time monitoring...${LogFormatter.reset}');
    DatabaseWatcherService.instance.start();
    
    _snapshotTimer = Timer.periodic(
      Duration(seconds: LogConfig.snapshotIntervalSeconds),
      (_) => dumpDatabaseSummary(),
    );

    // Initial dump
    Future.delayed(const Duration(seconds: 2), dumpDatabaseSummary);
  }

  void stop() {
    _snapshotTimer?.cancel();
    DatabaseWatcherService.instance.stop();
    debugPrint('${LogFormatter.magenta}[OBJECTBOX_MONITOR] Monitoring stopped.${LogFormatter.reset}');
  }

  void dumpDatabaseSummary() {
    final store = ObjectBoxService.instance.store;
    final pdfBox = store.box<EmbeddedPdfFile>();
    final taskBox = store.box<PendingEmbeddingTask>();
    final registryBox = store.box<FileRegistryEntry>();

    final allPdfs = pdfBox.getAll();
    final synced = allPdfs.where((e) => e.syncStatus == EmbeddingSyncStatus.synced.name).length;
    final pending = allPdfs.where((e) => e.syncStatus == EmbeddingSyncStatus.pending.name).length;
    final failed = allPdfs.where((e) => e.syncStatus == EmbeddingSyncStatus.failed.name).length;
    final queueSize = taskBox.count();
    
    // Estimate DB size (simple file check)
    int dbSize = 0;
    try {
      final dbFile = File('${store.directoryPath}/data.mdb');
      if (dbFile.existsSync()) {
        dbSize = dbFile.lengthSync();
      }
    } catch (_) {}

    final tag = 'OBJECTBOX_STATS';
    final buffer = StringBuffer();
    buffer.writeln(LogFormatter.formatHeader(tag, 'DATABASE SNAPSHOT', color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'Total PDFs', allPdfs.length, color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'Synced', synced, color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'Pending', pending, color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'Failed', failed, color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'Queue Size', queueSize, color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'Registry Count', registryBox.count(), color: LogFormatter.magenta));
    buffer.writeln(LogFormatter.formatLine(tag, 'DB Size', LogFormatter.formatSize(dbSize), color: LogFormatter.magenta));
    buffer.write(LogFormatter.formatFooter(tag, color: LogFormatter.magenta));
    
    debugPrint(buffer.toString());
  }

  void dumpAllEmbeddings() {
    final all = ObjectBoxService.instance.embeddedPdfBox.getAll();
    debugPrint('${LogFormatter.cyan}[OBJECTBOX_DUMP] All Embeddings:${LogFormatter.reset}');
    for (var e in all) {
      debugPrint('  - ID: ${e.id}, File: ${e.fileName}, Status: ${e.syncStatus}, Dim: ${e.embeddingDimension}');
    }
  }

  void dumpPendingQueue() {
    final all = ObjectBoxService.instance.pendingTaskBox.getAll();
    debugPrint('${LogFormatter.cyan}[OBJECTBOX_DUMP] Pending Queue:${LogFormatter.reset}');
    for (var t in all) {
      debugPrint('  - ID: ${t.id}, File: ${t.filePath}, Status: ${t.status}, Retries: ${t.retryCount}');
    }
  }

  void dumpFailedTasks() {
    final failed = ObjectBoxService.instance.pendingTaskBox.query(
      PendingEmbeddingTask_.status.equals('failed')
    ).build().find();
    
    debugPrint('${LogFormatter.red}[OBJECTBOX_DUMP] Failed Tasks:${LogFormatter.reset}');
    for (var t in failed) {
      debugPrint('  - ID: ${t.id}, File: ${t.filePath}, Error: ${t.lastError}');
    }
  }

  void exportDatabaseAsJson() {
    final store = ObjectBoxService.instance.store;
    final data = {
      'EmbeddedPdfFile': store.box<EmbeddedPdfFile>().getAll().map((e) => {
        'id': e.id,
        'fileName': e.fileName,
        'filePath': e.filePath,
        'fileHash': e.fileHash,
        'syncStatus': e.syncStatus,
        'hasEmbedding': e.hasEmbedding,
      }).toList(),
      'PendingEmbeddingTask': store.box<PendingEmbeddingTask>().getAll().map((t) => {
        'id': t.id,
        'filePath': t.filePath,
        'status': t.status,
        'retryCount': t.retryCount,
      }).toList(),
      'FileRegistryEntry': store.box<FileRegistryEntry>().getAll().map((r) => {
        'id': r.id,
        'filePath': r.filePath,
        'fileHash': r.fileHash,
        'isDeleted': r.isDeleted,
      }).toList(),
    };

    debugPrint('${LogFormatter.cyan}[OBJECTBOX_EXPORT] Full Database State (JSON):${LogFormatter.reset}');
    debugPrint(LogFormatter.prettyJson(data));
  }
}
