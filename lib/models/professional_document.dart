class ProfessionalDocument {
  final String? id;
  final String name;
  final String? path;
  final String? storagePath;
  final String? mimeType;
  final int? sizeBytes;
  final String? extension;

  const ProfessionalDocument({
    this.id,
    required this.name,
    this.path,
    this.storagePath,
    this.mimeType,
    this.sizeBytes,
    this.extension,
  });

  ProfessionalDocument copyWith({
    String? id,
    String? name,
    String? path,
    String? storagePath,
    String? mimeType,
    int? sizeBytes,
    String? extension,
  }) {
    return ProfessionalDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      storagePath: storagePath ?? this.storagePath,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      extension: extension ?? this.extension,
    );
  }

  String get formattedSize {
    final bytes = sizeBytes;
    if (bytes == null || bytes < 0) return 'File attached';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }

  String get displayExtension {
    final ext = extension?.trim();
    if (ext != null && ext.isNotEmpty) return ext.toUpperCase();
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < name.length - 1) {
      return name.substring(dotIndex + 1).toUpperCase();
    }
    return 'DOCUMENT';
  }

  bool get isImage {
    const imageExts = {'JPG', 'JPEG', 'PNG', 'WEBP', 'HEIC'};
    return imageExts.contains(displayExtension);
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'path': path,
      if (storagePath != null) 'storagePath': storagePath,
      if (mimeType != null) 'mimeType': mimeType,
      'sizeBytes': sizeBytes,
      'extension': extension,
    };
  }

  factory ProfessionalDocument.fromJson(Map<String, dynamic> json) {
    return ProfessionalDocument(
      id: json['id'] as String?,
      name: json['name'] as String? ?? 'Document',
      path: json['path'] as String?,
      storagePath: json['storagePath'] as String?,
      mimeType: json['mimeType'] as String?,
      sizeBytes: json['sizeBytes'] as int?,
      extension: json['extension'] as String?,
    );
  }
}
