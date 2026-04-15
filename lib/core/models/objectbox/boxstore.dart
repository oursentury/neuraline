import 'package:neuraline/objectbox.g.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ObjectBoxStore {
  late final Store store;

  ObjectBoxStore._create(this.store);

  /// Standard initialization for the app startup
  static Future<ObjectBoxStore> init() async {
    final docsDir = await getApplicationDocumentsDirectory();
    // Store data in a sub-folder for cleanliness
    final store = openStore(directory: p.join(docsDir.path, "neuraline_database"));
    return ObjectBoxStore._create(store);
  }
}
