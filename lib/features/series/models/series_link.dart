import 'package:mangabaka_app/core/utils/json_utils.dart';

class SeriesLink {
  final String id;
  final String url;
  final String name;
  final String nameDisplay;
  final String type;
  final String? language;

  SeriesLink({
    required this.id,
    required this.url,
    required this.name,
    required this.nameDisplay,
    required this.type,
    this.language,
  });

  factory SeriesLink.fromJson(Map<String, dynamic> json) {
    return SeriesLink(
      id: JsonUtils.stringOr(json['id']),
      url: JsonUtils.stringOr(json['url']),
      name: JsonUtils.stringOr(json['name']),
      nameDisplay: JsonUtils.stringOr(json['name_display']),
      type: JsonUtils.stringOr(json['type']),
      language: json['language']?.toString(),
    );
  }
}
