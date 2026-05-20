import 'package:viora/models/file_index_entry.dart';

class FileSearchResult {
  final FileIndexEntry entry;
  final double score;
  final List<String> matchedTokens;

  const FileSearchResult({
    required this.entry,
    required this.score,
    required this.matchedTokens,
  });
}

