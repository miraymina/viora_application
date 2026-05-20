import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/data/models/scanned_pdf.dart';
import 'package:viora/data/repositories/pdf_embedding_repository_impl.dart';
import 'package:viora/domain/repositories/pdf_embedding_repository.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/objectbox/objectbox_service.dart';
import 'package:viora/services/background_sync_worker.dart';
import 'package:viora/services/connectivity_monitor.dart';
import 'package:viora/services/embedding_api_service.dart';
import 'package:viora/services/embedding_sync_service.dart';
import 'package:viora/services/embedding_validation.dart';
import 'package:viora/services/file_registry_manager.dart';
import 'package:viora/services/file_watcher_service.dart';
import 'package:viora/services/hash_util.dart';
import 'package:viora/services/logging.dart';
import 'package:viora/services/pdf_scan_service.dart';
import 'package:viora/services/permission_helper.dart';
import 'package:viora/services/sync_queue_manager.dart';
import 'package:viora/services/lifecycle_manager.dart';
import 'package:viora/services/debug/objectbox_console_monitor.dart';

class StartupManager {
  StartupManager._();

  static final StartupManager instance = StartupManager._();

  PdfEmbeddingRepository? _repository;
  EmbeddingSyncService? _syncService;
  List<String> _watchDirectories = <String>[];

  Future<void> initializeApp() async {
    AppLogger.log('STARTUP', 'Initializing PDF embedding pipeline');
    await ObjectBoxService.instance.initialize();

    final repository = PdfEmbeddingRepositoryImpl(ObjectBoxService.instance);
    _repository = repository;
    FileRegistryManager.initialize(repository);

    final dio = Dio();
    final apiService = EmbeddingApiService(dio);
    _syncService = EmbeddingSyncService(repository: repository, apiService: apiService);

    ConnectivityMonitor.instance.start();
    SyncQueueManager.initialize(repository, _syncService!);

    await _migrateLegacyEmbeddings();
    await _runStartupFlow();
    _startRealtimeMonitoring();
    ObjectBoxConsoleMonitor.instance.start();
    LifecycleManager.instance.start();

    await BackgroundSyncWorker.initialize();
    await BackgroundSyncWorker.registerPeriodicTask();
  }

