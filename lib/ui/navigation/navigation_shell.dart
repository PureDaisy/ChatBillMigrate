import 'package:flutter/material.dart';
import '../screens/records/records_screen.dart';
import '../screens/stats/stats_screen.dart';
import '../screens/assets/assets_screen.dart';
import '../screens/me/me_screen.dart';
import '../voice/microphone_fab.dart';

class AppNavigationShell extends StatefulWidget {
  final bool showFirstTimeHint;
  final VoidCallback onFirstTimeHintDismissed;

  AppNavigationShell({
    super.key,
    required this.showFirstTimeHint,
    required this.onFirstTimeHintDismissed,
  });

  @override
  State<AppNavigationShell> createState() => _AppNavigationShellState();
}

class _AppNavigationShellState extends State<AppNavigationShell> {
  int _currentIndex = 0;

  final _screens = [
    const RecordsScreen(),
    const StatsScreen(),
    const AssetsScreen(),
    const MeScreen(),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.showFirstTimeHint) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showFirstTimeHint();
      });
    }
  }

  void _showFirstTimeHint() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('欢迎使用 ChatBill'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('按住底部麦克风按钮，说一句话即可记账。'),
            SizedBox(height: 8),
            Text('例如：「今天中午吃饭花了50元」'),
            SizedBox(height: 8),
            Text('你可以查看明细、统计、资产，并进行管理。'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onFirstTimeHintDismissed();
            },
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: '明细',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_outlined),
            activeIcon: Icon(Icons.bar_chart),
            label: '统计',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_outlined),
            activeIcon: Icon(Icons.account_balance_wallet),
            label: '资产',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
      floatingActionButton: const MicrophoneFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
