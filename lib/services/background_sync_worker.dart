import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';
import 'package:viora/data/repositories/pdf_embedding_repository_impl.dart';
import 'package:viora/domain/repositories/pdf_embedding_repository.dart';
import 'package:viora/objectbox/objectbox_service.dart';
import 'package:viora/services/connectivity_monitor.dart';
import 'package:viora/services/embedding_api_service.dart';
import 'package:viora/services/embedding_sync_service.dart';
import 'package:viora/services/file_registry_manager.dart';
import 'package:viora/services/logging.dart';
import 'package:viora/services/pdf_scan_service.dart';
import 'package:viora/services/permission_helper.dart';
import 'package:viora/services/sync_queue_manager.dart';
import 'package:viora/services/hash_util.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:dio/dio.dart';
import 'package:viora/services/embedding_validation.dart';

import '../data/models/scanned_pdf.dart';

const String backgroundSyncTask = 'pdfBackgroundSyncTask';

class BackgroundSyncWorker {
  static Future<void> initialize() async {
    AppLogger.log('BG_WORKER', 'Initializing WorkManager');
    await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  }

  static Future<void> registerPeriodicTask() async {
    AppLogger.log('BG_WORKER', 'Registering periodic background sync task');
    await Workmanager().registerPeriodicTask(
      backgroundSyncTask,
      backgroundSyncTask,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingWorkPolicy.keep,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
  }
}

void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    AppLogger.log('BG_WORKER', 'Background task started: $task');

    await ObjectBoxService.instance.initialize();
    final repository = PdfEmbeddingRepositoryImpl(ObjectBoxService.instance);
    FileRegistryManager.initialize(repository);

    final hasPermission = await PermissionHelper.ensureStoragePermission(silent: true);
    if (!hasPermission) {
      AppLogger.log('BG_WORKER', 'Missing storage permission, skipping background scan');
      return true;
    }

    ConnectivityMonitor.instance.start();
    final apiService = EmbeddingApiService(Dio());
    final syncService = EmbeddingSyncService(repository: repository, apiService: apiService);
    SyncQueueManager.initialize(repository, syncService);

    await FileRegistryManager.instance.initializePrefs();
    await _migrateLegacyEmbeddings(repository);
    final nowEpoch = DateTime.now().millisecondsSinceEpoch;
    final lastFullScanAt = FileRegistryManager.instance.lastFullScanAt;
    final shouldFullScan = nowEpoch - lastFullScanAt > const Duration(hours: 24).inMilliseconds;
    final minModified = shouldFullScan ? null : FileRegistryManager.instance.lastScanAt;
    final roots = await PdfScanService.instance.resolveScanRoots();
    final knownDirs = FileRegistryManager.instance.listKnownDirectories();
    final scanRoots = <String>{...roots, ...knownDirs}.toList();

    final scannedPaths = <String>{};
    await for (final scanned in PdfScanService.instance.scanPdfFiles(
      roots: scanRoots,
      minModified: minModified,
    )) {
      scannedPaths.add(scanned.filePath);
      await _handleScannedFile(repository, scanned, nowEpoch);
    }

    if (shouldFullScan) {
      for (final entry in repository.listRegistryEntries()) {
        if (entry.isDeleted) continue;
        if (!scannedPaths.contains(entry.filePath) && !File(entry.filePath).existsSync()) {
          FileRegistryManager.instance.markDeleted(entry.filePath);
          repository.removeEmbeddedByPath(entry.filePath);
        }
      }
      await FileRegistryManager.instance.setLastFullScanAt(nowEpoch);
    }

    await FileRegistryManager.instance.setLastScanAt(nowEpoch);

    await SyncQueueManager.instance.processQueueOnce();
    AppLogger.log('BG_WORKER', 'Background task completed');
    return true;
  });
}