  Future<void> _migrateLegacyEmbeddings() async {
    final repository = _repository;
    if (repository == null) return;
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

  Future<void> _runStartupFlow() async {
    AppLogger.log('STARTUP', 'Running startup flow');
    final hasPermission = await PermissionHelper.ensureStoragePermission();
    if (!hasPermission) {
      AppLogger.log('STARTUP', 'Storage permission missing, skipping scan');
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final isFirstLaunch = !(prefs.getBool('pdf_initial_scan_done') ?? false);

    if (isFirstLaunch) {
      AppLogger.log('PDF_SCAN', 'First launch detected, full scan');
      await _fullScanAndQueue();
      await prefs.setBool('pdf_initial_scan_done', true);
    } else {
      AppLogger.log('PDF_SCAN', 'Incremental scan on app launch');
      await _incrementalScanAndQueue();
    }

    SyncQueueManager.instance.start();
  }

  Future<void> _fullScanAndQueue() async {
    final roots = await PdfScanService.instance.resolveScanRoots();
    await _scanAndQueue(roots: roots, fullScan: true);
  }

  Future<void> _incrementalScanAndQueue() async {
    final roots = await PdfScanService.instance.resolveScanRoots();
    final knownDirs = FileRegistryManager.instance.listKnownDirectories();
    final scanRoots = <String>{...roots, ...knownDirs}.toList();
    await _scanAndQueue(roots: scanRoots, fullScan: false);
  }

  Future<void> _scanAndQueue({required List<String> roots, required bool fullScan}) async {
    await FileRegistryManager.instance.initializePrefs();
    final minModified = fullScan ? null : FileRegistryManager.instance.lastScanAt;
    final now = DateTime.now().millisecondsSinceEpoch;

    final scannedPaths = <String>{};

    await for (final scanned in PdfScanService.instance.scanPdfFiles(
      roots: roots,
      minModified: minModified,
    )) {
      scannedPaths.add(scanned.filePath);
      await _handleScannedFile(scanned, now: now);
    }

    if (fullScan) {
      _handleDeletedFiles(scannedPaths);
      await FileRegistryManager.instance.setLastFullScanAt(now);
    }
    await FileRegistryManager.instance.setLastScanAt(now);
  }

  Future<void> _handleScannedFile(ScannedPdf scanned, {required int now}) async {
    final repository = _repository;
    if (repository == null) return;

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
        _linkDuplicateEmbedding(scanned, duplicate, now);
        AppLogger.log('SYNC_CHECK', 'Duplicate hash detected, linked: ${scanned.filePath}');
        _upsertRegistryFromScan(scanned, hash, now);
        return;
      }
      _markDuplicatePlaceholder(scanned, hash, now);
      AppLogger.log('SYNC_CHECK', 'Duplicate hash detected, marked pending: ${scanned.filePath}');
      _upsertRegistryFromScan(scanned, hash, now);
      return;
    }

    _upsertRegistryFromScan(scanned, hash, now);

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
        _markForReindex(embedded, reason: validation.reason ?? 'invalid-embedding');
      }
    }

    if (embedded != null && fileChanged) {
      AppLogger.log('SYNC_CHECK', 'File changed, re-index required: ${scanned.filePath}');
      _markForReindex(embedded, reason: 'file-changed');
    }

    if (embedded != null && embedded.isSynced && !fileChanged) {
      return;
    }

    SyncQueueManager.instance.addTask(filePath: scanned.filePath, fileHash: hash);
  }

  void _upsertRegistryFromScan(ScannedPdf scanned, String hash, int now) {
    final repository = _repository;
    if (repository == null) return;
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

  void _markForReindex(EmbeddedPdfFile embedded, {required String reason}) {
    final repository = _repository;
    if (repository == null) return;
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

  void _linkDuplicateEmbedding(ScannedPdf scanned, EmbeddedPdfFile source, int now) {
    final repository = _repository;
    if (repository == null) return;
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

  void _markDuplicatePlaceholder(ScannedPdf scanned, String hash, int now) {
    final repository = _repository;
    if (repository == null) return;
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

  void _handleDeletedFiles(Set<String> scannedPaths) {
    final repository = _repository;
    if (repository == null) return;

    for (final entry in repository.listRegistryEntries()) {
      if (entry.isDeleted) continue;
      if (!scannedPaths.contains(entry.filePath) && !File(entry.filePath).existsSync()) {
        AppLogger.log('FILE_WATCHER', 'Deleted PDF removed from index: ${entry.filePath}');
        FileRegistryManager.instance.markDeleted(entry.filePath);
        repository.removeEmbeddedByPath(entry.filePath);
      }
    }
  }

  void _startRealtimeMonitoring() {
    final repository = _repository;
    if (repository == null) return;

    FileWatcherService.instance.events.listen((path) async {
      AppLogger.log('FILE_WATCHER', 'Event received: $path');
      final file = File(path);
      if (!await file.exists()) {
        AppLogger.log('FILE_WATCHER', 'Deleted file detected: $path');
        FileRegistryManager.instance.markDeleted(path);
        repository.removeEmbeddedByPath(path);
        return;
      }

      final stat = await file.stat();
      final scanned = ScannedPdf(
        filePath: path,
        fileName: p.basename(path),
        lastModified: stat.modified.millisecondsSinceEpoch,
        fileSize: stat.size,
      );
      await _handleScannedFile(scanned, now: DateTime.now().millisecondsSinceEpoch);
    });

    PdfScanService.instance.resolveScanRoots().then((roots) {
      final knownDirs = FileRegistryManager.instance.listKnownDirectories();
      _watchDirectories = {...roots, ...knownDirs}.toList();
      FileWatcherService.instance.startWatching(_watchDirectories);
    });
  }

  void resumeFileWatcher() {
    if (_watchDirectories.isEmpty) return;
    FileWatcherService.instance.startWatching(_watchDirectories);
  }
}

