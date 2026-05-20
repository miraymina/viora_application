class ProcessedText {
  final String mappedText;
  final String finalText;

  const ProcessedText({
    required this.mappedText,
    required this.finalText,
  });
}

class TextProcessing {
  static String normalizeSpaces(String text) {
    if (text.isEmpty) return text;
    final buffer = StringBuffer();
    var lastWasSpace = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (ch == ' ') {
        if (!lastWasSpace) {
          buffer.write(' ');
          lastWasSpace = true;
        }
      } else {
        buffer.write(ch);
        lastWasSpace = false;
      }
    }
    var normalized = buffer.toString();
    if (normalized.startsWith(' ')) {
      normalized = normalized.substring(1);
    }
    if (normalized.endsWith(' ')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  static String applyWordSymbolMapping(String text) {
    final words = text.split(' ');
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      if (word == 'at') {
        words[i] = '@';
      } else if (word == 'dot') {
        words[i] = '.';
      } else if (word == 'underscore') {
        words[i] = '_';
      } else if (word == 'dash' || word == 'hyphen') {
        words[i] = '-';
      } else if (word == 'plus') {
        words[i] = '+';
      } else if (word == 'space') {
        words[i] = ' ';
      }
    }
    return words.join(' ');
  }

  static String compactSymbolSpacing(String text) {
    const symbols = ['@', '.', '_', '-', '+'];
    var compacted = text;
    for (final symbol in symbols) {
      compacted = compacted.replaceAll(' $symbol ', symbol);
      compacted = compacted.replaceAll(' $symbol', symbol);
      compacted = compacted.replaceAll('$symbol ', symbol);
    }
    return compacted;
  }

  static ProcessedText processWithSteps({
    required String rawText,
    required bool isPassword,
    required bool isEmailField,
  }) {
    final letterMode = (isEmailField || isPassword)
        ? _parseLetterMode(
            rawText: rawText,
            preserveCase: isPassword,
            isEmailField: isEmailField,
          )
        : null;

    if (letterMode != null) {
      print("TOKENS -> ${letterMode.tokens}");
      print("PARSED CHARS -> ${letterMode.parsedChars}");
      print("FINAL STRING -> ${letterMode.finalText}");
      return ProcessedText(
        mappedText: letterMode.finalText,
        finalText: letterMode.finalText,
      );
    }

    if (isPassword) {
      final mapped = applyWordSymbolMapping(rawText);
      return ProcessedText(mappedText: mapped, finalText: mapped);
    }

    final lower = isEmailField ? rawText.toLowerCase() : rawText;
    final mapped = applyWordSymbolMapping(lower);
    final compacted = compactSymbolSpacing(mapped);
    final finalText = isEmailField
        ? compacted.replaceAll(' ', '')
        : normalizeSpaces(compacted);

    return ProcessedText(mappedText: mapped, finalText: finalText);
  }

  static String process({
    required String rawText,
    required bool isPassword,
    required bool isEmailField,
  }) {
    final processed = processWithSteps(
      rawText: rawText,
      isPassword: isPassword,
      isEmailField: isEmailField,
    );
    return processed.finalText;
  }

  static _LetterParseResult? _parseLetterMode({
    required String rawText,
    required bool preserveCase,
    required bool isEmailField,
  }) {
    if (rawText.trim().isEmpty) return null;

    var cleaned = rawText.toLowerCase();
    for (final symbol in const ['@', '.', '_', '-', '+']) {
      cleaned = cleaned.replaceAll(symbol, ' $symbol ');
    }
    cleaned = cleaned.replaceAll(',', ' ');
    cleaned = cleaned.replaceAll(';', ' ');
    cleaned = cleaned.replaceAll(':', ' ');
    cleaned = cleaned.replaceAll('!', ' ');
    cleaned = cleaned.replaceAll('?', ' ');

    final tokens = cleaned
        .split(' ')
        .where((token) => token.trim().isNotEmpty)
        .toList();

    if (tokens.isEmpty) return null;

    final chars = <String>[];
    var i = 0;
    var foundLetterToken = false;
    var forceUpper = false;
    var forceLower = false;
    var repeatCount = 1;

    while (i < tokens.length) {
      final token = tokens[i];

      if (token == 'capital' || token == 'uppercase' || token == 'upper') {
        forceUpper = true;
        forceLower = false;
        i++;
        continue;
      }
      if (token == 'small' || token == 'lowercase' || token == 'lower') {
        forceLower = true;
        forceUpper = false;
        i++;
        continue;
      }
      if (token == 'double') {
        repeatCount = 2;
        i++;
        continue;
      }

      String? mapped;
      if (token == 'under' && i + 1 < tokens.length && tokens[i + 1] == 'score') {
        mapped = '_';
        i += 2;
      } else if (token == 'underscore') {
        mapped = '_';
        i++;
      } else if (token == 'at' || token == '@') {
        mapped = '@';
        i++;
      } else if (token == 'dot' || token == '.') {
        mapped = '.';
        i++;
      } else if (token == 'dash' || token == 'hyphen' || token == '-') {
        mapped = '-';
        i++;
      } else if (token == 'plus' || token == '+') {
        mapped = '+';
        i++;
      } else if (token == 'space') {
        mapped = ' ';
        i++;
      } else if (token == 'zero') {
        mapped = '0';
        i++;
      } else if (token == 'one') {
        mapped = '1';
        i++;
      } else if (token == 'two') {
        mapped = '2';
        i++;
      } else if (token == 'three') {
        mapped = '3';
        i++;
      } else if (token == 'four') {
        mapped = '4';
        i++;
      } else if (token == 'five') {
        mapped = '5';
        i++;
      } else if (token == 'six') {
        mapped = '6';
        i++;
      } else if (token == 'seven') {
        mapped = '7';
        i++;
      } else if (token == 'eight') {
        mapped = '8';
        i++;
      } else if (token == 'nine') {
        mapped = '9';
        i++;
      } else if (token.length == 1 && _isLetter(token)) {
        mapped = token;
        foundLetterToken = true;
        i++;
      } else if (token.length == 1 && _isDigit(token)) {
        mapped = token;
        foundLetterToken = true;
        i++;
      } else {
        return null;
      }

      if (mapped != null && mapped.length == 1 && _isLetter(mapped)) {
        if (preserveCase) {
          if (forceUpper) {
            mapped = mapped.toUpperCase();
          } else if (forceLower) {
            mapped = mapped.toLowerCase();
          }
        }
      }

      for (var r = 0; r < repeatCount; r++) {
        chars.add(mapped ?? '');
      }
      repeatCount = 1;
      forceUpper = false;
      forceLower = false;
    }

    if (!foundLetterToken) return null;

    var finalText = chars.join();
    if (isEmailField) {
      finalText = finalText.replaceAll(' ', '').toLowerCase();
    }

    return _LetterParseResult(tokens: tokens, parsedChars: chars, finalText: finalText);
  }

  static bool _isLetter(String value) {
    if (value.isEmpty) return false;
    final code = value.codeUnitAt(0);
    return code >= 97 && code <= 122;
  }

  static bool _isDigit(String value) {
    if (value.isEmpty) return false;
    final code = value.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }
}

class _LetterParseResult {
  final List<String> tokens;
  final List<String> parsedChars;
  final String finalText;

  const _LetterParseResult({
    required this.tokens,
    required this.parsedChars,
    required this.finalText,
  });
}
