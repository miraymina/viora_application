import 'package:objectbox/objectbox.dart';

enum EmbeddingSyncStatus {
  pending,
  syncing,
  synced,
  failed,
  changed,
  deleted,
}

@Entity()
class EmbeddedPdfFile {
  @Id()
  int id;

  String fileName;

  @Unique()
  String filePath;

  @Index()
  String fileHash;

  @Index()
  int lastModified;

  @Index()
  int fileSize;

  int uploadedAt;
  String pooledEmbeddingJson;
  int chunkCount;
  int embeddingDimension;

  @Index()
  String syncStatus;

  bool hasEmbedding;
  int lastSyncedAt;
  String embeddingVersion;

  @Index()
  String indexedHash;

  String? warning;

  EmbeddedPdfFile({
    this.id = 0,
    required this.fileName,
    required this.filePath,
    required this.fileHash,
    required this.lastModified,
    required this.fileSize,
    required this.uploadedAt,
    required this.pooledEmbeddingJson,
    required this.chunkCount,
    required this.embeddingDimension,
    required this.syncStatus,
    this.hasEmbedding = false,
    this.lastSyncedAt = 0,
    this.embeddingVersion = 'v1',
    this.indexedHash = '',
    this.warning,
  });

  bool get isSynced => syncStatus == EmbeddingSyncStatus.synced.name;

  bool get needsReindex =>
      syncStatus == EmbeddingSyncStatus.changed.name ||
      syncStatus == EmbeddingSyncStatus.failed.name ||
      !hasEmbedding ||
      pooledEmbeddingJson.isEmpty;

  bool get isDuplicate => warning?.startsWith('duplicate:') ?? false;
}

@Entity()
class PendingEmbeddingTask {
  @Id()
  int id;

  @Unique()
  String filePath;

  String fileHash;
  int createdAt;
  int retryCount;
  String status;
  String? lastError;
  int nextRetryAt;

  PendingEmbeddingTask({
    this.id = 0,
    required this.filePath,
    required this.fileHash,
    required this.createdAt,
    required this.retryCount,
    required this.status,
    this.lastError,
    required this.nextRetryAt,
  });
}

@Entity()
class FileRegistryEntry {
  @Id()
  int id;

  @Unique()
  String filePath;

  @Index()
  String fileHash;

  @Index()
  int lastModified;

  @Index()
  int fileSize;

  int lastSeenAt;
  bool isDeleted;

  FileRegistryEntry({
    this.id = 0,
    required this.filePath,
    required this.fileHash,
    required this.lastModified,
    required this.fileSize,
    required this.lastSeenAt,
    required this.isDeleted,
  });
}
