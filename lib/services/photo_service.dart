import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Captures evidence photos and keeps a copy in the app's private documents
/// folder so they survive the picker's temporary-file cleanup.
///
/// Live: upload each file to Firebase Storage under
/// `workforce-private/{companyId}/…` and store the object path instead.
class PhotoService {
  PhotoService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<String?> pick(ImageSource source) async {
    final file = await _picker.pickImage(source: source, maxWidth: 2048, imageQuality: 82);
    if (file == null) return null;
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/evidence');
    await dir.create(recursive: true);
    final ext = file.path.contains('.') ? file.path.substring(file.path.lastIndexOf('.')) : '.jpg';
    final target = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(file.path).copy(target);
    return target;
  }
}
