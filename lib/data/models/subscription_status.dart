class SubscriptionStatus {
  final bool isPremium;
  final String? subscriptionType;
  final int expiryTimestamp;
  final int monthlyUsageCount;
  final int monthlyLimit;

  const SubscriptionStatus({
    this.isPremium = false,
    this.subscriptionType,
    this.expiryTimestamp = 0,
    this.monthlyUsageCount = 0,
    this.monthlyLimit = 5,
  });

  bool get canRecord => isPremium || monthlyUsageCount < monthlyLimit;

  int get remainingQuota =>
      isPremium ? 999999 : (monthlyLimit - monthlyUsageCount).clamp(0, monthlyLimit);

  String? get displayExpiry {
    if (expiryTimestamp <= 0) return null;
    final dt = DateTime.fromMillisecondsSinceEpoch(expiryTimestamp * 1000);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  SubscriptionStatus copyWith({
    bool? isPremium,
    String? subscriptionType,
    int? expiryTimestamp,
    int? monthlyUsageCount,
    int? monthlyLimit,
  }) {
    return SubscriptionStatus(
      isPremium: isPremium ?? this.isPremium,
      subscriptionType: subscriptionType ?? this.subscriptionType,
      expiryTimestamp: expiryTimestamp ?? this.expiryTimestamp,
      monthlyUsageCount: monthlyUsageCount ?? this.monthlyUsageCount,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
    );
  }
}
