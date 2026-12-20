enum BlockRuleType {
  keyword,
  tag,
  author,
}

extension BlockRuleTypeX on BlockRuleType {
  String get label {
    switch (this) {
      case BlockRuleType.keyword:
        return '关键词';
      case BlockRuleType.tag:
        return '标签';
      case BlockRuleType.author:
        return '作者';
    }
  }
}

class BlockRule {
  const BlockRule({
    required this.id,
    required this.type,
    required this.value,
    required this.createdAt,
  });

  final String id;
  final BlockRuleType type;
  final String value;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'type': type.name,
        'value': value,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory BlockRule.fromMap(Map<String, dynamic> map) {
    final typeName = map['type']?.toString() ?? 'keyword';
    final parsedType = BlockRuleType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => BlockRuleType.keyword,
    );
    return BlockRule(
      id: map['id']?.toString() ?? '',
      type: parsedType,
      value: map['value']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}
