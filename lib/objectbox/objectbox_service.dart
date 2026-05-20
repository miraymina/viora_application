import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:viora/objectbox/entities.dart';
import 'package:viora/objectbox/objectbox_store.dart';
import 'package:viora/services/logging.dart';
import 'package:objectbox/objectbox.dart';

class ObjectBoxService {
  ObjectBoxService._();

  static final ObjectBoxService instance = ObjectBoxService._();

  Store? _store;

  bool get isInitialized => _store != null;

  Future<void> initialize() async {
    if (_store != null) return;
    AppLogger.log('OBJECTBOX', 'Initializing ObjectBox store');
    final dir = await getApplicationDocumentsDirectory();
    final storePath = p.join(dir.path, 'objectbox');
    _store = await openObjectBoxStore(storePath);
    AppLogger.log('OBJECTBOX', 'ObjectBox store ready at $storePath');
  }

  Store get store {
    final store = _store;
    if (store == null) {
      throw StateError('ObjectBox store is not initialized.');
    }
    return store;
  }

  Box<EmbeddedPdfFile> get embeddedPdfBox => store.box<EmbeddedPdfFile>();

  Box<PendingEmbeddingTask> get pendingTaskBox => store.box<PendingEmbeddingTask>();

  Box<FileRegistryEntry> get registryBox => store.box<FileRegistryEntry>();

  Future<void> close() async {
    final store = _store;
    if (store == null) return;
    AppLogger.log('OBJECTBOX', 'Closing ObjectBox store');
    store.close();
    _store = null;
  }
}

