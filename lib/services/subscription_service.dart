import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/subscription_status.dart';

class SubscriptionService {
  static const String _prefsName = 'chatbill_subscription';
  static const String _keyStatus = 'subscription_status_json';
  static const String _keyUsageCount = 'monthly_usage_count';
  static const String _keyResetMonth = 'monthly_usage_reset_month';
  static const int _monthlyLimit = 5;

  SharedPreferences? _prefs;

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  SubscriptionStatus getStatus() {
    final json = _prefs?.getString(_keyStatus);
    if (json != null) {
      try {
        final map = _parseJson(json);
        return SubscriptionStatus(
          isPremium: map['isPremium'] as bool? ?? false,
          subscriptionType: map['subscriptionType'] as String?,
          expiryTimestamp: map['expiryTimestamp'] as int? ?? 0,
          monthlyUsageCount: _getMonthlyUsageCount(),
          monthlyLimit: _monthlyLimit,
        );
      } catch (_) {
        return SubscriptionStatus(
          monthlyUsageCount: _getMonthlyUsageCount(),
          monthlyLimit: _monthlyLimit,
        );
      }
    }
    return SubscriptionStatus(
      monthlyUsageCount: _getMonthlyUsageCount(),
      monthlyLimit: _monthlyLimit,
    );
  }

  void updatePremiumStatus({
    required bool isPremium,
    String? subscriptionType,
    int? expiryTimestamp,
  }) {
    final current = getStatus();
    final updated = current.copyWith(
      isPremium: isPremium,
      subscriptionType: subscriptionType,
      expiryTimestamp: expiryTimestamp,
      monthlyUsageCount: _getMonthlyUsageCount(),
    );
    _saveStatus(updated);
  }

  int _getMonthlyUsageCount() {
    _checkMonthlyReset();
    return _prefs?.getInt(_keyUsageCount) ?? 0;
  }

  void _checkMonthlyReset() {
    final currentMonth = DateTime.now().month;
    final savedMonth = _prefs?.getInt(_keyResetMonth) ?? -1;
    if (savedMonth != currentMonth) {
      _prefs?.setInt(_keyUsageCount, 0);
      _prefs?.setInt(_keyResetMonth, currentMonth);
    }
  }

  void incrementUsage() {
    _checkMonthlyReset();
    final count = _prefs?.getInt(_keyUsageCount) ?? 0;
    _prefs?.setInt(_keyUsageCount, count + 1);
  }

  bool canRecord() {
    final status = getStatus();
    return status.canRecord;
  }

  int getRemainingQuota() {
    final status = getStatus();
    return status.remainingQuota;
  }

  void _saveStatus(SubscriptionStatus status) {
    final json = _encodeJson({
      'isPremium': status.isPremium,
      'subscriptionType': status.subscriptionType,
      'expiryTimestamp': status.expiryTimestamp,
      'monthlyLimit': status.monthlyLimit,
    });
    _prefs?.setString(_keyStatus, json);
  }

  Map<String, dynamic> _parseJson(String json) {
    final result = <String, dynamic>{};
    final clean = json.trim();
    if (clean.startsWith('{') && clean.endsWith('}')) {
      final pairs = clean.substring(1, clean.length - 1).split(',');
      for (final pair in pairs) {
        final kv = pair.split(':');
        if (kv.length == 2) {
          final key = kv[0].trim().replaceAll(RegExp(r'["{}]'), '');
          final val = kv[1].trim().replaceAll(RegExp(r'["{}]'), '');
          if (val == 'null') {
            result[key] = null;
          } else if (val == 'true') {
            result[key] = true;
          } else if (val == 'false') {
            result[key] = false;
          } else if (int.tryParse(val) != null) {
            result[key] = int.parse(val);
          } else if (double.tryParse(val) != null) {
            result[key] = double.parse(val);
          } else {
            result[key] = val;
          }
        }
      }
    }
    return result;
  }

  String _encodeJson(Map<String, dynamic> map) {
    final pairs = map.entries
        .where((e) => e.value != null)
        .map((e) {
          final v = e.value;
          if (v is String) return '"${e.key}":"$v"';
          if (v is bool || v is num) return '"${e.key}":$v';
          return '"${e.key}":null';
        })
        .join(',');
    return '{$pairs}';
  }
}
