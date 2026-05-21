import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../data/models/stats.dart';
import '../../../data/models/category.dart';
import '../../../data/models/bill_type.dart';
import '../../../data/repository/bill_repository.dart';
import '../../../services/server_api_service.dart';
import '../records/records_screen.dart';
import '../../theme/color.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  MonthlyStats? _monthlyStats;
  bool _isLoadingStats = false;
  String? _aiSummary;
  bool _isGeneratingSummary = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoadingStats = true);
    try {
      final repo = await ref.read(billRepositoryProvider.future);
      final stats = await repo.getMonthlyStats(_selectedYear, _selectedMonth);
      setState(() {
        _monthlyStats = stats;
        _isLoadingStats = false;
        _aiSummary = null;
      });
    } catch (e) {
      setState(() => _isLoadingStats = false);
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth += delta;
      if (_selectedMonth > 12) {
        _selectedMonth = 1;
        _selectedYear++;
      } else if (_selectedMonth < 1) {
        _selectedMonth = 12;
        _selectedYear--;
      }
    });
    _loadStats();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('统计'),
      ),
      body: _isLoadingStats
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadStats,
              child: _monthlyStats == null
                  ? const Center(child: Text('暂无数据'))
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildMonthSelector(),
                          const SizedBox(height: 16),
                          _buildSummaryCard(),
                          const SizedBox(height: 16),
                          _buildPieChart(),
                          const SizedBox(height: 16),
                          _buildBarChart(),
                          const SizedBox(height: 16),
                          _buildTopExpenses(),
                          if (_aiSummary != null) ...[
                            const SizedBox(height: 16),
                            _buildAiSummary(),
                          ],
                          if (_monthlyStats!.topExpenses.isNotEmpty && _aiSummary == null) ...[
                            const SizedBox(height: 16),
                            _buildAiSummaryButton(),
                          ],
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
            ),
    );
  }

  Widget _buildMonthSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => _changeMonth(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            '$_selectedYear 年 ${_selectedMonth} 月',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          IconButton(
            onPressed: () => _changeMonth(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    final stats = _monthlyStats!;
    final currency = NumberFormat.currency(symbol: '¥', decimalDigits: 2);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildSummaryItem(
                    '收入',
                    currency.format(stats.totalIncome),
                    AppColors.incomeLight,
                    Icons.arrow_downward,
                  ),
                ),
                Container(width: 1, height: 50, color: Colors.grey.shade200),
                Expanded(
                  child: _buildSummaryItem(
                    '支出',
                    currency.format(stats.totalExpense),
                    AppColors.expenseLight,
                    Icons.arrow_upward,
                  ),
                ),
                Container(width: 1, height: 50, color: Colors.grey.shade200),
                Expanded(
                  child: _buildSummaryItem(
                    '结余',
                    currency.format(stats.balance),
                    stats.balance >= 0 ? AppColors.incomeLight : AppColors.expenseLight,
                    stats.balance >= 0 ? Icons.savings : Icons.warning,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildPieChart() {
    final stats = _monthlyStats!;
    if (stats.categoryBreakdown.isEmpty) {
      return const SizedBox.shrink();
    }

    final sections = stats.categoryBreakdown.entries.map((e) {
      final cat = Category.findById(e.key);
      return PieChartSectionData(
        value: e.value,
        color: AppColors.getCategoryColor(e.key),
        title: cat?.emoji ?? '',
        radius: 60,
        titleStyle: const TextStyle(fontSize: 16),
      );
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('支出分布', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: PieChart(
                PieChartData(
                  sections: sections,
                  centerSpaceRadius: 40,
                  sectionsSpace: 2,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: stats.categoryBreakdown.entries.map((e) {
                final cat = Category.findById(e.key);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppColors.getCategoryColor(e.key),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text('${cat?.name ?? e.key}: ¥${e.value.toStringAsFixed(1)}',
                        style: const TextStyle(fontSize: 12)),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarChart() {
    final dailyStats = _monthlyStats!.dailyStats;
    if (dailyStats.isEmpty) return const SizedBox.shrink();

    final bars = <BarChartGroupData>[];
    for (int i = 0; i < dailyStats.length && i < 15; i++) {
      final ds = dailyStats[i];
      bars.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: ds.expense,
              color: AppColors.expenseLight,
              width: 6,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
            BarChartRodData(
              toY: ds.income,
              color: AppColors.incomeLight,
              width: 6,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('日收支', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(width: 16),
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(color: AppColors.expenseLight, shape: BoxShape.circle),
                ),
                const SizedBox(width: 4),
                const Text('支出', style: TextStyle(fontSize: 12)),
                const SizedBox(width: 12),
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(color: AppColors.incomeLight, shape: BoxShape.circle),
                ),
                const SizedBox(width: 4),
                const Text('收入', style: TextStyle(fontSize: 12)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  barGroups: bars,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final label = rodIndex == 0 ? '支出' : '收入';
                        return BarTooltipItem(
                          '$label: ¥${rod.toY.toStringAsFixed(1)}',
                          const TextStyle(color: Colors.white, fontSize: 12),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopExpenses() {
    final top = _monthlyStats!.topExpenses;
    if (top.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Top 支出', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...top.map((bill) {
              final cat = Category.findById(bill.categoryId);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text(cat?.emoji ?? '\u{1F4E6}', style: const TextStyle(fontSize: 24)),
                title: Text(cat?.name ?? '其他'),
                subtitle: Text(bill.description, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(
                  '¥${bill.amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.expenseLight,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildAiSummaryButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _isGeneratingSummary ? null : _generateAiSummary,
        icon: _isGeneratingSummary
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.auto_awesome),
        label: Text(_isGeneratingSummary ? '生成中...' : 'AI 智能总结'),
      ),
    );
  }

  Future<void> _generateAiSummary() async {
    setState(() => _isGeneratingSummary = true);
    try {
      final apiService = ServerApiService();
      final topCats = _monthlyStats!.categoryBreakdown.keys
          .take(3)
          .map((k) => Category.findById(k)?.name ?? k)
          .toList();
      final summary = await apiService.generateAiSummary({
        'income': _monthlyStats!.totalIncome,
        'expense': _monthlyStats!.totalExpense,
        'balance': _monthlyStats!.balance,
        'topCategories': topCats,
      });
      if (mounted) {
        setState(() {
          _aiSummary = summary ?? _generateDefaultSummary();
          _isGeneratingSummary = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aiSummary = _generateDefaultSummary();
          _isGeneratingSummary = false;
        });
      }
    }
  }

  String _generateDefaultSummary() {
    final stats = _monthlyStats!;
    final currency = NumberFormat.currency(symbol: '¥', decimalDigits: 0);
    final sb = StringBuffer();
    sb.writeln('本月总支出 ${currency.format(stats.totalExpense)}，');
    sb.writeln('总收入 ${currency.format(stats.totalIncome)}，');
    if (stats.categoryBreakdown.isNotEmpty) {
      final sortedCats = stats.categoryBreakdown.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topCat = Category.findById(sortedCats.first.key);
      sb.write('最大支出类别为「${topCat?.name ?? '其他'}」');
      sb.write('（${currency.format(sortedCats.first.value)}）');
    }
    return sb.toString();
  }

  Widget _buildAiSummary() {
    return Card(
      color: AppColors.primaryLight.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.primaryLight, size: 20),
                const SizedBox(width: 8),
                const Text('AI 总结', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: _isGeneratingSummary ? null : _generateAiSummary,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(_aiSummary!, style: const TextStyle(fontSize: 15, height: 1.6)),
          ],
        ),
      ),
    );
  }
}
