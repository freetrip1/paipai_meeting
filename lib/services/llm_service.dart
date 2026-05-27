import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LlmService {
  static const _endpoint =
      'https://open.bigmodel.cn/api/paas/v4/chat/completions';
  static const _kApiKey = 'glm_api_key';
  static const _kModel = 'glm_model';
  static const _defaultModel = 'glm-4-plus';

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kApiKey);
  }

  Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kApiKey, key.trim());
  }

  Future<String> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kModel) ?? _defaultModel;
  }

  Future<void> setModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kModel, model.trim());
  }

  Future<String> chat({
    required String systemPrompt,
    required List<Map<String, String>> userMessages,
    double temperature = 0.85,
  }) async {
    final key = await getApiKey();
    if (key == null || key.isEmpty) {
      throw const LlmException('请先在设置里填入智谱 GLM 的 API Key');
    }
    final model = await getModel();

    final body = jsonEncode({
      'model': model,
      'temperature': temperature,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        ...userMessages,
      ],
    });

    final resp = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 60));

    if (resp.statusCode != 200) {
      throw LlmException(
        'GLM 接口报错 ${resp.statusCode}: ${utf8.decode(resp.bodyBytes)}',
      );
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    final content = data['choices']?[0]?['message']?['content'];
    if (content is! String || content.isEmpty) {
      throw LlmException('GLM 返回为空: ${resp.body}');
    }
    return content.trim();
  }
}

class LlmException implements Exception {
  final String message;
  const LlmException(this.message);
  @override
  String toString() => message;
}
