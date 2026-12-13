import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import '../models/professional_document.dart';

class DocumentPickResult {
  final List<ProfessionalDocument> documents;
  final String? errorMessage;
  final bool cancelled;

  const DocumentPickResult({
    this.documents = const [],
    this.errorMessage,
    this.cancelled = false,
  });
}

abstract class ProfessionalDocumentPicker {
  Future<DocumentPickResult> pickCertifications();
  Future<DocumentPickResult> pickSupportingDocuments();
}

class DeviceProfessionalDocumentPicker implements ProfessionalDocumentPicker {
  static const Set<String> certificationExtensions = {
    'pdf',
    'doc',
    'docx',
  };

  static const Set<String> supportingExtensions = {
    'pdf',
    'doc',
    'docx',
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  const DeviceProfessionalDocumentPicker();

  @override
  Future<DocumentPickResult> pickCertifications() {
    return _pickWithAllowedExtensions(
      allowedExtensions: certificationExtensions.toList(),
      unsupportedMessage:
          'Unsupported file format. Please choose a PDF or document file (.pdf, .doc, .docx).',
    );
  }

  @override
  Future<DocumentPickResult> pickSupportingDocuments() {
    return _pickWithAllowedExtensions(
      allowedExtensions: supportingExtensions.toList(),
      unsupportedMessage:
          'Unsupported file format. Please choose a PDF, document, or image file (.pdf, .doc, .docx, .jpg, .png).',
    );
  }

  Future<DocumentPickResult> _pickWithAllowedExtensions({
    required List<String> allowedExtensions,
    required String unsupportedMessage,
  }) async {
    try {
      final pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );

      if (pickedFiles.isEmpty) {
        return const DocumentPickResult(cancelled: true);
      }

      final validDocs = <ProfessionalDocument>[];
      var hadUnsupported = false;

      for (final file in pickedFiles) {
        final ext = _resolveExtension(file);
        if (ext == null || !allowedExtensions.contains(ext)) {
          hadUnsupported = true;
          continue;
        }

        int? sizeBytes;
        try {
          sizeBytes = file.lengthSync() ?? await file.length();
        } catch (_) {
          sizeBytes = null;
        }

        validDocs.add(
          ProfessionalDocument(
            name: file.name,
            path: file.path,
            sizeBytes: sizeBytes,
            extension: ext,
          ),
        );
      }

      if (validDocs.isEmpty && hadUnsupported) {
        return DocumentPickResult(errorMessage: unsupportedMessage);
      }

      return DocumentPickResult(
        documents: validDocs,
        errorMessage: hadUnsupported ? unsupportedMessage : null,
      );
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('permission') || code.contains('denied')) {
        return const DocumentPickResult(
          errorMessage:
              'Storage permission was denied. Please allow file access in your device settings.',
        );
      }
      return const DocumentPickResult(
        errorMessage: 'Unable to open device documents. Please try again.',
      );
    } catch (_) {
      return const DocumentPickResult(
        errorMessage: 'Unable to read the selected file. Please try again.',
      );
    }
  }

  static String? _resolveExtension(PlatformFile file) {
    final direct = file.extension?.trim().toLowerCase();
    if (direct != null && direct.isNotEmpty) return direct;
    final name = file.name;
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < name.length - 1) {
      return name.substring(dotIndex + 1).toLowerCase();
    }
    return null;
  }
}
