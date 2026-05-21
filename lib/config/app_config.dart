class AppConfig {
  static const String serverBaseUrl = 'http://43.130.32.168:8089';
  static const String apiBaseUrl = '$serverBaseUrl/api';

  static const int monthlyFreeLimit = 5;

  static const Duration asrTimeout = Duration(seconds: 90);
  static const Duration httpTimeout = Duration(seconds: 30);
}
