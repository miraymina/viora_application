import 'dart:convert';

import 'package:viora/data/models/embedding_response.dart';
import 'package:viora/objectbox/entities.dart';

class EmbeddingValidationResult {
  final bool isValid;
  final String? reason;
  final int vectorLength;

  const EmbeddingValidationResult({
    required this.isValid,
    this.reason,
    this.vectorLength = 0,
  });
}

class EmbeddingValidator {
  static EmbeddingValidationResult validateEmbedded(EmbeddedPdfFile record) {
    if (!record.hasEmbedding || record.pooledEmbeddingJson.isEmpty) {
      return const EmbeddingValidationResult(isValid: false, reason: 'missing-embedding');
    }
    if (record.chunkCount <= 0) {
      return const EmbeddingValidationResult(isValid: false, reason: 'invalid-chunk-count');
    }
    if (record.embeddingDimension <= 0) {
      return const EmbeddingValidationResult(isValid: false, reason: 'invalid-dimension');
    }
    try {
      final decoded = jsonDecode(record.pooledEmbeddingJson);
      if (decoded is! List) {
        return const EmbeddingValidationResult(isValid: false, reason: 'invalid-json');
      }
      if (decoded.isEmpty) {
        return const EmbeddingValidationResult(isValid: false, reason: 'empty-embedding');
      }
      final length = decoded.length;
      if (length != record.embeddingDimension) {
        return EmbeddingValidationResult(
          isValid: false,
          reason: 'dimension-mismatch',
          vectorLength: length,
        );
      }
      return EmbeddingValidationResult(isValid: true, vectorLength: length);
    } catch (_) {
      return const EmbeddingValidationResult(isValid: false, reason: 'invalid-json');
    }
  }

  static EmbeddingValidationResult validatePayload(
    EmbeddedFilePayload payload,
    int embeddingDim,
  ) {
    if (payload.pooledEmbedding.isEmpty) {
      return const EmbeddingValidationResult(isValid: false, reason: 'empty-embedding');
    }
    if (payload.chunkCount <= 0) {
      return const EmbeddingValidationResult(isValid: false, reason: 'invalid-chunk-count');
    }
    if (embeddingDim <= 0) {
      return const EmbeddingValidationResult(isValid: false, reason: 'invalid-dimension');
    }
    if (payload.pooledEmbedding.length != embeddingDim) {
      return EmbeddingValidationResult(
        isValid: false,
        reason: 'dimension-mismatch',
        vectorLength: payload.pooledEmbedding.length,
      );
    }
    return EmbeddingValidationResult(
      isValid: true,
      vectorLength: payload.pooledEmbedding.length,
    );
  }
}

