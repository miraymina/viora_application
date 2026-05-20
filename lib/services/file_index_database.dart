import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class FileIndexDatabase {
  FileIndexDatabase._();

  static final FileIndexDatabase instance = FileIndexDatabase._();

  static const String _dbName = 'viora_file_index.db';
  static const int _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final filePath = path.join(dbPath, _dbName);
    return openDatabase(
      filePath,
      version: _dbVersion,
      onCreate: _createSchema,
    );
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE file_index (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        original_name TEXT NOT NULL,
        normalized_name TEXT NOT NULL,
        path TEXT NOT NULL UNIQUE,
        extension TEXT NOT NULL,
        keywords TEXT NOT NULL,
        last_opened INTEGER,
        category TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_file_index_normalized ON file_index(normalized_name)',
    );
    await db.execute(
      'CREATE INDEX idx_file_index_keywords ON file_index(keywords)',
    );
    await db.execute('''
      CREATE TABLE file_embeddings (
        file_id INTEGER PRIMARY KEY,
        vector BLOB NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY(file_id) REFERENCES file_index(id) ON DELETE CASCADE
      )
    ''');
  }
}