Future<void> _migrateLegacyEmbeddings(PdfEmbeddingRepository repository) async {
  final entries = repository.findUnsynced(limit: 5000);
  if (entries.isEmpty) return;
  for (final entry in entries) {
    final needsEmbeddingFlag = entry.pooledEmbeddingJson.isNotEmpty;
    final syncStatus = entry.syncStatus.isEmpty
        ? (needsEmbeddingFlag ? EmbeddingSyncStatus.synced.name : EmbeddingSyncStatus.pending.name)
        : entry.syncStatus;
    final updated = EmbeddedPdfFile(
      id: entry.id,
      fileName: entry.fileName,
      filePath: entry.filePath,
      fileHash: entry.fileHash,
      lastModified: entry.lastModified,
      fileSize: entry.fileSize,
      uploadedAt: entry.uploadedAt,
      pooledEmbeddingJson: entry.pooledEmbeddingJson,
      chunkCount: entry.chunkCount,
      embeddingDimension: entry.embeddingDimension,
      syncStatus: syncStatus,
      hasEmbedding: entry.hasEmbedding || needsEmbeddingFlag,
      lastSyncedAt: entry.lastSyncedAt == 0 && syncStatus == EmbeddingSyncStatus.synced.name
          ? entry.uploadedAt
          : entry.lastSyncedAt,
      embeddingVersion: entry.embeddingVersion.isEmpty ? 'v1' : entry.embeddingVersion,
      indexedHash: entry.indexedHash.isEmpty ? entry.fileHash : entry.indexedHash,
      warning: entry.warning,
    );
    repository.upsertEmbedded(updated);
  }
}

Future<void> _handleScannedFile(
  PdfEmbeddingRepository repository,
  ScannedPdf scanned,
  int now,
) async {
  if (scanned.fileSize <= 0) {
    AppLogger.error('SYNC_CHECK', 'Corrupted or empty PDF: ${scanned.filePath}');
    final registry = FileRegistryEntry(
      id: repository.getRegistryByPath(scanned.filePath)?.id ?? 0,
      filePath: scanned.filePath,
      fileHash: 'invalid',
      lastModified: scanned.lastModified,
      fileSize: scanned.fileSize,
      lastSeenAt: now,
      isDeleted: false,
    );
    repository.upsertRegistry(registry);
    final failedTask = PendingEmbeddingTask(
      id: repository.getPendingByPath(scanned.filePath)?.id ?? 0,
      filePath: scanned.filePath,
      fileHash: 'invalid',
      createdAt: now,
      retryCount: 0,
      status: 'failed',
      lastError: 'Empty or corrupted PDF',
      nextRetryAt: now + const Duration(hours: 24).inMilliseconds,
    );
    repository.upsertPendingTask(failedTask);
    return;
  }

  final existingRegistry = repository.getRegistryByPath(scanned.filePath);
  final registryUnchanged = existingRegistry != null &&
      existingRegistry.lastModified == scanned.lastModified &&
      existingRegistry.fileSize == scanned.fileSize &&
      !existingRegistry.isDeleted;

  final hash = registryUnchanged
      ? existingRegistry.fileHash
      : await HashUtil.sha256OfFile(scanned.filePath);
  if (hash.isEmpty) {
    AppLogger.error('SYNC_CHECK', 'Failed to hash PDF: ${scanned.filePath}');
    return;
  }

  final duplicate = repository.getEmbeddedByHash(hash);
  if (duplicate != null && duplicate.filePath != scanned.filePath) {
    final validation = EmbeddingValidator.validateEmbedded(duplicate);
    if (validation.isValid) {
      _linkDuplicateEmbedding(repository, scanned, duplicate, now);
      AppLogger.log('SYNC_CHECK', 'Duplicate hash detected, linked: ${scanned.filePath}');
      _upsertRegistryFromScan(repository, scanned, hash, now);
      return;
    }
    _markDuplicatePlaceholder(repository, scanned, hash, now);
    AppLogger.log('SYNC_CHECK', 'Duplicate hash detected, marked pending: ${scanned.filePath}');
    _upsertRegistryFromScan(repository, scanned, hash, now);
    return;
  }

  _upsertRegistryFromScan(repository, scanned, hash, now);

  final embedded = repository.getEmbeddedByPath(scanned.filePath);
  final fileChanged = embedded != null &&
      (embedded.fileHash != hash ||
          embedded.lastModified != scanned.lastModified ||
          embedded.fileSize != scanned.fileSize);

  if (embedded != null && !fileChanged) {
    final validation = EmbeddingValidator.validateEmbedded(embedded);
    if (embedded.isSynced && validation.isValid) {
      AppLogger.log('SYNC_CHECK', 'File already embedded, skipping: ${scanned.filePath}');
      return;
    }
    if (!validation.isValid) {
      AppLogger.log('SYNC_CHECK', 'Missing embedding detected: ${scanned.filePath}');
      _markForReindex(repository, embedded, reason: validation.reason ?? 'invalid-embedding');
    }
  }

  if (embedded != null && fileChanged) {
    AppLogger.log('SYNC_CHECK', 'File changed, re-index required: ${scanned.filePath}');
    _markForReindex(repository, embedded, reason: 'file-changed');
  }

  if (embedded != null && embedded.isSynced && !fileChanged) {
    return;
  }

  SyncQueueManager.instance.addTask(filePath: scanned.filePath, fileHash: hash);
}

