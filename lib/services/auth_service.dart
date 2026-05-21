import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class UserInfo {
  final String id;
  final String email;
  final String name;
  final String picture;

  const UserInfo({
    required this.id,
    required this.email,
    required this.name,
    required this.picture,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) {
    return UserInfo(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      name: json['name'] as String? ?? '',
      picture: json['picture'] as String? ?? '',
    );
  }
}

class AuthState {
  final bool isLoggedIn;
  final bool isFirebaseLinked;
  final UserInfo? user;
  final bool isLoading;
  final String? error;

  const AuthState({
    this.isLoggedIn = false,
    this.isFirebaseLinked = false,
    this.user,
    this.isLoading = false,
    this.error,
  });

  AuthState copyWith({
    bool? isLoggedIn,
    bool? isFirebaseLinked,
    UserInfo? user,
    bool? isLoading,
    String? error,
  }) {
    return AuthState(
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isFirebaseLinked: isFirebaseLinked ?? this.isFirebaseLinked,
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AuthService {
  static const String _baseUrl = 'http://43.130.32.168:8089';

  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: '262388467758-0gjninr472iqgc9kbnu71nh0k9orbcfd.apps.googleusercontent.com',
    scopes: ['email', 'openid', 'profile'],
  );

  final http.Client _httpClient = http.Client();

  final _authStateController = StreamController<AuthState>.broadcast();
  Stream<AuthState> get authStateStream => _authStateController.stream;

  SharedPreferences? _prefs;
  AuthState _currentState = const AuthState();

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    _currentState = _loadAuthStateFromPrefs();
    _authStateController.add(_currentState);
  }

  AuthState _loadAuthStateFromPrefs() {
    final isLoggedIn = _prefs?.getBool('is_logged_in') ?? false;
    if (!isLoggedIn) return const AuthState();

    return AuthState(
      isLoggedIn: true,
      isFirebaseLinked: _prefs?.getBool('is_firebase_linked') ?? false,
      user: UserInfo(
        id: _prefs?.getString('user_id') ?? '',
        email: _prefs?.getString('user_email') ?? '',
        name: _prefs?.getString('user_name') ?? '',
        picture: _prefs?.getString('user_avatar') ?? '',
      ),
    );
  }

  Future<GoogleSignInAccount?> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      return account;
    } catch (e) {
      _updateState(_currentState.copyWith(
        isLoading: false,
        error: 'Google 登录失败: ${e.toString()}',
      ));
      return null;
    }
  }

  Future<bool> handleGoogleSignIn(GoogleSignInAccount account) async {
    _updateState(_currentState.copyWith(isLoading: true, error: null));

    try {
      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null) {
        _updateState(_currentState.copyWith(
          isLoading: false,
          error: '无法获取 Google ID Token',
        ));
        return false;
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: googleAuth.accessToken,
      );

      final userCredential = await _firebaseAuth.signInWithCredential(credential);
      final firebaseToken = await userCredential.user?.getIdToken() ?? idToken;

      final ok = await _exchangeFirebaseTokenForSession(firebaseToken);
      if (ok) {
        _updateState(_currentState.copyWith(isFirebaseLinked: true));
      }
      return ok;
    } catch (e) {
      _updateState(_currentState.copyWith(
        isLoading: false,
        error: 'Firebase 登录失败: ${e.toString()}',
      ));
      return false;
    }
  }

  Future<bool> _exchangeFirebaseTokenForSession(String idToken) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('$_baseUrl/auth/token'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'id_token': idToken}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final token = json['token'] as String?;
        final userJson = json['user'] as Map<String, dynamic>?;

        if (token != null && userJson != null) {
          final user = UserInfo.fromJson(userJson);
          await _prefs?.setString('auth_token', token);
          await _prefs?.setString('user_id', user.id);
          await _prefs?.setString('user_email', user.email);
          await _prefs?.setString('user_name', user.name);
          await _prefs?.setString('user_avatar', user.picture);
          await _prefs?.setBool('is_logged_in', true);
          await _prefs?.setBool('is_firebase_linked', true);

          _updateState(AuthState(
            isLoggedIn: true,
            isFirebaseLinked: true,
            user: user,
            isLoading: false,
          ));
          return true;
        }
      }

      _updateState(_currentState.copyWith(
        isLoading: false,
        error: '会话创建失败: ${response.statusCode}',
      ));
      return false;
    } catch (e) {
      _updateState(_currentState.copyWith(
        isLoading: false,
        error: '会话创建失败: ${e.toString()}',
      ));
      return false;
    }
  }

  Future<bool> deviceLogin() async {
    _updateState(_currentState.copyWith(isLoading: true, error: null));

    try {
      final deviceId = await _getDeviceId();
      final response = await _httpClient
          .post(
            Uri.parse('$_baseUrl/auth/device'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'device_id': deviceId}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final token = json['token'] as String?;
        final userJson = json['user'] as Map<String, dynamic>?;

        if (token != null && userJson != null) {
          final user = UserInfo.fromJson(userJson);
          await _prefs?.setString('auth_token', token);
          await _prefs?.setString('user_id', user.id);
          await _prefs?.setString('user_email', user.email);
          await _prefs?.setString('user_name', user.name);
          await _prefs?.setString('user_avatar', user.picture);
          await _prefs?.setBool('is_logged_in', true);
          await _prefs?.setBool('is_firebase_linked', false);

          _updateState(AuthState(
            isLoggedIn: true,
            isFirebaseLinked: false,
            user: user,
            isLoading: false,
          ));
          return true;
        }
      }

      _updateState(_currentState.copyWith(
        isLoading: false,
        error: '登录失败: ${response.statusCode}',
      ));
      return false;
    } catch (e) {
      _updateState(_currentState.copyWith(
        isLoading: false,
        error: '登录失败: ${e.toString()}',
      ));
      return false;
    }
  }

  Future<String> _getDeviceId() async {
    final stored = _prefs?.getString('device_id');
    if (stored != null) return stored;

    final bytes = utf8.encode('chatbill_android_${DateTime.now().millisecondsSinceEpoch}');
    final deviceId = base64Encode(bytes).substring(0, 32);
    await _prefs?.setString('device_id', deviceId);
    return deviceId;
  }

  String? getAuthToken() => _prefs?.getString('auth_token');

  bool isLoggedIn() => _prefs?.getBool('is_logged_in') ?? false;

  bool isFirebaseLinked() => _prefs?.getBool('is_firebase_linked') ?? false;

  UserInfo? getCurrentUser() => _currentState.user;

  void clearError() {
    _updateState(_currentState.copyWith(error: null));
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await _firebaseAuth.signOut();
    } catch (_) {}

    await _prefs?.remove('auth_token');
    await _prefs?.remove('user_id');
    await _prefs?.remove('user_email');
    await _prefs?.remove('user_name');
    await _prefs?.remove('user_avatar');
    await _prefs?.remove('is_logged_in');
    await _prefs?.remove('is_firebase_linked');

    _updateState(const AuthState());
  }

  void _updateState(AuthState state) {
    _currentState = state;
    _authStateController.add(state);
  }

  void dispose() {
    _authStateController.close();
  }
}
