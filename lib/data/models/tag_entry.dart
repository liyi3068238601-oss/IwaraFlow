class TagEntry {
  const TagEntry({
    required this.id,
    this.type = 'general',
    this.sensitive = false,
    this.zhCn = '',
    this.zhTw = '',
    this.group = '',
    this.subGroup = '',
    this.rank = 1,
    this.alias,
    this.hidden = false,
    this.ja = '',
    this.en = '',
  });

  final String id;
  final String type;
  final bool sensitive;
  final String zhCn;
  final String zhTw;
  final String group;
  final String subGroup;
  final int rank;
  final String? alias;
  final bool hidden;
  final String ja;
  final String en;

  String get shortLabel => zhCn.trim().isNotEmpty ? zhCn.trim() : id;

  String get displayLabel {
    final zh = zhCn.trim();
    if (zh.isNotEmpty && zh.toLowerCase() != id.toLowerCase()) {
      return '$zh ($id)';
    }
    return id;
  }

  bool get isAlias => alias != null;
  bool get isBrowsable => !hidden && !isAlias && rank >= 2;

  static final _spaces = RegExp(r'\s+');
  static final _delimiters = RegExp(r'[/()（）]');
  static final _index = Expando<List<String>>();

  static String normalize(String input) =>
      input.trim().toLowerCase().replaceAll(_spaces, '_');

  // 仅在首次检索时拆分译名，保留完整名称用于精确匹配。
  List<String> _buildIndex() {
    final terms = <String>{};
    for (final name in [id, zhCn, zhTw, ja, en]) {
      final field = normalize(name);
      if (field.isEmpty) continue;
      terms.add(field);
      for (final token in name.split(_delimiters)) {
        final term = normalize(token);
        if (term.isNotEmpty) terms.add(term);
      }
    }
    return terms.toList(growable: false);
  }

  int matchScore(String query) => scoreNormalized(normalize(query));

  int scoreNormalized(String q) {
    if (q.isEmpty) return 0;
    if (id.toLowerCase() == q) return 110;
    var best = 0;
    for (final field in _index[this] ??= _buildIndex()) {
      if (field == q) return 100;
      if (field.startsWith(q)) {
        best = 85;
      } else if (best < 80 && field.contains('_$q')) {
        best = field.endsWith('_$q') ? 85 : 80;
      } else if (best < 60 && field.contains(q)) {
        best = 60;
      }
    }
    return best;
  }

  bool matchesQuery(String query) => matchScore(query) > 0;
}
