class FileTextNormalizer {
  static final RegExp _arabicDiacritics =
      RegExp(r'[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED]');
  static final RegExp _nonWord = RegExp(r'[^\p{L}\p{N}\s]+', unicode: true);
  static final RegExp _multiSpace = RegExp(r'\s+');

  static const Set<String> _stopWords = {
    'file',
    'document',
    'notes',
    'note',
    'open',
    'the',
    'a',
    'an',
    'pdf',
    'doc',
    'docx',
    'txt',
    'ppt',
    'pptx',
    'افتح',
    'ملف',
    'الملف',
    'وثيقة',
    'مستند',
  };

  static const Map<String, List<String>> _keywordExpansions = {
    'calculus': ['math', 'رياضة', 'تفاضل', 'تكامل'],
    'رياضة': ['math', 'calculus'],
    'math': ['رياضة', 'calculus'],
    'biology': ['bio', 'احياء'],
    'احياء': ['biology', 'bio'],
  };

  static String normalize(String input) {
    var text = input.toLowerCase();
    final extensionIndex = text.lastIndexOf('.');
    if (extensionIndex > 0) {
      text = text.substring(0, extensionIndex);
    }
    text = text
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll('/', ' ')
        .replaceAll('\\', ' ');
    text = _arabicDiacritics.hasMatch(text)
        ? text.replaceAll(_arabicDiacritics, '')
        : text;
    text = _normalizeArabic(text);
    text = text.replaceAll(_nonWord, ' ');
    text = text.replaceAll(_multiSpace, ' ').trim();
    return text;
  }

  static List<String> tokenize(String input) {
    final normalized = normalize(input);
    if (normalized.isEmpty) return const [];
    final tokens = normalized
        .split(' ')
        .where((token) => token.isNotEmpty)
        .toList();
    return tokens.where((token) => !_stopWords.contains(token)).toList();
  }

  static String buildKeywords({
    required String originalName,
    String? category,
  }) {
    final baseTokens = tokenize(originalName);
    final expanded = <String>{...baseTokens};
    if (category != null && category.isNotEmpty) {
      expanded.addAll(tokenize(category));
    }
    for (final token in baseTokens) {
      final extras = _keywordExpansions[token];
      if (extras != null) {
        expanded.addAll(extras.map(normalize));
      }
    }
    return expanded.join(' ');
  }

  static String _normalizeArabic(String text) {
    return text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ـ', '');
  }
}

