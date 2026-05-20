class ScannedPdf {
  final String filePath;
  final String fileName;
  final int lastModified;
  final int fileSize;

  ScannedPdf({
    required this.filePath,
    required this.fileName,
    required this.lastModified,
    required this.fileSize,
  });
}

