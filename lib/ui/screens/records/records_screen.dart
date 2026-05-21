import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import '../../../data/models/bill.dart';
import '../../../data/models/bill_type.dart';
import '../../../data/models/category.dart';
import '../../../data/models/parsed_bill_result.dart';
import '../../../data/repository/bill_repository.dart';
import '../../../services/server_api_service.dart';
import '../../../data/db/app_database.dart';
import '../../theme/color.dart';

final databaseProvider = FutureProvider<Database>((ref) async {
  return await AppDatabase.instance;
});

final billRepositoryProvider = FutureProvider<BillRepository>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return BillRepository(BillDao(db), AssetDao(db));
});

final allBillsProvider = StreamProvider<List<Bill>>((ref) async* {
  final repo = await ref.watch(billRepositoryProvider.future);
  yield* repo.watchAllBills();
});

final todayBillsProvider = StreamProvider<List<Bill>>((ref) async* {
  final repo = await ref.watch(billRepositoryProvider.future);
  yield* repo.watchTodayBills();
});

final todayExpenseProvider = StreamProvider<double>((ref) async* {
  final repo = await ref.watch(billRepositoryProvider.future);
  yield* repo.watchTodayExpense();
});

final todayIncomeProvider = StreamProvider<double>((ref) async* {
  final repo = await ref.watch(billRepositoryProvider.future);
  yield* repo.watchTodayIncome();
});

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  final _currencyFormat = NumberFormat.currency(symbol: '¥', decimalDigits: 2);

  @override
  Widget build(BuildContext context) {
    final billsAsync = ref.watch(allBillsProvider);
    final todayExpenseAsync = ref.watch(todayExpenseProvider);
    final todayIncomeAsync = ref.watch(todayIncomeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('记账'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddBillDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildTodaySummary(todayExpenseAsync, todayIncomeAsync),
          Expanded(
            child: billsAsync.when(
              data: (bills) => bills.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.receipt_long, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text('暂无记账记录', style: TextStyle(color: Colors.grey, fontSize: 16)),
                          SizedBox(height: 8),
                          Text('按住底部麦克风，说一句话即可记账', style: TextStyle(color: Colors.grey, fontSize: 14)),
                        ],
                      ),
                    )
                  : _buildBillsList(bills),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodaySummary(AsyncValue<double> expenseAsync, AsyncValue<double> incomeAsync) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryLight, AppColors.primaryLight.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryLight.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            '今日支出',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 4),
          expenseAsync.when(
            data: (e) => Text(
              _currencyFormat.format(e),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            loading: () => const Text('...', style: TextStyle(color: Colors.white, fontSize: 32)),
            error: (_, __) => const Text('--', style: TextStyle(color: Colors.white, fontSize: 32)),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('收入 ', style: TextStyle(color: Colors.white70, fontSize: 14)),
              incomeAsync.when(
                data: (i) => Text(
                  _currencyFormat.format(i),
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                ),
                loading: () => const Text('...', style: TextStyle(color: Colors.white, fontSize: 16)),
                error: (_, __) => const Text('--', style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBillsList(List<Bill> bills) {
    final grouped = _groupBillsByDate(bills);
    final dates = grouped.keys.toList();

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 100),
      itemCount: dates.length,
      itemBuilder: (context, index) {
        final date = dates[index];
        final dayBills = grouped[date]!;
        return _buildDateSection(date, dayBills);
      },
    );
  }

  Map<String, List<Bill>> _groupBillsByDate(List<Bill> bills) {
    final map = <String, List<Bill>>{};
    for (final bill in bills) {
      final dt = DateTime.fromMillisecondsSinceEpoch(bill.timestamp);
      final key = _formatDateHeader(dt);
      map.putIfAbsent(key, () => []).add(bill);
    }
    return map;
  }

  String _formatDateHeader(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final billDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(billDay).inDays;

    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff < 7) return '$diff 天前';
    return DateFormat('M 月 d 日').format(dt);
  }

  Widget _buildDateSection(String dateHeader, List<Bill> bills) {
    final dayExpense = bills.where((b) => b.type == BillType.expense).fold(0.0, (a, b) => a + b.amount);
    final dayIncome = bills.where((b) => b.type == BillType.income).fold(0.0, (a, b) => a + b.amount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dateHeader,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Row(
                children: [
                  if (dayExpense > 0)
                    Text(
                      '支 ${_currencyFormat.format(dayExpense)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.expenseLight),
                    ),
                  if (dayIncome > 0) ...[
                    const SizedBox(width: 12),
                    Text(
                      '收 ${_currencyFormat.format(dayIncome)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.incomeLight),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        ...bills.map((bill) => _buildBillItem(bill)),
      ],
    );
  }

  Widget _buildBillItem(Bill bill) {
    final category = Category.findById(bill.categoryId);
    final isExpense = bill.type == BillType.expense;

    return Dismissible(
      key: Key(bill.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('删除确认'),
            content: const Text('确定要删除这条记录吗？'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('删除', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ) ?? false;
      },
      onDismissed: (_) async {
        final repo = await ref.read(billRepositoryProvider.future);
        await repo.deleteBill(bill.id);
        ref.invalidate(allBillsProvider);
      },
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.getCategoryColor(bill.categoryId).withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              category?.emoji ?? '\u{1F4E6}',
              style: const TextStyle(fontSize: 22),
            ),
          ),
        ),
        title: Text(
          category?.name ?? '其他',
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          bill.description,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          '${isExpense ? '-' : '+'}${_currencyFormat.format(bill.amount)}',
          style: TextStyle(
            color: isExpense ? AppColors.expenseLight : AppColors.incomeLight,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
        onTap: () => _showEditBillDialog(context, bill),
      ),
    );
  }

  void _showAddBillDialog(BuildContext context) {
    _showBillFormDialog(context, null);
  }

  void _showEditBillDialog(BuildContext context, Bill bill) {
    _showBillFormDialog(context, bill);
  }

  void _showBillFormDialog(BuildContext context, Bill? existingBill) {
    final isEditing = existingBill != null;
    final amountController = TextEditingController(
      text: isEditing ? existingBill.amount.toString() : '',
    );
    final descController = TextEditingController(
      text: isEditing ? existingBill.description : '',
    );
    var selectedType = isEditing ? existingBill.type : BillType.expense;
    var selectedCategoryId = isEditing ? existingBill.categoryId : 'food';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(isEditing ? '编辑记录' : '新增记录', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setSheetState(() => selectedType = BillType.expense),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selectedType == BillType.expense
                                ? AppColors.expenseLight.withOpacity(0.15)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: selectedType == BillType.expense
                                ? Border.all(color: AppColors.expenseLight, width: 1.5)
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              '支出',
                              style: TextStyle(
                                color: selectedType == BillType.expense ? AppColors.expenseLight : Colors.grey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setSheetState(() => selectedType = BillType.income),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selectedType == BillType.income
                                ? AppColors.incomeLight.withOpacity(0.15)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: selectedType == BillType.income
                                ? Border.all(color: AppColors.incomeLight, width: 1.5)
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              '收入',
                              style: TextStyle(
                                color: selectedType == BillType.income ? AppColors.incomeLight : Colors.grey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    prefixText: '¥ ',
                    hintText: '0.00',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(hintText: '备注（可选）'),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                const Text('选择分类', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: Category.all
                      .where((c) => c.type == null || c.type == selectedType)
                      .map((cat) => GestureDetector(
                            onTap: () => setSheetState(() => selectedCategoryId = cat.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: selectedCategoryId == cat.id
                                    ? AppColors.getCategoryColor(cat.id).withOpacity(0.2)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(20),
                                border: selectedCategoryId == cat.id
                                    ? Border.all(color: AppColors.getCategoryColor(cat.id), width: 1.5)
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(cat.emoji, style: const TextStyle(fontSize: 16)),
                                  const SizedBox(width: 4),
                                  Text(cat.name, style: const TextStyle(fontSize: 14)),
                                ],
                              ),
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final amount = double.tryParse(amountController.text) ?? 0;
                      if (amount <= 0) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('请输入有效金额')),
                        );
                        return;
                      }
                      final repo = await ref.read(billRepositoryProvider.future);
                      final bill = Bill(
                        id: existingBill?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                        amount: amount,
                        description: descController.text.isEmpty ? '无备注' : descController.text,
                        categoryId: selectedCategoryId,
                        type: selectedType,
                        timestamp: existingBill?.timestamp ?? DateTime.now().millisecondsSinceEpoch,
                      );
                      if (isEditing) {
                        await repo.updateBill(bill);
                      } else {
                        await repo.insertBill(bill);
                      }
                      ref.invalidate(allBillsProvider);
                      ref.invalidate(todayExpenseProvider);
                      ref.invalidate(todayIncomeProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(isEditing ? '保存修改' : '添加记录'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
