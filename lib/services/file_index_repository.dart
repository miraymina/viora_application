import 'package:sqflite/sqflite.dart';
import 'package:viora/models/file_index_entry.dart';
import 'package:viora/services/file_index_database.dart';
import 'package:viora/services/file_text_normalizer.dart';

class FileIndexRepository {
  FileIndexRepository._();

  static final FileIndexRepository instance = FileIndexRepository._();

  Future<Database> get _db async => FileIndexDatabase.instance.database;

  /// In-memory cache to avoid re-querying SQLite on every search.
  List<FileIndexEntry>? _cache;

  Future<void> initialize() async {
    await _db;
    await _seedDummyDataIfEmpty();
  }

  Future<List<FileIndexEntry>> fetchAll() async {
    if (_cache != null) return _cache!;
    final db = await _db;
    final rows = await db.query('file_index');
    _cache = rows.map(FileIndexEntry.fromMap).toList();
    return _cache!;
  }

  /// Invalidate the in-memory cache (e.g. after adding new files).
  void invalidateCache() {
    _cache = null;
  }

  Future<void> upsert(FileIndexEntry entry) async {
    final db = await _db;
    await db.insert(
      'file_index',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    invalidateCache();
  }

  Future<void> updateLastOpened(int id, DateTime when) async {
    final db = await _db;
    await db.update(
      'file_index',
      {'last_opened': when.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> _seedDummyDataIfEmpty() async {
    final db = await _db;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM file_index'),
    );
    if ((count ?? 0) > 0) return;

    final dummyEntries = [
      _dummyEntry(
        originalName: 'Calculus Notes.pdf',
        path: '/storage/emulated/0/Documents/Calculus Notes.pdf',
        category: 'math',
      ),
      _dummyEntry(
        originalName: 'Calculus Final.pdf',
        path: '/storage/emulated/0/Documents/Calculus Final.pdf',
        category: 'math',
      ),
      _dummyEntry(
        originalName: 'رياضة اساسيات.pdf',
        path: '/storage/emulated/0/Documents/رياضة اساسيات.pdf',
        category: 'math',
      ),
      _dummyEntry(
        originalName: 'Biology Summary.docx',
        path: '/storage/emulated/0/Documents/Biology Summary.docx',
        category: 'biology',
      ),
      _dummyEntry(
        originalName: 'Physics Chapter 2.txt',
        path: '/storage/emulated/0/Documents/Physics Chapter 2.txt',
        category: 'physics',
      ),
      _dummyEntry(
        originalName: 'Linear Algebra Notes.pdf',
        path: '/storage/emulated/0/Documents/Linear Algebra Notes.pdf',
        category: 'math',
      ),
      _dummyEntry(
        originalName: 'محاضرة الكيمياء.pdf',
        path: '/storage/emulated/0/Documents/محاضرة الكيمياء.pdf',
        category: 'chemistry',
      ),
      _dummyEntry(
        originalName: 'Data Structures.pdf',
        path: '/storage/emulated/0/Documents/Data Structures.pdf',
        category: 'cs',
      ),
    ];

    for (final entry in dummyEntries) {
      await upsert(entry);
    }
  }

  FileIndexEntry _dummyEntry({
    required String originalName,
    required String path,
    String? category,
  }) {
    final normalizedName = FileTextNormalizer.normalize(originalName);
    final keywords = FileTextNormalizer.buildKeywords(
      originalName: originalName,
      category: category,
    );
    final extension = _extractExtension(originalName);
    return FileIndexEntry(
      originalName: originalName,
      normalizedName: normalizedName,
      path: path,
      extension: extension,
      keywords: keywords,
      category: category,
    );
  }

  String _extractExtension(String name) {
    final index = name.lastIndexOf('.');
    if (index <= 0 || index == name.length - 1) return '';
    return name.substring(index + 1).toLowerCase();
  }
}

