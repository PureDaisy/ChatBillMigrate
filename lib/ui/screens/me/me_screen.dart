import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../services/auth_service.dart';
import '../../../services/subscription_service.dart';
import '../../../data/models/subscription_status.dart';
import '../../theme/color.dart';
import '../records/records_screen.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  final service = AuthService();
  ref.onDispose(() => service.dispose());
  return service;
});

final subscriptionServiceProvider = Provider<SubscriptionService>((ref) {
  return SubscriptionService();
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  final service = ref.watch(authServiceProvider);
  return service.authStateStream;
});

final subscriptionStatusProvider = StateProvider<SubscriptionStatus>((ref) {
  return const SubscriptionStatus();
});

final settingsProvider = StateProvider<SettingsState>((ref) {
  return SettingsState();
});

class SettingsState {
  final String language;
  final String currency;

  const SettingsState({
    this.language = 'zh-CN',
    this.currency = 'CNY',
  });

  SettingsState copyWith({String? language, String? currency}) {
    return SettingsState(
      language: language ?? this.language,
      currency: currency ?? this.currency,
    );
  }
}

class MeScreen extends ConsumerStatefulWidget {
  const MeScreen({super.key});

  @override
  ConsumerState<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends ConsumerState<MeScreen> {
  bool _isLoading = false;
  String? _errorMessage;
  AuthState? _authState;
  SubscriptionStatus _subscriptionStatus = const SubscriptionStatus();
  bool _showPaywall = false;

  @override
  void initState() {
    super.initState();
    _initServices();
  }

  Future<void> _initServices() async {
    final authService = ref.read(authServiceProvider);
    await authService.initialize();
    final subService = ref.read(subscriptionServiceProvider);
    await subService.initialize();
    _subscriptionStatus = subService.getStatus();

    authService.authStateStream.listen((state) {
      if (mounted) {
        setState(() {
          _authState = state;
          _errorMessage = state.error;
        });
      }
    });

    if (authService.isLoggedIn()) {
      _authState = authService.getCurrentUser() != null
          ? AuthState(
              isLoggedIn: true,
              isFirebaseLinked: authService.isFirebaseLinked(),
              user: authService.getCurrentUser(),
            )
          : AuthState(isLoggedIn: true);
    }

    setState(() {});
  }

  Future<void> _handleGoogleSignIn() async {
    final authService = ref.read(authServiceProvider);
    setState(() => _isLoading = true);

    final account = await authService.signInWithGoogle();
    if (account != null) {
      final ok = await authService.handleGoogleSignIn(account);
      if (!ok && mounted) {
        setState(() {
          _errorMessage = '登录失败，请重试';
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('确定要退出登录吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('退出', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authServiceProvider).signOut();
      setState(() => _authState = const AuthState());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的'),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildUserHeader(),
              const SizedBox(height: 24),
              _buildSubscriptionCard(),
              const SizedBox(height: 16),
              _buildSettingsSection(),
              const SizedBox(height: 16),
              _buildAboutSection(),
              const SizedBox(height: 100),
            ],
          ),
          if (_isLoading)
            Container(
              color: Colors.black26,
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUserHeader() {
    final user = _authState?.user;
    final isFirebaseLinked = _authState?.isFirebaseLinked ?? false;

    if (_authState?.isLoggedIn == true) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.primaryLight.withOpacity(0.15),
                backgroundImage:
                    user?.picture.isNotEmpty == true ? NetworkImage(user!.picture) : null,
                child: user?.picture.isEmpty != false
                    ? const Icon(Icons.person, color: AppColors.primaryLight, size: 32)
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.name ?? 'ChatBill 用户',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user?.email ?? '',
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                    if (isFirebaseLinked)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Google 已绑定',
                          style: TextStyle(color: Colors.green, fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: _handleSignOut,
                child: const Text('退出'),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(Icons.person, color: AppColors.primaryLight, size: 32),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '登录以同步数据',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            const Text(
              '登录后可在多设备间同步记账数据',
              style: TextStyle(color: Colors.grey, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _handleGoogleSignIn,
                icon: _buildGoogleLogo(),
                label: const Text('使用 Google 账号登录'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoogleLogo() {
    return Container(
      width: 20,
      height: 20,
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: NetworkImage(
            'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
          ),
        ),
      ),
    );
  }

  Widget _buildSubscriptionCard() {
    final status = _subscriptionStatus;
    final isPremium = status.isPremium;
    final remaining = status.remainingQuota;
    final limit = status.monthlyLimit;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isPremium ? Colors.amber.withOpacity(0.15) : Colors.grey.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isPremium ? Icons.workspace_premium : Icons.workspace_premium_outlined,
                    color: isPremium ? Colors.amber : Colors.grey,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPremium ? 'Premium 会员' : '免费版',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isPremium
                            ? '订阅有效期至 ${status.displayExpiry ?? '未知'}'
                            : '每月 $limit 次语音记账',
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!isPremium) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      '本月已用: $remaining / $limit 次',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: remaining / limit,
                      backgroundColor: Colors.amber.withOpacity(0.2),
                      valueColor: const AlwaysStoppedAnimation(Colors.amber),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: () {
                  setState(() => _showPaywall = true);
                  _showPaywallDialog();
                },
                child: Text(isPremium ? '管理订阅' : '解锁 Premium'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsSection() {
    final settings = ref.watch(settingsProvider);

    return Card(
      child: Column(
        children: [
          _buildSettingsTile(
            icon: Icons.language,
            title: '语音识别语言',
            subtitle: _getLanguageName(settings.language),
            onTap: () => _showLanguageSelector(),
          ),
          const Divider(height: 1),
          _buildSettingsTile(
            icon: Icons.dark_mode_outlined,
            title: '深色模式',
            trailing: Switch(
              value: Theme.of(context).brightness == Brightness.dark,
              onChanged: (v) {
                // Theme switching handled by system
              },
            ),
          ),
          const Divider(height: 1),
          _buildSettingsTile(
            icon: Icons.attach_money,
            title: '记账货币',
            subtitle: _getCurrencyName(settings.currency),
            onTap: () => _showCurrencySelector(),
          ),
          const Divider(height: 1),
          _buildSettingsTile(
            icon: Icons.delete_outline,
            title: '清除所有数据',
            titleColor: Colors.red,
            onTap: () => _showClearDataDialog(),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection() {
    return Card(
      child: Column(
        children: [
          _buildSettingsTile(
            icon: Icons.info_outline,
            title: '关于 ChatBill',
            subtitle: '版本 1.0.0',
            onTap: () => _showAboutDialog(),
          ),
          const Divider(height: 1),
          _buildSettingsTile(
            icon: Icons.privacy_tip_outlined,
            title: '隐私政策',
            onTap: () {},
          ),
          const Divider(height: 1),
          _buildSettingsTile(
            icon: Icons.description_outlined,
            title: '用户协议',
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    Color? titleColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: titleColor ?? AppColors.primaryLight),
      title: Text(title, style: TextStyle(color: titleColor)),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(fontSize: 13)) : null,
      trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_right) : null),
      onTap: onTap,
    );
  }

  void _showLanguageSelector() {
    final settings = ref.read(settingsProvider);
    final languages = [
      ('zh-CN', '简体中文'),
      ('zh-TW', '繁體中文'),
      ('en-US', 'English'),
      ('ja-JP', '日本語'),
      ('ko-KR', '한국어'),
    ];

    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: languages
            .map((lang) => ListTile(
                  title: Text(lang.$2),
                  trailing: settings.language == lang.$1
                      ? const Icon(Icons.check, color: AppColors.primaryLight)
                      : null,
                  onTap: () {
                    ref.read(settingsProvider.notifier).state =
                        settings.copyWith(language: lang.$1);
                    Navigator.pop(ctx);
                  },
                ))
            .toList(),
      ),
    );
  }

  void _showCurrencySelector() {
    final settings = ref.read(settingsProvider);
    final currencies = [
      ('CNY', '人民币 (¥)'),
      ('USD', '美元 (\$)'),
      ('EUR', '欧元 (€)'),
      ('JPY', '日元 (¥)'),
      ('KRW', '韩元 (₩)'),
      ('HKD', '港币 (HK\$)'),
      ('TWD', '新台币 (NT\$)'),
      ('GBP', '英镑 (£)'),
    ];

    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: currencies
            .map((cur) => ListTile(
                  title: Text(cur.$2),
                  trailing: settings.currency == cur.$1
                      ? const Icon(Icons.check, color: AppColors.primaryLight)
                      : null,
                  onTap: () {
                    ref.read(settingsProvider.notifier).state =
                        settings.copyWith(currency: cur.$1);
                    Navigator.pop(ctx);
                  },
                ))
            .toList(),
      ),
    );
  }

  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除所有数据'),
        content: const Text('此操作不可恢复，确定要删除所有数据吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('数据清除功能开发中')),
              );
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showAboutDialog(
      context: context,
      applicationName: 'ChatBill',
      applicationVersion: '1.0.0',
      applicationIcon: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.mic, color: Colors.white, size: 28),
      ),
      children: const [
        Text('ChatBill - 一句话记账，智能分析你的财务状况。'),
        SizedBox(height: 8),
        Text('按住麦克风，说出消费内容，即可自动识别并记录。'),
      ],
    );
  }

  void _showPaywallDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Icon(Icons.workspace_premium, color: Colors.amber, size: 48),
            const SizedBox(height: 12),
            const Text(
              '解锁 ChatBill Premium',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            _buildFeatureRow(Icons.mic, '无限语音记账'),
            _buildFeatureRow(Icons.auto_awesome, 'AI 智能财务分析'),
            _buildFeatureRow(Icons.sync, '多设备数据同步'),
            _buildFeatureRow(Icons.block, '去除广告'),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildPlanCard('月付', '¥8', '/月'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildPlanCard('年付', '¥60', '/年', isPopular: true),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Google Play 订阅功能开发中')),
                  );
                },
                child: const Text('订阅'),
              ),
            ),
            SizedBox(height: MediaQuery.of(ctx).padding.bottom),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primaryLight, size: 20),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }

  Widget _buildPlanCard(String name, String price, String period, {bool isPopular = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(
          color: isPopular ? AppColors.primaryLight : Colors.grey.shade300,
          width: isPopular ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(16),
        color: isPopular ? AppColors.primaryLight.withOpacity(0.05) : null,
      ),
      child: Column(
        children: [
          if (isPopular)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '推荐',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            '$price$period',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isPopular ? AppColors.primaryLight : null,
            ),
          ),
        ],
      ),
    );
  }

  String _getLanguageName(String code) {
    const map = {
      'zh-CN': '简体中文',
      'zh-TW': '繁體中文',
      'en-US': 'English',
      'ja-JP': '日本語',
      'ko-KR': '한국어',
    };
    return map[code] ?? code;
  }

  String _getCurrencyName(String code) {
    const map = {
      'CNY': '人民币 (¥)',
      'USD': '美元 (\$)',
      'EUR': '欧元 (€)',
      'JPY': '日元 (¥)',
      'KRW': '韩元 (₩)',
      'HKD': '港币 (HK\$)',
      'TWD': '新台币 (NT\$)',
      'GBP': '英镑 (£)',
    };
    return map[code] ?? code;
  }
}