void _upsertRegistryFromScan(
  PdfEmbeddingRepository repository,
  ScannedPdf scanned,
  String hash,
  int now,
) {
  final registry = FileRegistryEntry(
    id: repository.getRegistryByPath(scanned.filePath)?.id ?? 0,
    filePath: scanned.filePath,
    fileHash: hash,
    lastModified: scanned.lastModified,
    fileSize: scanned.fileSize,
    lastSeenAt: now,
    isDeleted: false,
  );
  repository.upsertRegistry(registry);
}

void _markForReindex(
  PdfEmbeddingRepository repository,
  EmbeddedPdfFile embedded, {
  required String reason,
}) {
  final updated = EmbeddedPdfFile(
    id: embedded.id,
    fileName: embedded.fileName,
    filePath: embedded.filePath,
    fileHash: embedded.fileHash,
    lastModified: embedded.lastModified,
    fileSize: embedded.fileSize,
    uploadedAt: embedded.uploadedAt,
    pooledEmbeddingJson: embedded.pooledEmbeddingJson,
    chunkCount: embedded.chunkCount,
    embeddingDimension: embedded.embeddingDimension,
    syncStatus: EmbeddingSyncStatus.changed.name,
    hasEmbedding: false,
    lastSyncedAt: embedded.lastSyncedAt,
    embeddingVersion: embedded.embeddingVersion,
    indexedHash: embedded.indexedHash.isEmpty ? embedded.fileHash : embedded.indexedHash,
    warning: reason,
  );
  repository.upsertEmbedded(updated);
}

void _linkDuplicateEmbedding(
  PdfEmbeddingRepository repository,
  ScannedPdf scanned,
  EmbeddedPdfFile source,
  int now,
) {
  final linked = EmbeddedPdfFile(
    id: repository.getEmbeddedByPath(scanned.filePath)?.id ?? 0,
    fileName: scanned.fileName,
    filePath: scanned.filePath,
    fileHash: source.fileHash,
    lastModified: scanned.lastModified,
    fileSize: scanned.fileSize,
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

void _markDuplicatePlaceholder(
  PdfEmbeddingRepository repository,
  ScannedPdf scanned,
  String hash,
  int now,
) {
  final placeholder = EmbeddedPdfFile(
    id: repository.getEmbeddedByPath(scanned.filePath)?.id ?? 0,
    fileName: scanned.fileName,
    filePath: scanned.filePath,
    fileHash: hash,
    lastModified: scanned.lastModified,
    fileSize: scanned.fileSize,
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
  repository.upsertEmbedded(placeholder);
}
