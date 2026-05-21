import 'bill.dart';

class DailyStats {
  final String date;
  final double expense;
  final double income;
  final List<Bill> bills;

  const DailyStats({
    required this.date,
    required this.expense,
    required this.income,
    required this.bills,
  });
}

class MonthlyStats {
  final int year;
  final int month;
  final double totalIncome;
  final double totalExpense;
  final double balance;
  final Map<String, double> categoryBreakdown;
  final List<DailyStats> dailyStats;
  final List<Bill> topExpenses;

  const MonthlyStats({
    required this.year,
    required this.month,
    required this.totalIncome,
    required this.totalExpense,
    required this.balance,
    required this.categoryBreakdown,
    required this.dailyStats,
    required this.topExpenses,
  });
}
