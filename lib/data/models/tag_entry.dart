class TagEntry {
  const TagEntry({
    required this.id,
    this.type = 'general',
    this.sensitive = false,
    this.zhCn = '',
    this.ja = '',
    this.en = '',
  });

  final String id;
  final String type;
  final bool sensitive;
  final String zhCn;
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

  /// 计算模糊匹配得分（越高越靠前，0 表示不匹配）。
  int matchScore(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return 0;

    final fields = <String>[
      id.toLowerCase(),
      zhCn.toLowerCase(),
      ja.toLowerCase(),
      en.toLowerCase(),
    ];

    var best = 0;
    for (var i = 0; i < fields.length; i++) {
      final f = fields[i];
      if (f.isEmpty) continue;
      if (f == q) {
        best = best < 100 ? 100 : best;
      } else if (f.startsWith(q)) {
        final score = i == 1 ? 85 : 80;
        if (score > best) best = score;
      } else if (f.contains(q)) {
        final score = i == 1 ? 60 : 50;
        if (score > best) best = score;
      }
    }
    return best;
  }

  bool matchesQuery(String query) => matchScore(query) > 0;
}
