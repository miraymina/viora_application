import 'dart:io';

import 'package:dio/dio.dart';
import 'package:viora/data/models/embedding_response.dart';
import 'package:viora/services/logging.dart';

class EmbeddingApiService {
  EmbeddingApiService(this._dio) {
    _dio.options = _dio.options.copyWith(
      connectTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(minutes: 2),
      receiveTimeout: const Duration(minutes: 2),
      headers: <String, dynamic>{
        'Accept': 'application/json',
      },
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          AppLogger.log('PDF_SYNC', 'HTTP ${options.method} ${options.uri}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          AppLogger.log('PDF_SYNC', 'HTTP ${response.statusCode} ${response.realUri}');
          handler.next(response);
        },
        onError: (error, handler) {
          AppLogger.error('PDF_SYNC', 'HTTP error ${error.response?.statusCode ?? 'no-status'}', error: error);
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;

  static const String _endpoint =
      'https://8000-01kp5wfqkr31z35ytgdv2waqcr.cloudspaces.litng.ai/embed';

  Future<EmbeddingResponse> uploadFiles(List<File> files) async {
    AppLogger.log('PDF_SYNC', 'Preparing upload for ${files.length} files');

    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final formData = FormData();
        for (final file in files) {
          formData.files.add(
            MapEntry(
              'files',
              await MultipartFile.fromFile(
                file.path,
                filename: file.uri.pathSegments.isNotEmpty ? file.uri.pathSegments.last : 'file.pdf',
              ),
            ),
          );
        }

        AppLogger.log('PDF_SYNC', 'Upload attempt $attempt');
        final response = await _dio.post(
          _endpoint,
          data: formData,
          options: Options(
            method: 'POST',
            contentType: 'multipart/form-data',
            sendTimeout: const Duration(minutes:4 ),
            receiveTimeout: const Duration(minutes: 4),
          ),
        );
        AppLogger.log('PDF_SYNC', 'Upload response status: ${response.statusCode}');
        if (response.data is! Map<String, dynamic>) {
          throw StateError('Unexpected response format');
        }
        return EmbeddingResponse.fromJson(response.data as Map<String, dynamic>);
      } on DioException catch (error, stackTrace) {
        AppLogger.error('PDF_SYNC', 'Network error during upload', error: error, stackTrace: stackTrace);
        if (attempt == 3) rethrow;
      } catch (error, stackTrace) {
        AppLogger.error('PDF_SYNC', 'Unexpected upload error', error: error, stackTrace: stackTrace);
        if (attempt == 3) rethrow;
      }

      await Future<void>.delayed(Duration(seconds: 2 * attempt));
    }

    throw StateError('Upload failed after retries');
  }
}

