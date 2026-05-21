import 'bill_type.dart';

class ParsedBillResult {
  final double amount;
  final String categoryId;
  final String description;
  final BillType type;

  const ParsedBillResult({
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.type,
  });
}
