enum IdDocumentType {
  umid('UMID', 'Unified Multi-Purpose ID'),
  prc('PRC ID', 'Professional Regulation Commission ID'),
  postal('Postal ID', 'Philippine Postal ID'),
  voters('Voter\'s ID', 'Commission on Elections Voter\'s ID'),
  tin('TIN ID', 'Bureau of Internal Revenue TIN ID');

  final String shortName;
  final String fullName;

  const IdDocumentType(this.shortName, this.fullName);

  /// Returns all display-friendly names in order
  static List<String> get displayNames =>
      IdDocumentType.values.map((t) => t.shortName).toList();
}
