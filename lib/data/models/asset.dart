class Asset {
  final String id;
  final String name;
  final double amount;
  final String note;
  final int createdAt;

  const Asset({
    required this.id,
    required this.name,
    required this.amount,
    required this.note,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
      'note': note,
      'created_at': createdAt,
    };
  }

  factory Asset.fromMap(Map<String, dynamic> map) {
    return Asset(
      id: map['id'] as String,
      name: map['name'] as String,
      amount: (map['amount'] as num).toDouble(),
      note: (map['note'] as String?) ?? '',
      createdAt: (map['created_at'] ?? map['createdAt'] ?? 0) as int,
    );
  }

  Asset copyWith({
    String? id,
    String? name,
    double? amount,
    String? note,
    int? createdAt,
  }) {
    return Asset(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
