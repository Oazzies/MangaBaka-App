class Edition {
  final String id;
  final String name;
  final String description;
  final String language;
  final String overrideText;

  const Edition({
    required this.id,
    required this.name,
    this.description = '',
    this.language = '',
    this.overrideText = '',
  });

  factory Edition.fromJson(Map<String, dynamic> json) {
    final language = json['language'];
    return Edition(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      language: language is Map ? language['language']?.toString() ?? '' : '',
      overrideText: json['override_text']?.toString() ?? '',
    );
  }
}
