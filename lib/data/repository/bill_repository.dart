import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../models/bill.dart';
import '../models/bill_type.dart';
import '../models/asset.dart';
import '../models/stats.dart';
import '../db/app_database.dart';

class BillRepository {
  final BillDao _billDao;
  final AssetDao _assetDao;

  BillRepository(this._billDao, this._assetDao);

  Future<List<Bill>> getAllBills() => _billDao.getAllBills();

  Stream<List<Bill>> watchAllBills() => _billDao.watchAllBills();

  Future<List<Bill>> getTodayBills() async {
    final start = _startOfToday();
    final end = start + const Duration(days: 1).inMilliseconds;
    return _billDao.getBillsByTimeRange(start, end);
  }

  Stream<List<Bill>> watchTodayBills() {
    final start = _startOfToday();
    final end = start + const Duration(days: 1).inMilliseconds;
    return _billDao.watchBillsByTimeRange(start, end);
  }

  Future<int> getTotalCount() => _billDao.getTotalCount();

  Future<double> getTodayExpense() {
    final start = _startOfToday();
    final end = start + const Duration(days: 1).inMilliseconds;
    return _billDao.getTotalExpense(start, end);
  }

  Future<double> getTodayIncome() {
    final start = _startOfToday();
    final end = start + const Duration(days: 1).inMilliseconds;
    return _billDao.getTotalIncome(start, end);
  }

  Stream<double> watchTodayExpense() {
    return watchTodayBills().map((bills) =>
        bills.where((b) => b.type == BillType.expense).fold(0.0, (a, b) => a + b.amount));
  }

  Stream<double> watchTodayIncome() {
    return watchTodayBills().map((bills) =>
        bills.where((b) => b.type == BillType.income).fold(0.0, (a, b) => a + b.amount));
  }

  Stream<List<Asset>> watchAllAssets() => _assetDao.watchAllAssets();

  Future<double> getTotalAssets() => _assetDao.getTotalAssets();

  Stream<double> watchTotalAssets() => _assetDao.watchTotalAssets();

  Future<int> getAssetCount() => _assetDao.getAssetCount();

  Future<void> insertBill(Bill bill) => _billDao.insertBill(bill);

  Future<void> updateBill(Bill bill) => _billDao.updateBill(bill);

  Future<void> deleteBill(String id) => _billDao.deleteBill(id);

  Future<void> insertAsset(Asset asset) => _assetDao.insertAsset(asset);

  Future<void> deleteAsset(String id) => _assetDao.deleteAsset(id);

  Future<MonthlyStats> getMonthlyStats(int year, int month) async {
    final cal = DateTime(year, month, 1);
    final startOfMonth = cal.millisecondsSinceEpoch;
    final endOfMonth = DateTime(year, month + 1, 1).millisecondsSinceEpoch;

    final allBills = await _billDao.getAllBills();
    final monthBills = allBills
        .where((b) =>
            b.timestamp >= startOfMonth && b.timestamp < endOfMonth)
        .toList();

    double totalIncome = 0.0;
    double totalExpense = 0.0;
    final categoryBreakdown = <String, double>{};

    for (final bill in monthBills) {
      if (bill.type == BillType.expense) {
        totalExpense += bill.amount;
        categoryBreakdown[bill.categoryId] =
            (categoryBreakdown[bill.categoryId] ?? 0.0) + bill.amount;
      } else {
        totalIncome += bill.amount;
      }
    }

    final dailyMap = <String, List<Bill>>{};
    for (final bill in monthBills) {
      final dt = DateTime.fromMillisecondsSinceEpoch(bill.timestamp);
      final key = '${dt.month}月${dt.day}日';
      dailyMap.putIfAbsent(key, () => []).add(bill);
    }

    final dailyStats = dailyMap.entries.map((e) {
      final dayExpense =
          e.value.where((b) => b.type == BillType.expense).fold(0.0, (a, b) => a + b.amount);
      final dayIncome =
          e.value.where((b) => b.type == BillType.income).fold(0.0, (a, b) => a + b.amount);
      return DailyStats(
        date: e.key,
        expense: dayExpense,
        income: dayIncome,
        bills: e.value,
      );
    }).toList()
      ..sort((a, b) {
        final numA = int.tryParse(a.date.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        final numB = int.tryParse(b.date.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });

    final topExpenses = monthBills
        .where((b) => b.type == BillType.expense)
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    return MonthlyStats(
      year: year,
      month: month,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      balance: totalIncome - totalExpense,
      categoryBreakdown: categoryBreakdown,
      dailyStats: dailyStats,
      topExpenses: topExpenses.take(3).toList(),
    );
  }

  int _startOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
  }
}
