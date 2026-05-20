import 'package:viora/objectbox/entities.dart';

abstract class PdfEmbeddingRepository {
  EmbeddedPdfFile? getEmbeddedByPath(String path);

  EmbeddedPdfFile? getEmbeddedByHash(String hash);

  List<EmbeddedPdfFile> listEmbeddedByHash(String hash);

  int upsertEmbedded(EmbeddedPdfFile record);

  void removeEmbeddedByPath(String path);

  PendingEmbeddingTask? getPendingByPath(String path);

  PendingEmbeddingTask? getPendingByHash(String hash);

  int upsertPendingTask(PendingEmbeddingTask task);

  void removePendingTask(int id);

  List<PendingEmbeddingTask> listPendingTasks({required int limit, required int now});

  List<PendingEmbeddingTask> findPendingSync({required int limit, required int now});

  List<EmbeddedPdfFile> findUnsynced({required int limit});

  List<EmbeddedPdfFile> findChangedFiles({required int limit});

  FileRegistryEntry? getRegistryByPath(String path);

  FileRegistryEntry? getRegistryByHash(String hash);

  int upsertRegistry(FileRegistryEntry entry);

  List<FileRegistryEntry> listRegistryEntries();
}
