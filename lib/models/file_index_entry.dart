class FileIndexEntry {
  final int? id;
  final String originalName;
  final String normalizedName;
  final String path;
  final String extension;
  final String keywords;
  final int? lastOpened;
  final String? category;

  const FileIndexEntry({
    this.id,
    required this.originalName,
    required this.normalizedName,
    required this.path,
    required this.extension,
    required this.keywords,
    this.lastOpened,
    this.category,
  });

  FileIndexEntry copyWith({
    int? id,
    String? originalName,
    String? normalizedName,
    String? path,
    String? extension,
    String? keywords,
    int? lastOpened,
    String? category,
  }) {
    return FileIndexEntry(
      id: id ?? this.id,
      originalName: originalName ?? this.originalName,
      normalizedName: normalizedName ?? this.normalizedName,
      path: path ?? this.path,
      extension: extension ?? this.extension,
      keywords: keywords ?? this.keywords,
      lastOpened: lastOpened ?? this.lastOpened,
      category: category ?? this.category,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'original_name': originalName,
      'normalized_name': normalizedName,
      'path': path,
      'extension': extension,
      'keywords': keywords,
      'last_opened': lastOpened,
      'category': category,
    };
  }

  static FileIndexEntry fromMap(Map<String, Object?> map) {
    return FileIndexEntry(
      id: map['id'] as int?,
      originalName: map['original_name']?.toString() ?? '',
      normalizedName: map['normalized_name']?.toString() ?? '',
      path: map['path']?.toString() ?? '',
      extension: map['extension']?.toString() ?? '',
      keywords: map['keywords']?.toString() ?? '',
      lastOpened: map['last_opened'] as int?,
      category: map['category']?.toString(),
    );
  }
}

