import 'package:dio/dio.dart';

class ChatSummary {
  final String id;
  final String title;
  final String createdAt;

  const ChatSummary({
    required this.id,
    required this.title,
    required this.createdAt,
  });

  factory ChatSummary.fromJson(Map<String, dynamic> json) {
    final rawId = json['chatId'] ?? json['id'] ?? '';
    final rawTitle = json['title'] ?? '';
    final rawCreatedAt = json['createdAt'] ?? '';
    return ChatSummary(
      id: rawId.toString(),
      title: rawTitle.toString(),
      createdAt: rawCreatedAt.toString(),
    );
  }
}

class ChatAudioReference {
  final String rawPath;
  final String messageId;

  const ChatAudioReference({
    required this.rawPath,
    required this.messageId,
  });

  factory ChatAudioReference.fromRaw(String rawPath) {
    final trimmed = _sanitizeRawPath(rawPath);
    final messageId = _extractMessageId(trimmed);
    return ChatAudioReference(rawPath: trimmed, messageId: messageId);
  }

  static String _sanitizeRawPath(String rawPath) {
    return rawPath.trim().replaceAll(RegExp(r'[{}]'), '');
  }

  static String _extractMessageId(String path) {
    final queryIndex = path.indexOf('messageId=');
    if (queryIndex >= 0) {
      final start = queryIndex + 'messageId='.length;
      final end = path.indexOf('&', start);
      return (end >= 0 ? path.substring(start, end) : path.substring(start))
          .trim();
    }
    final normalized = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final withoutQuery = normalized.split('?').first;
    final segments = withoutQuery.split('/');
    final last = segments.isNotEmpty ? segments.last : withoutQuery;
    final cleaned = last.replaceAll(RegExp(r'[{}]'), '');
    final dotIndex = cleaned.lastIndexOf('.');
    final withoutExtension = dotIndex > 0 ? cleaned.substring(0, dotIndex) : cleaned;
    return withoutExtension.isNotEmpty ? withoutExtension : cleaned;
  }
}

class ChatApiService {
  final Dio _dio;

  static const String _baseUrl = 'http://192.168.1.94:5000';
  static const String _getAllChatsPath = '/api/Chat/GetAllChats';
  static const String _getChatAudioPath = '/api/Chat/GetAudioUrls/';
  static const String _getAudioStreamPath = '/api/Audio/GetAudio/';

  ChatApiService({Dio? dio}) : _dio = dio ?? Dio();

  String get _getAllChatsUrl => '$_baseUrl$_getAllChatsPath';
  String chatAudioUrl(String chatId) => '$_baseUrl$_getChatAudioPath$chatId';
  String audioStreamUrl(String messageId) =>
      '$_baseUrl$_getAudioStreamPath$messageId';

  String resolveAudioStreamUrl(ChatAudioReference reference) {
    final raw = reference.rawPath.replaceAll(RegExp(r'[{}]'), '');
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    if (raw.startsWith('/')) {
      return '$_baseUrl$raw';
    }
    if (raw.startsWith('api/')) {
      return '$_baseUrl/$raw';
    }
    return audioStreamUrl(reference.messageId);
  }

  Future<List<ChatSummary>> fetchAllChats({required String authToken}) async {
    print('GET CHATS -> start');

    final response = await _dio.get(
      _getAllChatsUrl,
      options: Options(
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    print('GET CHATS STATUS -> ${response.statusCode}');

    if (response.statusCode != 200) {
      print('GET CHATS ERROR -> ${response.data}');
      return [];
    }

    final data = response.data;
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(ChatSummary.fromJson)
          .toList();
    }

    return [];
  }

  Future<List<ChatAudioReference>> fetchChatAudioReferences({
    required String authToken,
    required String chatId,
  }) async {
    print('GET CHAT AUDIO -> start');

    final response = await _dio.get(
      chatAudioUrl(chatId),
      options: Options(
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    print('GET CHAT AUDIO STATUS -> ${response.statusCode}');

    if (response.statusCode != 200) {
      print('GET CHAT AUDIO ERROR -> ${response.data}');
      return [];
    }

    final data = response.data;
    if (data is Map<String, dynamic>) {
      final rawList = data['audioPaths'];
      if (rawList is List) {
        return rawList
            .map((item) => item?.toString() ?? '')
            .where((value) => value.isNotEmpty)
            .map(ChatAudioReference.fromRaw)
            .toList();
      }
    }

    return [];
  }
}
