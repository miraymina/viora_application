class EmbeddingResponse {
  final int embeddingDim;
  final List<EmbeddedFilePayload> files;

  EmbeddingResponse({
    required this.embeddingDim,
    required this.files,
  });

  factory EmbeddingResponse.fromJson(Map<String, dynamic> json) {
    final filesJson = (json['files'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return EmbeddingResponse(
      embeddingDim: (json['embedding_dim'] as num?)?.toInt() ?? 0,
      files: filesJson.map(EmbeddedFilePayload.fromJson).toList(),
    );
  }
}

class EmbeddedFilePayload {
  final String filename;
  final String extension;
  final int chunkCount;
  final List<double> pooledEmbedding;
  final String? warning;

  EmbeddedFilePayload({
    required this.filename,
    required this.extension,
    required this.chunkCount,
    required this.pooledEmbedding,
    required this.warning,
  });

  factory EmbeddedFilePayload.fromJson(Map<String, dynamic> json) {
    final pooled = (json['pooled_embedding'] as List<dynamic>? ?? const [])
        .map((value) => (value as num).toDouble())
        .toList();
    return EmbeddedFilePayload(
      filename: (json['filename'] as String?) ?? '',
      extension: (json['extension'] as String?) ?? '',
      chunkCount: (json['chunk_count'] as num?)?.toInt() ?? 0,
      pooledEmbedding: pooled,
      warning: json['warning'] as String?,
    );
  }
}

