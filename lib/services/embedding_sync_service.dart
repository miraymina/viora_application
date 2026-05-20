import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:viora/data/models/embedding_response.dart';
import 'package:viora/domain/repositories/pdf_embedding_repository.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/services/embedding_api_service.dart';
import 'package:viora/services/embedding_validation.dart';
import 'package:viora/services/file_registry_manager.dart';
import 'package:viora/services/hash_util.dart';
import 'package:viora/services/logging.dart';
import 'package:viora/services/debug/log_config.dart';
import 'package:viora/services/debug/log_formatter.dart';

class EmbeddingSyncService {
  EmbeddingSyncService({required this.repository, required this.apiService});

  final PdfEmbeddingRepository repository;
  final EmbeddingApiService apiService;

  static const int uploadBatchSize = 5;

  Future<void> syncTasks(List<PendingEmbeddingTask> tasks) async {
    if (tasks.isEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final candidates = <_UploadCandidate>[];

    for (final task in tasks) {
      AppLogger.log('SYNC_CHECK', 'Checking file: ${task.filePath}');
      final file = File(task.filePath);
      if (!await file.exists()) {
        AppLogger.log('SYNC_CHECK', 'File missing, marking deleted: ${task.filePath}');
        repository.removeEmbeddedByPath(task.filePath);
        repository.removePendingTask(task.id);
        FileRegistryManager.instance.markDeleted(task.filePath);
        continue;
      }

      final stat = await file.stat();
      final stopwatch = Stopwatch()..start();
      final hash = task.fileHash.isNotEmpty
          ? task.fileHash
          : await HashUtil.sha256OfFile(task.filePath);
      stopwatch.stop();
      if (LogConfig.enablePerformanceLogs) {
        debugPrint('${LogFormatter.gray}[OBJECTBOX_PERF] Hashing duration: ${stopwatch.elapsedMilliseconds}ms for ${task.filePath}${LogFormatter.reset}');
      }
      if (hash.isEmpty) {
        AppLogger.log('SYNC_CHECK', 'Hash unavailable, skipping: ${task.filePath}');
        _markTaskRetry(task, reason: 'hash-unavailable');
        continue;
      }

      _upsertRegistry(
        filePath: task.filePath,
        fileHash: hash,
        lastModified: stat.modified.millisecondsSinceEpoch,
        fileSize: stat.size,
        now: now,
      );

      final duplicate = repository.getEmbeddedByHash(hash);
      if (duplicate != null && duplicate.filePath != task.filePath) {
        final validation = EmbeddingValidator.validateEmbedded(duplicate);
        if (validation.isValid) {
          _linkDuplicateEmbedding(
            targetPath: task.filePath,
            targetStat: stat,
            source: duplicate,
            now: now,
          );
          repository.removePendingTask(task.id);
          if (LogConfig.enableSyncLogs) {
             debugPrint('${LogFormatter.yellow}[OBJECTBOX_SYNC] Duplicate hash detected, linked: ${task.filePath}${LogFormatter.reset}');
          }
          AppLogger.log('SYNC_CHECK', 'Duplicate hash detected, linked: ${task.filePath}');
          continue;
        }
        _markDuplicateWithoutEmbedding(task, stat, hash, now);
        repository.removePendingTask(task.id);
        AppLogger.log('SYNC_CHECK', 'Duplicate hash detected, marked pending: ${task.filePath}');
        continue;
      }

      final existing = repository.getEmbeddedByPath(task.filePath);
      final fileChanged = existing != null &&
          (existing.fileHash != hash ||
              existing.lastModified != stat.modified.millisecondsSinceEpoch ||
              existing.fileSize != stat.size);

      if (existing != null && !fileChanged) {
        final validation = EmbeddingValidator.validateEmbedded(existing);
        if (existing.isSynced && validation.isValid) {
          AppLogger.log('SYNC_CHECK', 'File already embedded, skipping');
          repository.removePendingTask(task.id);
          continue;
        }
        if (!validation.isValid) {
          AppLogger.log('SYNC_CHECK', 'Missing embedding detected: ${task.filePath}');
          _markForReindex(existing, reason: validation.reason ?? 'invalid-embedding');
        }
      } else if (existing != null && fileChanged) {
        AppLogger.log('SYNC_CHECK', 'File changed, re-index required: ${task.filePath}');
        _markForReindex(existing, reason: 'file-changed');
      } else if (existing == null) {
        AppLogger.log('SYNC_CHECK', 'No existing embedding, upload required: ${task.filePath}');
      }

      candidates.add(
        _UploadCandidate(
          file: file,
          task: task,
          stat: stat,
          hash: hash,
          existing: existing,
        ),
      );
    }

    if (candidates.isEmpty) {
      AppLogger.log('SYNC_UPLOAD', 'Upload skipped (no candidates)');
      return;
    }

    final files = candidates.map((candidate) => candidate.file).toList();
    AppLogger.log('SYNC_UPLOAD', 'Uploading batch (${files.length} files)');

    EmbeddingResponse response;
    try {
      response = await apiService.uploadFiles(files);
    } on DioException catch (error) {
      AppLogger.error('SYNC_UPLOAD', 'Batch upload failed', error: error);
      rethrow;
    }

    if (response.files.isEmpty) {
      throw StateError('Empty embedding response');
    }

    final embeddingDim = response.embeddingDim;
    final processedPaths = <String>{};
    final candidatesByName = <String, List<_UploadCandidate>>{};
    for (final candidate in candidates) {
      final name = p.basename(candidate.file.path);
      candidatesByName.putIfAbsent(name, () => []).add(candidate);
    }

    for (final payload in response.files) {
      final matches = candidatesByName[payload.filename];
      final candidate = matches == null || matches.isEmpty ? null : matches.removeAt(0);
      if (candidate == null) {
        AppLogger.log('SYNC_UPLOAD', 'Response file not found on device: ${payload.filename}');
        continue;
      }

      final validation = EmbeddingValidator.validatePayload(payload, embeddingDim);
      if (!validation.isValid) {
        AppLogger.error('SYNC_UPLOAD', 'Invalid embedding for ${candidate.file.path}');
        _markTaskRetry(candidate.task, reason: validation.reason ?? 'invalid-embedding');
        continue;
      }

      final embedded = EmbeddedPdfFile(
        id: candidate.existing?.id ?? 0,
        fileName: payload.filename,
        filePath: candidate.file.path,
        fileHash: candidate.hash,
        lastModified: candidate.stat.modified.millisecondsSinceEpoch,
        fileSize: candidate.stat.size,
        uploadedAt: now,
        pooledEmbeddingJson: jsonEncode(payload.pooledEmbedding),
        chunkCount: payload.chunkCount,
        embeddingDimension: embeddingDim,
        syncStatus: EmbeddingSyncStatus.synced.name,
        hasEmbedding: true,
        lastSyncedAt: now,
        embeddingVersion: 'v1',
        indexedHash: candidate.hash,
        warning: payload.warning,
      );

      repository.upsertEmbedded(embedded);
      if (candidate.task.id != 0) {
        repository.removePendingTask(candidate.task.id);
      }
      processedPaths.add(candidate.file.path);

      _upsertRegistry(
        filePath: candidate.file.path,
        fileHash: candidate.hash,
        lastModified: candidate.stat.modified.millisecondsSinceEpoch,
        fileSize: candidate.stat.size,
        now: now,
      );

      _linkDuplicateEmbeddings(embedded, now: now);
      AppLogger.log('SYNC_UPLOAD', 'Sync completed: ${candidate.file.path}');
    }

    for (final candidate in candidates) {
      if (processedPaths.contains(candidate.file.path)) continue;
      final retryAt = DateTime.now().add(const Duration(minutes: 1)).millisecondsSinceEpoch;
      final updated = PendingEmbeddingTask(
        id: candidate.task.id,
        filePath: candidate.task.filePath,
        fileHash: candidate.task.fileHash,
        createdAt: candidate.task.createdAt,
        retryCount: candidate.task.retryCount + 1,
        status: 'retrying',
        lastError: 'Missing response payload',
        nextRetryAt: retryAt,
      );
      repository.upsertPendingTask(updated);
      AppLogger.log('SYNC_UPLOAD', 'Response missing for ${candidate.file.path}, scheduled retry');
    }
  }

  void _markForReindex(EmbeddedPdfFile existing, {required String reason}) {
    final updated = EmbeddedPdfFile(
      id: existing.id,
      fileName: existing.fileName,
      filePath: existing.filePath,
      fileHash: existing.fileHash,
      lastModified: existing.lastModified,
      fileSize: existing.fileSize,
      uploadedAt: existing.uploadedAt,
      pooledEmbeddingJson: existing.pooledEmbeddingJson,
      chunkCount: existing.chunkCount,
      embeddingDimension: existing.embeddingDimension,
      syncStatus: EmbeddingSyncStatus.changed.name,
      hasEmbedding: false,
      lastSyncedAt: existing.lastSyncedAt,
      embeddingVersion: existing.embeddingVersion,
      indexedHash: existing.indexedHash.isEmpty ? existing.fileHash : existing.indexedHash,
      warning: reason,
    );
    repository.upsertEmbedded(updated);
  }

  void _markTaskRetry(PendingEmbeddingTask task, {required String reason}) {
    final retryAt = DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch;
    final updated = PendingEmbeddingTask(
      id: task.id,
      filePath: task.filePath,
      fileHash: task.fileHash,
      createdAt: task.createdAt,
      retryCount: task.retryCount + 1,
      status: 'retrying',
      lastError: reason,
      nextRetryAt: retryAt,
    );
    repository.upsertPendingTask(updated);
  }

  void _upsertRegistry({
    required String filePath,
    required String fileHash,
    required int lastModified,
    required int fileSize,
    required int now,
  }) {
    final registry = FileRegistryEntry(
      id: repository.getRegistryByPath(filePath)?.id ?? 0,
      filePath: filePath,
      fileHash: fileHash,
      lastModified: lastModified,
      fileSize: fileSize,
      lastSeenAt: now,
      isDeleted: false,
    );
    repository.upsertRegistry(registry);
  }

  void _linkDuplicateEmbedding({
    required String targetPath,
    required FileStat targetStat,
    required EmbeddedPdfFile source,
    required int now,
  }) {
    final linked = EmbeddedPdfFile(
      id: repository.getEmbeddedByPath(targetPath)?.id ?? 0,
      fileName: source.fileName,
      filePath: targetPath,
      fileHash: source.fileHash,
      lastModified: targetStat.modified.millisecondsSinceEpoch,
      fileSize: targetStat.size,
      uploadedAt: source.uploadedAt,
      pooledEmbeddingJson: source.pooledEmbeddingJson,
      chunkCount: source.chunkCount,
      embeddingDimension: source.embeddingDimension,
      syncStatus: EmbeddingSyncStatus.synced.name,
      hasEmbedding: true,
      lastSyncedAt: now,
      embeddingVersion: source.embeddingVersion,
      indexedHash: source.indexedHash.isEmpty ? source.fileHash : source.indexedHash,
      warning: 'duplicate:${source.filePath}',
    );
    repository.upsertEmbedded(linked);
  }

  void _markDuplicateWithoutEmbedding(
    PendingEmbeddingTask task,
    FileStat stat,
    String hash,
    int now,
  ) {
    final duplicate = EmbeddedPdfFile(
      id: repository.getEmbeddedByPath(task.filePath)?.id ?? 0,
      fileName: p.basename(task.filePath),
      filePath: task.filePath,
      fileHash: hash,
      lastModified: stat.modified.millisecondsSinceEpoch,
      fileSize: stat.size,
      uploadedAt: now,
      pooledEmbeddingJson: '',
      chunkCount: 0,
      embeddingDimension: 0,
      syncStatus: EmbeddingSyncStatus.pending.name,
      hasEmbedding: false,
      lastSyncedAt: 0,
      embeddingVersion: 'v1',
      indexedHash: hash,
      warning: 'duplicate:pending',
    );
    repository.upsertEmbedded(duplicate);
  }

  void _linkDuplicateEmbeddings(EmbeddedPdfFile source, {required int now}) {
    final duplicates = repository.listEmbeddedByHash(source.fileHash);
    for (final duplicate in duplicates) {
      if (duplicate.filePath == source.filePath) continue;
      if (duplicate.hasEmbedding) continue;
      final updated = EmbeddedPdfFile(
        id: duplicate.id,
        fileName: duplicate.fileName,
        filePath: duplicate.filePath,
        fileHash: source.fileHash,
        lastModified: duplicate.lastModified,
        fileSize: duplicate.fileSize,
        uploadedAt: source.uploadedAt,
        pooledEmbeddingJson: source.pooledEmbeddingJson,
        chunkCount: source.chunkCount,
        embeddingDimension: source.embeddingDimension,
        syncStatus: EmbeddingSyncStatus.synced.name,
        hasEmbedding: true,
        lastSyncedAt: now,
        embeddingVersion: source.embeddingVersion,
        indexedHash: source.indexedHash.isEmpty ? source.fileHash : source.indexedHash,
        warning: 'duplicate:${source.filePath}',
      );
      repository.upsertEmbedded(updated);
    }
  }
}

class _UploadCandidate {
  const _UploadCandidate({
    required this.file,
    required this.task,
    required this.stat,
    required this.hash,
    required this.existing,
  });

  final File file;
  final PendingEmbeddingTask task;
  final FileStat stat;
  final String hash;
  final EmbeddedPdfFile? existing;
}
