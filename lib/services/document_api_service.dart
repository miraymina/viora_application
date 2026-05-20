import 'dart:io';

import 'package:dio/dio.dart';

class DocumentApiService {
  final Dio _dio;

  static const String _baseUrl = 'http://192.168.1.94:5000';
  static const String _uploadPath = '/api/Document/upload-file';

  DocumentApiService({Dio? dio}) : _dio = dio ?? Dio();

  String get _uploadUrl => '$_baseUrl$_uploadPath';

  Future<int?> uploadDocument({
    required String filePath,
    String? authToken,
  }) async {
    print('UPLOAD START -> $filePath');
    print('REQUEST -> multipart upload');

    if ((authToken ?? '').isEmpty) {
      print('UPLOAD WARNING -> missing auth token');
    }

    try {
      final fileName = filePath.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          filePath,
          filename: fileName,
        ),
      });

      final headers = <String, dynamic>{
        'Accept': '*/*',
      };
      if ((authToken ?? '').isNotEmpty) {
        headers['Authorization'] = 'Bearer $authToken';
      }

      final response = await _dio.post(
        _uploadUrl,
        data: formData,
        options: Options(
          headers: headers,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      print('STATUS -> ${response.statusCode}');
      print('RESPONSE -> ${response.data}');

      if (response.statusCode == 401) {
        print('ERROR -> Unauthorized (check token)');
        return null;
      }

      if (response.statusCode == 400) {
        print('ERROR -> Invalid file');
        return null;
      }

      if (response.statusCode == 200) {
        return _parseDocumentId(response.data);
      }

      return null;
    } catch (e) {
      print('UPLOAD ERROR -> $e');
      return null;
    }
  }

  int? _parseDocumentId(dynamic data) {
    if (data == null) return null;
    if (data is int) return data;
    if (data is String) return int.tryParse(data);
    if (data is Map) {
      final raw = data['documentId'] ?? data['id'] ?? data['DocumentId'];
      if (raw is int) return raw;
      if (raw is String) return int.tryParse(raw);
    }
    return null;
  }
}

