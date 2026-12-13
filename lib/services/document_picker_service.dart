import 'dart:io';
import 'package:image_picker/image_picker.dart';

class DocumentPickerService {
  DocumentPickerService._();
  static final DocumentPickerService instance = DocumentPickerService._();

  final ImagePicker _picker = ImagePicker();

  /// Opens the device gallery and returns the selected file.
  /// Returns null if the user cancelled or permission was denied.
  Future<File?> pickFromGallery() async {
    try {
      final xFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (xFile == null) return null;
      return File(xFile.path);
    } catch (_) {
      return null;
    }
  }
}
