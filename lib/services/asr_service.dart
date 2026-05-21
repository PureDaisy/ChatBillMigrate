import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../data/models/bill_type.dart';

enum AsrState {
  idle,
  connecting,
  connected,
  listening,
  result,
  error,
}

class AsrResult {
  final String? text;
  final String? error;
  final String? billId;
  final double? billAmount;
  final String? billDescription;
  final String? billCategoryId;
  final String? billType;
  final int? billTimestamp;

  const AsrResult({
    this.text,
    this.error,
    this.billId,
    this.billAmount,
    this.billDescription,
    this.billCategoryId,
    this.billType,
    this.billTimestamp,
  });
}

class AsrService {
  final http.Client _client = http.Client();

  String _language = 'zh-CN';
  String? _authToken;
  String _baseUrl = AppConfig.apiBaseUrl;

  final _asrStateController = StreamController<AsrState>.broadcast();
  final _asrResultController = StreamController<AsrResult?>.broadcast();

  Stream<AsrState> get asrStateStream => _asrStateController.stream;
  Stream<AsrResult?> get asrResultStream => _asrResultController.stream;

  void setLanguage(String language) {
    _language = language;
  }

  void setAuthToken(String? token) {
    _authToken = token;
  }

  void setBaseUrl(String url) {
    _baseUrl = url;
  }

  Future<AsrResult> recognize(Uint8List audioBytes) async {
    _asrStateController.add(AsrState.connecting);

    try {
      _asrStateController.add(AsrState.connected);

      final request = http.Request('POST', Uri.parse('$_baseUrl/asr'));
      request.headers['Content-Type'] = 'audio/wav';
      if (_authToken != null) {
        request.headers['Authorization'] = 'Bearer $_authToken';
      }
      request.bodyBytes = audioBytes;

      final streamedResponse = await _client.send(request).timeout(AppConfig.asrTimeout);
      final body = await streamedResponse.stream.bytesToString();

      _asrStateController.add(AsrState.listening);

      if (streamedResponse.statusCode == 200 && body.isNotEmpty) {
        final jsonResponse = jsonDecode(body) as Map<String, dynamic>;
        final text = (jsonResponse['text'] as String?) ?? '';

        final billJson = jsonResponse['bill'] as Map<String, dynamic>?;

        _asrStateController.add(AsrState.result);

        final result = AsrResult(
          text: text.isEmpty ? null : text,
          error: null,
          billId: billJson?['id'] as String?,
          billAmount: (billJson?['amount'] as num?)?.toDouble(),
          billDescription: billJson?['description'] as String?,
          billCategoryId: billJson?['category_id'] as String?,
          billType: billJson?['type'] as String?,
          billTimestamp: billJson?['timestamp'] as int?,
        );

        _asrResultController.add(result);
        return result;
      } else {
        _asrStateController.add(AsrState.error);
        String errorMsg;
        if (streamedResponse.statusCode == 403) {
          try {
            final json = jsonDecode(body) as Map<String, dynamic>;
            errorMsg = (json['detail'] as String?) ?? body;
          } catch (_) {
            errorMsg = body;
          }
        } else {
          errorMsg = 'ASR request failed: ${streamedResponse.statusCode}';
        }
        final result = AsrResult(text: null, error: errorMsg);
        _asrResultController.add(result);
        return result;
      }
    } on TimeoutException {
      _asrStateController.add(AsrState.error);
      final result = AsrResult(text: null, error: 'ASR request timeout');
      _asrResultController.add(result);
      return result;
    } catch (e) {
      _asrStateController.add(AsrState.error);
      final result = AsrResult(text: null, error: e.toString());
      _asrResultController.add(result);
      return result;
    }
  }

  void reset() {
    _asrStateController.add(AsrState.idle);
    _asrResultController.add(null);
  }

  void close() {
    reset();
    _asrStateController.close();
    _asrResultController.close();
  }
}
