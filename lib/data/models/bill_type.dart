enum BillType {
  expense,
  income;

  String get displayName {
    switch (this) {
      case BillType.expense:
        return '支出';
      case BillType.income:
        return '收入';
    }
  }

  String get dbValue => name.toUpperCase();

  static BillType fromString(String value) {
    switch (value.toUpperCase()) {
      case 'INCOME':
        return BillType.income;
      default:
        return BillType.expense;
    }
  }
}
