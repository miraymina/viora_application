import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:docx_to_text/docx_to_text.dart';
import 'package:viora/components/applocal.dart';

class OriginalFileScreen extends StatefulWidget {
  final PlatformFile? file;

  const OriginalFileScreen({super.key, this.file});

  @override
  State<OriginalFileScreen> createState() => _OriginalFileScreenState();
}

class _OriginalFileScreenState extends State<OriginalFileScreen> {
  String? docxText;

  bool _isPdf(String name) => name.toLowerCase().endsWith('.pdf');
  bool _isTxt(String name) => name.toLowerCase().endsWith('.txt');
  bool _isDocx(String name) =>
      name.toLowerCase().endsWith('.doc') ||
          name.toLowerCase().endsWith('.docx');

  @override
  void initState() {
    super.initState();
    _loadDocxText();
  }

  Future<void> _loadDocxText() async {
    final file = widget.file;
    if (file != null && _isDocx(file.name)) {
      try {
        final Uint8List bytes = await File(file.path!).readAsBytes();
        final String text = docxToText(bytes);
        setState(() => docxText = text);
      } catch (e) {
        setState(() => docxText = getLang(context, "unsupported_file"));
      }
    }
  }

  Widget _buildFileContent() {
    final file = widget.file;
    if (file == null || file.path == null) {
      return Center(
        child: Text(
          getLang(context, "no_file_selected"),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      );
    }

    final name = file.name;

    if (_isPdf(name)) {
      return SfPdfViewer.file(File(file.path!));
    } else if (_isTxt(name)) {
      final content = File(file.path!).readAsStringSync();
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          content,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.black, // ensure text is black
          ),
        ),
      );
    } else if (_isDocx(name)) {
      if (docxText == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          docxText!,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
      );
    } else {
      return Center(
        child: Text(
          getLang(context, "unsupported_file"),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // <- this makes background white
      appBar: AppBar(
        backgroundColor: Colors.white, // AppBar white
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black), // back button black
        title: Text(
          getLang(context, "file"),
          style: const TextStyle(color: Colors.black),
        ),
      ),
      body: SafeArea(
        child: _buildFileContent(),
      ),
    );
  }
}

/*import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:docx_to_text/docx_to_text.dart';
import 'package:viora/components/applocal.dart';

class OriginalFileScreen extends StatefulWidget {
  final PlatformFile? file;

  const OriginalFileScreen({super.key, this.file});

  @override
  State<OriginalFileScreen> createState() => _OriginalFileScreenState();
}

class _OriginalFileScreenState extends State<OriginalFileScreen> {
  String? docxText;

  bool _isPdf(String name) => name.toLowerCase().endsWith('.pdf');
  bool _isTxt(String name) => name.toLowerCase().endsWith('.txt');
  bool _isDocx(String name) =>
      name.toLowerCase().endsWith('.doc') ||
          name.toLowerCase().endsWith('.docx');

  @override
  void initState() {
    super.initState();
    _loadDocxText();
  }

  Future<void> _loadDocxText() async {
    final file = widget.file;
    if (file != null && _isDocx(file.name)) {
      try {
        final Uint8List bytes = await File(file.path!).readAsBytes();
        final String text = docxToText(bytes);
        setState(() => docxText = text);
      } catch (e) {
        setState(() => docxText = getLang(context, "unsupported_file"));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    if (file == null || file.path == null) {
      return Center(
        child: Text(
          getLang(context, "no_file_selected"),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      );
    }

    final name = file.name;

    if (_isPdf(name)) {
      return SfPdfViewer.file(File(file.path!));
    } else if (_isTxt(name)) {
      final content = File(file.path!).readAsStringSync();
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          content,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      );
    } else if (_isDocx(name)) {
      if (docxText == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          docxText!,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      );
    } else {
      return Center(
        child: Text(
          getLang(context, "unsupported_file"),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      );
    }
  }
}
*/