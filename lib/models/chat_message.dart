import 'package:flutter/foundation.dart';

enum ChatSender { user, assistant }

@immutable
class ChatMessage {
  final String localId;
  final String? messageId;
  final ChatSender sender;
  final String text;
  final bool isAudio;
  final String? audioUrl;
  final Duration? audioDuration;
  final String? localCachedPath;
  final double playbackSpeed;
  final Duration currentPosition;
  final bool isPlaying;
  final bool isLoading;
  final bool hasError;
  final DateTime? createdAt;
  final bool isFileUpload;
  final String? fileName;
  final String? filePath;
  final List<double>? embedding;

  const ChatMessage({
    required this.localId,
    required this.sender,
    required this.text,
    this.messageId,
    this.isAudio = false,
    this.audioUrl,
    this.audioDuration,
    this.localCachedPath,
    this.playbackSpeed = 1.0,
    this.currentPosition = Duration.zero,
    this.isPlaying = false,
    this.isLoading = false,
    this.hasError = false,
    this.createdAt,
    this.isFileUpload = false,
    this.fileName,
    this.filePath,
    this.embedding,
  });

  ChatMessage copyWith({
    String? localId,
    String? messageId,
    ChatSender? sender,
    String? text,
    bool? isAudio,
    String? audioUrl,
    Duration? audioDuration,
    String? localCachedPath,
    double? playbackSpeed,
    Duration? currentPosition,
    bool? isPlaying,
    bool? isLoading,
    bool? hasError,
    DateTime? createdAt,
    bool? isFileUpload,
    String? fileName,
    String? filePath,
    List<double>? embedding,
  }) {
    return ChatMessage(
      localId: localId ?? this.localId,
      messageId: messageId ?? this.messageId,
      sender: sender ?? this.sender,
      text: text ?? this.text,
      isAudio: isAudio ?? this.isAudio,
      audioUrl: audioUrl ?? this.audioUrl,
      audioDuration: audioDuration ?? this.audioDuration,
      localCachedPath: localCachedPath ?? this.localCachedPath,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      currentPosition: currentPosition ?? this.currentPosition,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      hasError: hasError ?? this.hasError,
      createdAt: createdAt ?? this.createdAt,
      isFileUpload: isFileUpload ?? this.isFileUpload,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      embedding: embedding ?? this.embedding,
    );
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final senderValue = (json['sender'] ?? '').toString().toLowerCase();
    return ChatMessage(
      localId: (json['localId'] ?? json['messageId'] ?? UniqueKey().toString())
          .toString(),
      messageId: json['messageId']?.toString(),
      sender: senderValue == 'user' ? ChatSender.user : ChatSender.assistant,
      text: json['text']?.toString() ?? '',
      isAudio: json['isAudio'] == true,
      audioUrl: json['audioUrl']?.toString(),
      audioDuration: _parseDuration(json['audioDuration']),
      localCachedPath: json['localCachedPath']?.toString(),
      playbackSpeed: _parseDouble(json['playbackSpeed']) ?? 1.0,
      currentPosition: _parseDuration(json['currentPosition']) ?? Duration.zero,
      isPlaying: json['isPlaying'] == true,
      isLoading: json['isLoading'] == true,
      hasError: json['hasError'] == true,
      createdAt: _parseDateTime(json['createdAt']),
      isFileUpload: json['isFileUpload'] == true,
      fileName: json['fileName']?.toString(),
      filePath: json['filePath']?.toString(),
      embedding: _parseEmbedding(json['embedding']),
    );
  }

  static List<double>? _parseEmbedding(dynamic value) {
    if (value is List) {
      return value.map((e) => _parseDouble(e) ?? 0.0).toList();
    }
    return null;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static Duration? _parseDuration(dynamic value) {
    if (value == null) return null;
    if (value is Duration) return value;
    if (value is int) return Duration(milliseconds: value);
    if (value is num) return Duration(milliseconds: value.toInt());
    return null;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }
}

