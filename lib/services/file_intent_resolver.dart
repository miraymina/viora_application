class FileIntentResolver {
  static String extractQuery(Map<String, dynamic> payload) {
    final query = payload['query']?.toString();
    if (query != null && query.trim().isNotEmpty) return query.trim();
    final fileName = payload['fileName']?.toString();
    if (fileName != null && fileName.trim().isNotEmpty) {
      return fileName.trim();
    }
    return '';
  }
}

