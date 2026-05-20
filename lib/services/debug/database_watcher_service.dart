import 'dart:async';
import 'package:objectbox/objectbox.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/objectbox/objectbox_service.dart';
import 'package:viora/services/debug/log_config.dart';
import 'package:viora/services/debug/log_formatter.dart';
import 'package:flutter/foundation.dart';

class DatabaseWatcherService {
  DatabaseWatcherService._();
  static final DatabaseWatcherService instance = DatabaseWatcherService._();

  final List<StreamSubscription> _subscriptions = [];
  
  // Cache to track changes
  final Map<int, EmbeddedPdfFile> _pdfCache = {};
  final Map<int, PendingEmbeddingTask> _taskCache = {};
  final Map<int, FileRegistryEntry> _registryCache = {};

  void start() {
    if (!LogConfig.enableWatcherLogs) return;

    final store = ObjectBoxService.instance.store;

    _watchBox<EmbeddedPdfFile>(store.box<EmbeddedPdfFile>(), (entities) {
      _handlePdfChanges(entities);
    });

    _watchBox<PendingEmbeddingTask>(store.box<PendingEmbeddingTask>(), (entities) {
      _handleTaskChanges(entities);
    });

    _watchBox<FileRegistryEntry>(store.box<FileRegistryEntry>(), (entities) {
      _handleRegistryChanges(entities);
    });
  }

  void stop() {
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _pdfCache.clear();
    _taskCache.clear();
    _registryCache.clear();
  }

  void _watchBox<T>(Box<T> box, void Function(List<T>) callback) {
    final store = ObjectBoxService.instance.store;
    // Initial fetch
    callback(box.getAll());
    // Watch for changes
    _subscriptions.add(store.watch<T>().listen((_) {
      callback(box.getAll());
    }));
  }

  void _handlePdfChanges(List<EmbeddedPdfFile> current) {
    final currentIds = current.map((e) => e.id).toSet();
    
    // Detect deletions
    final deletedIds = _pdfCache.keys.where((id) => !currentIds.contains(id)).toList();
    for (var id in deletedIds) {
      final deleted = _pdfCache.remove(id);
      if (deleted != null) {
        _logEntityChange('EmbeddedPdfFile', 'DELETED', deleted, null);
      }
    }

    // Detect insertions and updates
    for (var entity in current) {
      final previous = _pdfCache[entity.id];
      if (previous == null) {
        _logEntityChange('EmbeddedPdfFile', 'INSERTED', null, entity);
      } else if (_hasPdfChanged(previous, entity)) {
        _logEntityChange('EmbeddedPdfFile', 'UPDATED', previous, entity);
      }
      _pdfCache[entity.id] = entity;
    }
  }

  bool _hasPdfChanged(EmbeddedPdfFile old, EmbeddedPdfFile current) {
    return old.syncStatus != current.syncStatus ||
           old.lastModified != current.lastModified ||
           old.fileHash != current.fileHash ||
           old.hasEmbedding != current.hasEmbedding ||
           old.warning != current.warning;
  }

  void _handleTaskChanges(List<PendingEmbeddingTask> current) {
    final currentIds = current.map((e) => e.id).toSet();
    
    final deletedIds = _taskCache.keys.where((id) => !currentIds.contains(id)).toList();
    for (var id in deletedIds) {
      final deleted = _taskCache.remove(id);
      if (deleted != null) {
        _logEntityChange('PendingEmbeddingTask', 'DELETED', deleted, null);
      }
    }

    for (var entity in current) {
      final previous = _taskCache[entity.id];
      if (previous == null) {
        _logEntityChange('PendingEmbeddingTask', 'INSERTED', null, entity);
      } else if (previous.status != entity.status || previous.retryCount != entity.retryCount) {
        _logEntityChange('PendingEmbeddingTask', 'UPDATED', previous, entity);
      }
      _taskCache[entity.id] = entity;
    }
  }

  void _handleRegistryChanges(List<FileRegistryEntry> current) {
    final currentIds = current.map((e) => e.id).toSet();
    
    final deletedIds = _registryCache.keys.where((id) => !currentIds.contains(id)).toList();
    for (var id in deletedIds) {
      final deleted = _registryCache.remove(id);
      if (deleted != null) {
        _logEntityChange('FileRegistryEntry', 'DELETED', deleted, null);
      }
    }

    for (var entity in current) {
      final previous = _registryCache[entity.id];
      if (previous == null) {
        _logEntityChange('FileRegistryEntry', 'INSERTED', null, entity);
      } else if (previous.isDeleted != entity.isDeleted || previous.lastModified != entity.lastModified) {
        _logEntityChange('FileRegistryEntry', 'UPDATED', previous, entity);
      }
      _registryCache[entity.id] = entity;
    }
  }

