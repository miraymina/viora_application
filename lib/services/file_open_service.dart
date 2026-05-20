import 'package:open_file/open_file.dart';

class FileOpenService {
  Future<OpenResult> openPath(String path) async {
    return OpenFile.open(path);
  }
}

