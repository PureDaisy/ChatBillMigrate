import 'bill_type.dart';

class Bill {
  final String id;
  final double amount;
  final String description;
  final String categoryId;
  final BillType type;
  final int timestamp;

  const Bill({
    required this.id,
    required this.amount,
    required this.description,
    required this.categoryId,
    required this.type,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'description': description,
      'category_id': categoryId,
      'type': type.dbValue,
      'timestamp': timestamp,
    };
  }

  factory Bill.fromMap(Map<String, dynamic> map) {
    return Bill(
      id: map['id'] as String,
      amount: (map['amount'] as num).toDouble(),
      description: map['description'] as String,
      categoryId: (map['category_id'] ?? map['categoryId'] ?? 'other') as String,
      type: BillType.fromString(map['type'] as String),
      timestamp: map['timestamp'] as int,
    );
  }

  Bill copyWith({
    String? id,
    double? amount,
    String? description,
    String? categoryId,
    BillType? type,
    int? timestamp,
  }) {
    return Bill(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
