import 'dart:convert';

/// Every block type's `config_schema`, copied from the `PATCH /v2/my/profile` request schema in
/// the OpenAPI spec (2026-12-08); `split` columns shortened to two empty `anyOf`s.
abstract final class ProfileCatalogFixtures {
  static List<Map<String, dynamic>> catalog() =>
      (jsonDecode(_catalog) as List).cast<Map<String, dynamic>>();

  static Map<String, dynamic> type(String key) =>
      catalog().firstWhere((t) => t['key'] == key);

  static const String _catalog = r'''
[
{"key":"stats_overview","version":1,"config_schema":{"type":"object","properties":{},
"additionalProperties":false}},
{"key":"activity_heatmap","version":1,"config_schema":{"type":"object","properties":{},
"additionalProperties":false}},
{"key":"library_row","version":2,"config_schema":{"type":"object",
"properties":{"state":{"type":"array","items":{"type":"string","enum":["considering",
"completed","dropped","paused","plan_to_read","reading","rereading"]}},
"state_not":{"type":"array","items":{"type":"string","enum":["considering","completed",
"dropped","paused","plan_to_read","reading","rereading"]}},"type":{"type":["array","null"],
"items":{"type":"string","enum":["manga","novel","manhwa","manhua","oel","other"],
"description":"The media type for the series."},"description":"Limit the type of series"},
"type_not":{"type":["array","null"],"items":{"type":"string","enum":["manga","novel","manhwa",
"manhua","oel","other"],"description":"The media type for the series."},
"description":"Exclude the type of series"},"list":{"type":"array","items":{"type":"string",
"pattern":"^[1-9]\\d*$"}},"list_not":{"type":"array","items":{"type":"string",
"pattern":"^[1-9]\\d*$"}},"tag_not":{"type":"array","items":{"type":"integer",
"exclusiveMinimum":0,"maximum":2147483647},"maxItems":100},"sort_by":{"type":"string",
"enum":["created_at_asc","created_at_desc","default","finish_date_asc","finish_date_desc",
"my_rating_asc","my_rating_desc","priority_asc","priority_desc","published_start_date_asc",
"published_start_date_desc","series_rating_asc","series_rating_desc","start_date_asc",
"start_date_desc","trending_30d","trending_7d","updated_at_asc","updated_at_desc"],
"default":"default"},"tag":{"type":"array","items":{"type":"integer","exclusiveMinimum":0,
"maximum":2147483647},"maxItems":100},"title":{"type":"string","maxLength":320,
"description":"Plain text, one line; left out, a title from the sort."},
"description":{"type":"string","maxLength":800,
"description":"Plain text, one line; left out, a description from the sort."},
"limit":{"type":"integer","minimum":1,"maximum":13,
"description":"Series to show; left out, the row shows 13."}},"additionalProperties":false}},
{"key":"text","version":1,"config_schema":{"type":"object",
"properties":{"title":{"type":"string","maxLength":320,"description":"Plain text, one line."},
"body":{"type":"string","maxLength":4000,"pattern":"\\S",
"description":"Markdown, the same as the bio. Stored as sent, indentation included."}},
"required":["title","body"],"additionalProperties":false}},
{"key":"stack","version":1,"config_schema":{"type":"object",
"properties":{"stack_id":{"type":["integer","null"],"exclusiveMinimum":0,"maximum":2147483647,
"description":"One of your own stacks; `null` until one is chosen, which visitors never see."},
"layout":{"type":"string","enum":["row","grid"],
"description":"`row` scrolls sideways, `grid` wraps onto more rows."},
"numbered":{"type":"boolean","default":true,
"description":"Show each series with its rank in the stack."},
"show_description":{"type":"boolean","default":true,
"description":"Show the stack's description under the title."},"title":{"type":"string",
"maxLength":320,"description":"Plain text, one line; left out, the stack's title."}},
"required":["stack_id","layout"],"additionalProperties":false}},
{"key":"activity_feed","version":1,"config_schema":{"type":"object",
"properties":{"layout":{"type":"string","enum":["list","rail"],"default":"list",
"description":"`list` is cards, two columns when there is room; `rail` is a row of covers."},
"limit":{"type":"integer","minimum":1,"maximum":20,
"description":"Cards to show; left out, 16."},"title":{"type":"string","maxLength":320,
"description":"Plain text, one line; left out, \"Recent activity\"."}},
"additionalProperties":false}},
{"key":"split","version":1,"config_schema":{"type":"object",
"properties":{"columns":{"type":"array","prefixItems":[{"anyOf":[]},{"anyOf":[]}],
"description":"Left, then right; stacked when the page column is narrower than about 92rem."}},
"required":["columns"],"additionalProperties":false}}
]
''';
}
