import 'bill_type.dart';

class Category {
  final String id;
  final String emoji;
  final String name;
  final BillType? type;

  const Category({
    required this.id,
    required this.emoji,
    required this.name,
    this.type,
  });

  static const List<Category> all = [
    Category(id: 'food', emoji: '\u{1F35C}', name: '餐饮', type: BillType.expense),
    Category(id: 'transport', emoji: '\u{1F697}', name: '交通', type: BillType.expense),
    Category(id: 'shopping', emoji: '\u{1F6D2}', name: '购物', type: BillType.expense),
    Category(id: 'entertainment', emoji: '\u{1F3AE}', name: '娱乐', type: BillType.expense),
    Category(id: 'medical', emoji: '\u{1F3E5}', name: '医疗', type: BillType.expense),
    Category(id: 'bill', emoji: '\u{1F4C4}', name: '账单', type: BillType.expense),
    Category(id: 'salary', emoji: '\u{1F4B0}', name: '工资', type: BillType.income),
    Category(id: 'asset', emoji: '\u{1F3E6}', name: '资产', type: BillType.income),
    Category(id: 'other', emoji: '\u{1F4E6}', name: '其他', type: BillType.expense),
  ];

  static Category? findById(String id) {
    try {
      return all.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  static Category? fromString(String name) {
    final lower = name.toLowerCase();
    return all.cast<Category?>().firstWhere(
          (c) => c!.id == lower || c.name == name || c.emoji == name,
          orElse: () => null,
        );
  }
}
