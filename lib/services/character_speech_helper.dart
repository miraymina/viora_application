import 'package:flutter/material.dart';

class CharacterSpeechHelper {
  String? characterForLongPress(TextEditingController controller) {
    final text = controller.text;
    if (text.isEmpty) return null;

    var cursor = controller.selection.baseOffset;
    if (cursor <= 0) {
      cursor = text.length;
    }
    if (cursor > text.length) {
      cursor = text.length;
    }
    if (cursor == 0) return null;

    return text[cursor - 1];
  }

  String describeCharacter(String character) {
    if (character == ' ') return 'space';
    if (character == '@') return 'at';
    if (character == '.') return 'dot';
    if (character == '_') return 'underscore';
    if (character == '-') return 'dash';
    if (character == '+') return 'plus';
    return character;
  }
}

