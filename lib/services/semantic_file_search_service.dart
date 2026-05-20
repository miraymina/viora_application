import 'dart:math';

import 'package:viora/models/file_index_entry.dart';
import 'package:viora/models/file_search_result.dart';
import 'package:viora/services/file_index_repository.dart';
import 'package:viora/services/file_text_normalizer.dart';

class SemanticFileSearchService {
  SemanticFileSearchService({FileIndexRepository? repository})
      : _repository = repository ?? FileIndexRepository.instance;

  final FileIndexRepository _repository;

  Future<List<FileSearchResult>> search(
    String query, {
    int limit = 5,
    double minScore = 0.35,
  }) async {
    final normalizedQuery = FileTextNormalizer.normalize(query);
    if (normalizedQuery.isEmpty) return [];

    final entries = await _repository.fetchAll();
    final results = <FileSearchResult>[];

    for (final entry in entries) {
      final score = _scoreEntry(normalizedQuery, entry);
      if (score < minScore) continue;
      final matchedTokens = _matchedTokens(normalizedQuery, entry);
      results.add(
        FileSearchResult(entry: entry, score: score, matchedTokens: matchedTokens),
      );
    }

    results.sort((a, b) => b.score.compareTo(a.score));
    if (results.length <= limit) return results;
    return results.sublist(0, limit);
  }

  double _scoreEntry(String normalizedQuery, FileIndexEntry entry) {
    final name = entry.normalizedName;
    final keywords = entry.keywords;

    final nameScore = _similarity(normalizedQuery, name);
    final keywordScore = _similarity(normalizedQuery, keywords);
    final containsBoost = name.contains(normalizedQuery) ? 0.2 : 0.0;

    final queryTokens = FileTextNormalizer.tokenize(normalizedQuery);
    final entryTokens = {
      ...FileTextNormalizer.tokenize(name),
      ...FileTextNormalizer.tokenize(keywords),
    };
    final overlap = _tokenOverlap(queryTokens, entryTokens);

    final score = (nameScore * 0.5) + (keywordScore * 0.3) + (overlap * 0.2);
    return (score + containsBoost).clamp(0.0, 1.0);
  }

  List<String> _matchedTokens(String normalizedQuery, FileIndexEntry entry) {
    final queryTokens = FileTextNormalizer.tokenize(normalizedQuery).toSet();
    final entryTokens = {
      ...FileTextNormalizer.tokenize(entry.normalizedName),
      ...FileTextNormalizer.tokenize(entry.keywords),
    };
    return queryTokens.intersection(entryTokens).toList();
  }

  double _tokenOverlap(List<String> queryTokens, Set<String> entryTokens) {
    if (queryTokens.isEmpty || entryTokens.isEmpty) return 0.0;
    var matches = 0;
    for (final token in queryTokens) {
      if (entryTokens.contains(token)) {
        matches += 1;
      } else {
        for (final entryToken in entryTokens) {
          if (entryToken.startsWith(token) || token.startsWith(entryToken)) {
            matches += 1;
            break;
          }
        }
      }
    }
    return matches / max(queryTokens.length, 1);
  }

  double _similarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    if (a == b) return 1.0;
    final distance = _levenshtein(a, b);
    final maxLen = max(a.length, b.length);
    if (maxLen == 0) return 0.0;
    return 1.0 - (distance / maxLen);
  }

  int _levenshtein(String s, String t) {
    final m = s.length;
    final n = t.length;
    if (m == 0) return n;
    if (n == 0) return m;

    final List<int> prev = List<int>.generate(n + 1, (i) => i);
    final List<int> curr = List<int>.filled(n + 1, 0);

    for (var i = 1; i <= m; i++) {
      curr[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = s[i - 1] == t[j - 1] ? 0 : 1;
        curr[j] = [
          curr[j - 1] + 1,
          prev[j] + 1,
          prev[j - 1] + cost,
        ].reduce(min);
      }
      for (var j = 0; j <= n; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[n];
  }
}

