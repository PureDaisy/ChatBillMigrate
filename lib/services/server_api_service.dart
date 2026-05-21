import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../data/models/bill_type.dart';
import '../data/models/parsed_bill_result.dart';
import '../data/models/category.dart';

class ServerApiService {
  final http.Client _client = http.Client();
  String _baseUrl = AppConfig.apiBaseUrl;
  String? _authToken;

  void setBaseUrl(String url) {
    _baseUrl = url;
  }

  void setAuthToken(String? token) {
    _authToken = token;
  }

  Map<String, String> _headers() {
    final h = <String, String>{
      'Content-Type': 'application/json',
    };
    if (_authToken != null) {
      h['Authorization'] = 'Bearer $_authToken';
    }
    return h;
  }

  Future<ParsedBillResult?> parseBill(String text) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/parse'),
            headers: _headers(),
            body: jsonEncode({'text': text}),
          )
          .timeout(AppConfig.httpTimeout);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final resultObj = json['result'] as Map<String, dynamic>?;

        if (resultObj != null) {
          final amount = (resultObj['amount'] as num?)?.toDouble() ?? 0.0;
          final categoryId = (resultObj['category_id'] as String?) ?? 'other';
          final description = (resultObj['description'] as String?) ?? '';
          final typeStr = (resultObj['type'] as String?) ?? 'EXPENSE';

          final billType = typeStr.toUpperCase() == 'INCOME' || typeStr.toUpperCase() == 'ASSET'
              ? BillType.income
              : BillType.expense;

          return ParsedBillResult(
            amount: amount,
            categoryId: categoryId,
            description: description,
            type: billType,
          );
        }
      }
      return _fallbackParse(text);
    } catch (e) {
      return _fallbackParse(text);
    }
  }

  Future<String?> generateAiSummary(Map<String, dynamic> stats) async {
    try {
      final payload = {
        'income': (stats['income'] as num?)?.toDouble() ?? 0.0,
        'expense': (stats['expense'] as num?)?.toDouble() ?? 0.0,
        'balance': (stats['balance'] as num?)?.toDouble() ?? 0.0,
        'topCategories': stats['topCategories'] ?? <String>[],
      };

      final response = await _client
          .post(
            Uri.parse('$_baseUrl/summary'),
            headers: _headers(),
            body: jsonEncode(payload),
          )
          .timeout(AppConfig.httpTimeout);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        if (json['success'] == true) {
          return json['summary'] as String?;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  ParsedBillResult? _fallbackParse(String text) {
    final amount = _extractAmount(text);
    final category = _guessCategory(text);
    final type = _guessType(text);

    if (amount > 0) {
      return ParsedBillResult(
        amount: amount,
        categoryId: category.id,
        description: text,
        type: type,
      );
    }
    return null;
  }

  double _extractAmount(String text) {
    final patterns = [
      RegExp(r'(\d+(?:\.\d{1,2})?)\s*(?:元|块|块人民币)'),
      RegExp(r'(?:花了|用了|消费|支出)\s*(\d+(?:\.\d{1,2})?)'),
      RegExp(r'(?:收入了|收到|入账)\s*(\d+(?:\.\d{1,2})?)'),
      RegExp(r'(?:工资|薪资|收入)\s*(\d+(?:\.\d{1,2})?)'),
      RegExp(r'(\d+(?:\.\d{1,2})?)'),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        return double.tryParse(match.group(1) ?? '') ?? 0.0;
      }
    }
    return 0.0;
  }

  Category _guessCategory(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('吃饭') ||
        lower.contains('餐饮') ||
        lower.contains('午餐') ||
        lower.contains('早餐') ||
        lower.contains('晚餐') ||
        lower.contains('外卖') ||
        lower.contains('餐厅') ||
        lower.contains('食堂') ||
        lower.contains('点餐') ||
        lower.contains('咖啡') ||
        lower.contains('奶茶')) {
      return Category.all.firstWhere((c) => c.id == 'food');
    }
    if (lower.contains('交通') ||
        lower.contains('打车') ||
        lower.contains('滴滴') ||
        lower.contains('地铁') ||
        lower.contains('公交') ||
        lower.contains('开车') ||
        lower.contains('加油') ||
        lower.contains('停车') ||
        lower.contains('租车') ||
        lower.contains('高铁') ||
        lower.contains('火车') ||
        lower.contains('飞机')) {
      return Category.all.firstWhere((c) => c.id == 'transport');
    }
    if (lower.contains('购物') ||
        lower.contains('买') ||
        lower.contains('网购') ||
        lower.contains('淘宝') ||
        lower.contains('京东') ||
        lower.contains('拼多多') ||
        lower.contains('衣服') ||
        lower.contains('鞋') ||
        lower.contains('包') ||
        lower.contains('化妆品') ||
        lower.contains('护肤品')) {
      return Category.all.firstWhere((c) => c.id == 'shopping');
    }
    if (lower.contains('娱乐') ||
        lower.contains('游戏') ||
        lower.contains('电影') ||
        lower.contains('唱歌') ||
        lower.contains('旅游') ||
        lower.contains('健身') ||
        lower.contains('ktv') ||
        lower.contains('酒吧') ||
        lower.contains('门票') ||
        lower.contains('演出')) {
      return Category.all.firstWhere((c) => c.id == 'entertainment');
    }
    if (lower.contains('医疗') ||
        lower.contains('医院') ||
        lower.contains('买药') ||
        lower.contains('看病') ||
        lower.contains('医保') ||
        lower.contains('诊所') ||
        lower.contains('牙医') ||
        lower.contains('体检')) {
      return Category.all.firstWhere((c) => c.id == 'medical');
    }
    if (lower.contains('账单') ||
        lower.contains('水费') ||
        lower.contains('电费') ||
        lower.contains('燃气') ||
        lower.contains('话费') ||
        lower.contains('宽带') ||
        lower.contains('房租') ||
        lower.contains('物业')) {
      return Category.all.firstWhere((c) => c.id == 'bill');
    }
    if (lower.contains('工资') ||
        lower.contains('薪资') ||
        lower.contains('奖金') ||
        lower.contains('收入') ||
        lower.contains('佣金') ||
        lower.contains('提成')) {
      return Category.all.firstWhere((c) => c.id == 'salary');
    }
    if (lower.contains('资产') ||
        lower.contains('理财') ||
        lower.contains('存款') ||
        lower.contains('基金') ||
        lower.contains('股票') ||
        lower.contains('储蓄') ||
        lower.contains('投资') ||
        lower.contains('债券')) {
      return Category.all.firstWhere((c) => c.id == 'asset');
    }
    return Category.all.firstWhere((c) => c.id == 'other');
  }

  BillType _guessType(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('收入') ||
        lower.contains('收到') ||
        lower.contains('工资') ||
        lower.contains('入账') ||
        lower.contains('奖金') ||
        lower.contains('提成') ||
        lower.contains('分红') ||
        lower.contains('利息')) {
      return BillType.income;
    }
    return BillType.expense;
  }
}
