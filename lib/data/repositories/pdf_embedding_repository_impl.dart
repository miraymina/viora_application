import 'package:viora/domain/repositories/pdf_embedding_repository.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/objectbox.g.dart';
import 'package:viora/objectbox/objectbox_service.dart';
import 'package:viora/services/debug/query_watcher_manager.dart';

class PdfEmbeddingRepositoryImpl implements PdfEmbeddingRepository {
  PdfEmbeddingRepositoryImpl(this._objectBoxService);

  final ObjectBoxService _objectBoxService;

  @override
  EmbeddedPdfFile? getEmbeddedByPath(String path) {
    return QueryWatcherManager.trackQuerySync('getEmbeddedByPath', () {
      final box = _objectBoxService.embeddedPdfBox;
      return box.query(EmbeddedPdfFile_.filePath.equals(path)).build().findFirst();
    });
  }

  @override
  EmbeddedPdfFile? getEmbeddedByHash(String hash) {
    return QueryWatcherManager.trackQuerySync('getEmbeddedByHash', () {
      final box = _objectBoxService.embeddedPdfBox;
      return box.query(EmbeddedPdfFile_.fileHash.equals(hash)).build().findFirst();
    });
  }

  @override
  List<EmbeddedPdfFile> listEmbeddedByHash(String hash) {
    return QueryWatcherManager.trackQuerySync('listEmbeddedByHash', () {
      final box = _objectBoxService.embeddedPdfBox;
      final query = box.query(EmbeddedPdfFile_.fileHash.equals(hash)).build();
      try {
        return query.find();
      } finally {
        query.close();
      }
    });
  }

  @override
  int upsertEmbedded(EmbeddedPdfFile record) {
    return _objectBoxService.embeddedPdfBox.put(record, mode: PutMode.put);
  }

  @override
  void removeEmbeddedByPath(String path) {
    final box = _objectBoxService.embeddedPdfBox;
    final record = box.query(EmbeddedPdfFile_.filePath.equals(path)).build().findFirst();
    if (record != null) {
      box.remove(record.id);
    }
  }

  @override
  PendingEmbeddingTask? getPendingByPath(String path) {
    final box = _objectBoxService.pendingTaskBox;
    return box.query(PendingEmbeddingTask_.filePath.equals(path)).build().findFirst();
  }

  @override
  PendingEmbeddingTask? getPendingByHash(String hash) {
    final box = _objectBoxService.pendingTaskBox;
    return box.query(PendingEmbeddingTask_.fileHash.equals(hash)).build().findFirst();
  }

  @override
  int upsertPendingTask(PendingEmbeddingTask task) {
    return _objectBoxService.pendingTaskBox.put(task, mode: PutMode.put);
  }

  @override
  void removePendingTask(int id) {
    _objectBoxService.pendingTaskBox.remove(id);
  }

  @override
  List<PendingEmbeddingTask> listPendingTasks({required int limit, required int now}) {
    return QueryWatcherManager.trackQuerySync('listPendingTasks', () {
      final box = _objectBoxService.pendingTaskBox;
      final statusFilter = PendingEmbeddingTask_.status.equals('pending')
          .or(PendingEmbeddingTask_.status.equals('retrying'))
          .or(PendingEmbeddingTask_.status.equals('syncing'));
      final query = box
          .query(
            PendingEmbeddingTask_.nextRetryAt.lessOrEqual(now).and(statusFilter),
          )
          .order(PendingEmbeddingTask_.nextRetryAt)
          .build();
      try {
        return query.find().take(limit).toList();
      } finally {
        query.close();
      }
    });
  }

  @override
  List<PendingEmbeddingTask> findPendingSync({required int limit, required int now}) {
    return QueryWatcherManager.trackQuerySync('findPendingSync', () {
      final box = _objectBoxService.pendingTaskBox;
      final statusFilter = PendingEmbeddingTask_.status.equals('pending')
          .or(PendingEmbeddingTask_.status.equals('retrying'))
          .or(PendingEmbeddingTask_.status.equals('syncing'));
      final query = box
          .query(
            PendingEmbeddingTask_.nextRetryAt.lessOrEqual(now).and(statusFilter),
          )
          .order(PendingEmbeddingTask_.nextRetryAt)
          .build();
      try {
        return query.find().take(limit).toList();
      } finally {
        query.close();
      }
    });
  }

  @override
  List<EmbeddedPdfFile> findUnsynced({required int limit}) {
    final box = _objectBoxService.embeddedPdfBox;
    final query = box
        .query(
          EmbeddedPdfFile_.syncStatus.notEquals(EmbeddingSyncStatus.synced.name)
              .or(EmbeddedPdfFile_.hasEmbedding.equals(false)),
        )
        .order(EmbeddedPdfFile_.lastModified, flags: Order.descending)
        .build();
    try {
      return query.find().take(limit).toList();
    } finally {
      query.close();
    }
  }

  @override
  List<EmbeddedPdfFile> findChangedFiles({required int limit}) {
    final box = _objectBoxService.embeddedPdfBox;
    final query = box
        .query(EmbeddedPdfFile_.syncStatus.equals(EmbeddingSyncStatus.changed.name))
        .order(EmbeddedPdfFile_.lastModified, flags: Order.descending)
        .build();
    try {
      return query.find().take(limit).toList();
    } finally {
      query.close();
    }
  }

  @override
  FileRegistryEntry? getRegistryByPath(String path) {
    final box = _objectBoxService.registryBox;
    return box.query(FileRegistryEntry_.filePath.equals(path)).build().findFirst();
  }

  @override
  FileRegistryEntry? getRegistryByHash(String hash) {
    final box = _objectBoxService.registryBox;
    return box.query(FileRegistryEntry_.fileHash.equals(hash)).build().findFirst();
  }

  @override
  int upsertRegistry(FileRegistryEntry entry) {
    return _objectBoxService.registryBox.put(entry, mode: PutMode.put);
  }

  @override
  List<FileRegistryEntry> listRegistryEntries() {
    return _objectBoxService.registryBox.getAll();
  }
}