  void _logEntityChange(String type, String action, dynamic old, dynamic current) {
    final tag = 'OBJECTBOX_MONITOR';
    final color = action == 'INSERTED' ? LogFormatter.green : (action == 'DELETED' ? LogFormatter.red : LogFormatter.yellow);
    
    final buffer = StringBuffer();
    buffer.writeln(LogFormatter.formatHeader(tag, 'ENTITY $action', color: color));
    buffer.writeln(LogFormatter.formatLine(tag, 'Type', type, color: color));
    
    if (current != null) {
      buffer.writeln(LogFormatter.formatLine(tag, 'ID', current.id, color: color));
      
      if (current is EmbeddedPdfFile) {
        buffer.writeln(LogFormatter.formatLine(tag, 'File Name', current.fileName, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'File Path', current.filePath, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'File Hash', current.fileHash, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'File Size', LogFormatter.formatSize(current.fileSize), color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Sync Status', current.syncStatus, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Has Embedding', current.hasEmbedding, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Chunk Count', current.chunkCount, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Dimension', current.embeddingDimension, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Last Modified', DateTime.fromMillisecondsSinceEpoch(current.lastModified), color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Uploaded At', DateTime.fromMillisecondsSinceEpoch(current.uploadedAt), color: color));
        if (current.warning != null) {
          buffer.writeln(LogFormatter.formatLine(tag, 'Warning', current.warning, color: LogFormatter.magenta));
        }
        if (current.pooledEmbeddingJson.isNotEmpty) {
           buffer.writeln(LogFormatter.formatLine(tag, 'Embedding', LogFormatter.truncateVector(current.pooledEmbeddingJson), color: color));
        }
      } else if (current is PendingEmbeddingTask) {
        buffer.writeln(LogFormatter.formatLine(tag, 'File Path', current.filePath, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'File Hash', current.fileHash, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Status', current.status, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Retry Count', current.retryCount, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Next Retry', DateTime.fromMillisecondsSinceEpoch(current.nextRetryAt), color: color));
        if (current.lastError != null) {
          buffer.writeln(LogFormatter.formatLine(tag, 'Last Error', current.lastError, color: LogFormatter.red));
        }
      } else if (current is FileRegistryEntry) {
        buffer.writeln(LogFormatter.formatLine(tag, 'File Path', current.filePath, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'File Hash', current.fileHash, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Is Deleted', current.isDeleted, color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Last Seen', DateTime.fromMillisecondsSinceEpoch(current.lastSeenAt), color: color));
        buffer.writeln(LogFormatter.formatLine(tag, 'Last Modified', DateTime.fromMillisecondsSinceEpoch(current.lastModified), color: color));
      }

      if (old != null && action == 'UPDATED') {
        buffer.writeln(LogFormatter.formatLine(tag, '--- CHANGES ---', '', color: LogFormatter.cyan));
        if (current is EmbeddedPdfFile && old is EmbeddedPdfFile) {
          if (old.syncStatus != current.syncStatus) {
             buffer.writeln(LogFormatter.formatLine(tag, 'Status Change', '${old.syncStatus} -> ${current.syncStatus}', color: LogFormatter.cyan));
          }
          if (old.hasEmbedding != current.hasEmbedding) {
             buffer.writeln(LogFormatter.formatLine(tag, 'Embedding', '${old.hasEmbedding} -> ${current.hasEmbedding}', color: LogFormatter.cyan));
          }
        } else if (current is PendingEmbeddingTask && old is PendingEmbeddingTask) {
          if (old.status != current.status) {
             buffer.writeln(LogFormatter.formatLine(tag, 'Status Change', '${old.status} -> ${current.status}', color: LogFormatter.cyan));
          }
          if (old.retryCount != current.retryCount) {
             buffer.writeln(LogFormatter.formatLine(tag, 'Retry Change', '${old.retryCount} -> ${current.retryCount}', color: LogFormatter.cyan));
          }
        } else if (current is FileRegistryEntry && old is FileRegistryEntry) {
          if (old.isDeleted != current.isDeleted) {
             buffer.writeln(LogFormatter.formatLine(tag, 'Deletion Change', '${old.isDeleted} -> ${current.isDeleted}', color: LogFormatter.cyan));
          }
        }
      }
    } else if (old != null) {
      buffer.writeln(LogFormatter.formatLine(tag, 'ID', old.id, color: color));
      if (old is EmbeddedPdfFile || old is PendingEmbeddingTask || old is FileRegistryEntry) {
        buffer.writeln(LogFormatter.formatLine(tag, 'Target File', old.filePath, color: color));
      }
    }

    buffer.write(LogFormatter.formatFooter(tag, color: color));
    debugPrint(buffer.toString());
  }
}
