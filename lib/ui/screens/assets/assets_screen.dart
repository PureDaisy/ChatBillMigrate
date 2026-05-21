import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../data/models/asset.dart';
import '../../../data/repository/bill_repository.dart';
import '../../../data/db/app_database.dart';
import '../records/records_screen.dart';
import '../../theme/color.dart';

class AssetsScreen extends ConsumerStatefulWidget {
  const AssetsScreen({super.key});

  @override
  ConsumerState<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends ConsumerState<AssetsScreen> {
  final _currencyFormat = NumberFormat.currency(symbol: '¥', decimalDigits: 2);

  @override
  Widget build(BuildContext context) {
    final assetsAsync = ref.watch(watchAllAssetsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('资产'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddAssetDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildTotalCard(),
          Expanded(
            child: assetsAsync.when(
              data: (assets) => assets.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.account_balance_wallet_outlined,
                              size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text('暂无资产记录', style: TextStyle(color: Colors.grey, fontSize: 16)),
                          SizedBox(height: 8),
                          Text('点击右上角添加你的资产', style: TextStyle(color: Colors.grey, fontSize: 14)),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 100),
                      itemCount: assets.length,
                      itemBuilder: (context, index) {
                        final asset = assets[index];
                        return _buildAssetItem(asset);
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.indigo.shade600, Colors.indigo.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.indigo.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            '总资产',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 8),
          ref.watch(watchTotalAssetsProvider).when(
                data: (total) => Text(
                  _currencyFormat.format(total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                loading: () => const Text('...', style: TextStyle(color: Colors.white, fontSize: 36)),
                error: (_, __) => const Text('--', style: TextStyle(color: Colors.white, fontSize: 36)),
              ),
        ],
      ),
    );
  }

  Widget _buildAssetItem(Asset asset) {
    return Dismissible(
      key: Key(asset.id),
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
            content: const Text('确定要删除这条资产记录吗？'),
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
        await repo.deleteAsset(asset.id);
        ref.invalidate(watchAllAssetsProvider);
      },
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.indigo.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Icon(Icons.account_balance, color: Colors.indigo, size: 22),
          ),
        ),
        title: Text(
          asset.name,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          asset.note.isEmpty ? '无备注' : asset.note,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          _currencyFormat.format(asset.amount),
          style: const TextStyle(
            color: Colors.indigo,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
        onTap: () => _showEditAssetDialog(context, asset),
      ),
    );
  }

  void _showAddAssetDialog(BuildContext context) {
    _showAssetFormDialog(context, null);
  }

  void _showEditAssetDialog(BuildContext context, Asset asset) {
    _showAssetFormDialog(context, asset);
  }

  void _showAssetFormDialog(BuildContext context, Asset? existingAsset) {
    final isEditing = existingAsset != null;
    final nameController = TextEditingController(text: isEditing ? existingAsset.name : '');
    final amountController = TextEditingController(
      text: isEditing ? existingAsset.amount.toString() : '',
    );
    final noteController = TextEditingController(text: isEditing ? existingAsset.note : '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  Text(isEditing ? '编辑资产' : '新增资产',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: '资产名称',
                  hintText: '例如：银行卡、支付宝',
                ),
              ),
              const SizedBox(height: 12),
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
                controller: noteController,
                decoration: const InputDecoration(hintText: '备注（可选）'),
                maxLines: 2,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final amount = double.tryParse(amountController.text) ?? 0;
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('请输入资产名称')),
                      );
                      return;
                    }
                    if (amount <= 0) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('请输入有效金额')),
                      );
                      return;
                    }
                    final repo = await ref.read(billRepositoryProvider.future);
                    final asset = Asset(
                      id: existingAsset?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                      name: name,
                      amount: amount,
                      note: noteController.text.trim(),
                      createdAt: existingAsset?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
                    );
                    if (isEditing) {
                      // sqflite asset dao uses update
                      await repo.insertAsset(asset);
                    } else {
                      await repo.insertAsset(asset);
                    }
                    ref.invalidate(watchAllAssetsProvider);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(isEditing ? '保存修改' : '添加资产'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final watchAllAssetsProvider = StreamProvider<List<Asset>>((ref) async* {
  final db = await ref.watch(databaseProvider.future);
  final repo = BillRepository(BillDao(db), AssetDao(db));
  yield* repo.watchAllAssets();
});

final watchTotalAssetsProvider = StreamProvider<double>((ref) async* {
  final db = await ref.watch(databaseProvider.future);
  final repo = BillRepository(BillDao(db), AssetDao(db));
  yield* repo.watchTotalAssets();
});
