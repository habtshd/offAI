import 'dart:io';

import 'model_catalog.dart';

/// Stores the model catalogue as JSON in an app-private file.
///
/// The caller supplies the location so platform-specific directory selection
/// stays outside this class.
class FileModelCatalogStore {
  const FileModelCatalogStore({required this.filePath});

  final String filePath;

  Future<ModelCatalog> load() async {
    final file = File(filePath);
    if (!await file.exists()) return ModelCatalog();
    return ModelCatalog.fromJsonString(await file.readAsString());
  }

  Future<void> save(ModelCatalog catalog) async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(catalog.toJsonString(), flush: true);
    try {
      await temporary.rename(file.path);
    } on FileSystemException {
      if (await file.exists()) await file.delete();
      await temporary.rename(file.path);
    }
  }

  Future<void> clear() async {
    final file = File(filePath);
    if (await file.exists()) await file.delete();
  }
}
