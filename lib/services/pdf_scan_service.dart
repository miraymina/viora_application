import 'dart:async';
import 'dart:io';

import 'package:external_path/external_path.dart';
import 'package:path/path.dart' as p;
import 'package:viora/data/models/scanned_pdf.dart';
import 'package:viora/services/logging.dart';

class PdfScanService {
  PdfScanService._();

  static final PdfScanService instance = PdfScanService._();

  Future<List<String>> resolveScanRoots() async {
    final roots = <String>{};
    try {
      final externalDirs = await ExternalPath.getExternalStorageDirectories();
      if (externalDirs != null && externalDirs.isNotEmpty) {
        roots.addAll(externalDirs);
      }
    } catch (error, stackTrace) {
      AppLogger.error('PDF_SCAN', 'Failed to resolve external storage dirs', error: error, stackTrace: stackTrace);
    }

    try {
      final downloads = await ExternalPath.getExternalStoragePublicDirectory(
        'Download',
      );
      roots.add(downloads);
    } catch (error, stackTrace) {
      AppLogger.error('PDF_SCAN', 'Failed to resolve downloads dir', error: error, stackTrace: stackTrace);
    }

    try {
      final documents = await ExternalPath.getExternalStoragePublicDirectory(
        'Documents',
      );
      roots.add(documents);
    } catch (error, stackTrace) {
      AppLogger.error('PDF_SCAN', 'Failed to resolve documents dir', error: error, stackTrace: stackTrace);
    }

    if (roots.isEmpty) {
      AppLogger.log('PDF_SCAN', 'No external storage roots resolved');
    } else {
      AppLogger.log('PDF_SCAN', 'Resolved ${roots.length} scan roots');
    }

    return roots.toList();
  }

  Stream<ScannedPdf> scanPdfFiles({required List<String> roots, int? minModified}) async* {
    AppLogger.log('PDF_SCAN', 'Starting scan for PDF files');
    for (final root in roots) {
      final directory = Directory(root);
      if (!await directory.exists()) {
        AppLogger.log('PDF_SCAN', 'Skipping missing root: $root');
        continue;
      }

      AppLogger.log('PDF_SCAN', 'Scanning root: $root');
      try {
        await for (final entity in directory.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final extension = p.extension(entity.path).toLowerCase();
          if (extension != '.pdf') continue;

          try {
            final stat = await entity.stat();
            if (minModified != null && stat.modified.millisecondsSinceEpoch <= minModified) {
              continue;
            }
            final scanned = ScannedPdf(
              filePath: entity.path,
              fileName: p.basename(entity.path),
              lastModified: stat.modified.millisecondsSinceEpoch,
              fileSize: stat.size,
            );
            AppLogger.log('PDF_SCAN', 'Found PDF: ${scanned.filePath}');
            yield scanned;
          } catch (error, stackTrace) {
            AppLogger.error('PDF_SCAN', 'Failed to stat PDF: ${entity.path}', error: error, stackTrace: stackTrace);
          }
        }
      } catch (error, stackTrace) {
        AppLogger.error('PDF_SCAN', 'Error scanning root: $root', error: error, stackTrace: stackTrace);
      }
    }
    AppLogger.log('PDF_SCAN', 'Scan complete');
  }
}
