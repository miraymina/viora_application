import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viora/domain/repositories/pdf_embedding_repository.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/services/logging.dart';

class FileRegistryManager {
  FileRegistryManager._(this._repository);

  static FileRegistryManager? _instance;

  final PdfEmbeddingRepository _repository;
  SharedPreferences? _prefs;

  static void initialize(PdfEmbeddingRepository repository) {
    _instance = FileRegistryManager._(repository);
  }

  static FileRegistryManager get instance {
    final instance = _instance;
    if (instance == null) {
      throw StateError('FileRegistryManager not initialized');
    }
    return instance;
  }

  Future<void> initializePrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  int get lastScanAt => _prefs?.getInt('pdf_last_scan_at') ?? 0;

  int get lastFullScanAt => _prefs?.getInt('pdf_last_full_scan_at') ?? 0;

  Future<void> setLastScanAt(int value) async {
    await initializePrefs();
    await _prefs?.setInt('pdf_last_scan_at', value);
  }

  Future<void> setLastFullScanAt(int value) async {
    await initializePrefs();
    await _prefs?.setInt('pdf_last_full_scan_at', value);
  }

  FileRegistryEntry? getByPath(String path) => _repository.getRegistryByPath(path);

  FileRegistryEntry? getByHash(String hash) => _repository.getRegistryByHash(hash);

  void upsert(FileRegistryEntry entry) {
    _repository.upsertRegistry(entry);
  }

  List<String> listKnownDirectories() {
    final entries = _repository.listRegistryEntries();
    final directories = <String>{};
    for (final entry in entries) {
      directories.add(p.dirname(entry.filePath));
    }
    return directories.toList();
  }

  void markDeleted(String path) {
    final existing = _repository.getRegistryByPath(path);
    if (existing == null) return;
    final updated = FileRegistryEntry(
      id: existing.id,
      filePath: existing.filePath,
      fileHash: existing.fileHash,
      lastModified: existing.lastModified,
      fileSize: existing.fileSize,
      lastSeenAt: existing.lastSeenAt,
      isDeleted: true,
    );
    _repository.upsertRegistry(updated);
    AppLogger.log('FILE_REGISTRY', 'Marked deleted: $path');
  }
}


