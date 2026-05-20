import 'package:objectbox/objectbox.dart';
import 'package:viora/objectbox.g.dart';

Future<Store> openObjectBoxStore(String directory) {
  return openStore(directory: directory);
}

