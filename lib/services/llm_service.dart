import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'settings_repository.dart';

class LlmException implements Exception {
  final String message;
  const LlmException(this.message);
  @override
  String toString() => message;
}

/// 纯 HTTP 调用层：429/5xx/超时/网络错误指数退避重试 + 中文友好错误分类。
class LlmService {
  LlmService(this.settings, {http.Client? client})
      : _client = client ?? http.Client();

  final SettingsRepository settings;
  final http.Client _client;

  static const _endpoint =
      'https://open.bigmodel.cn/api/paas/v4/chat/completions';
  static const _maxRetries = 3;
  static const _timeout = Duration(seconds: 60);

  Future<String> chat({
    required String systemPrompt,
    required List<Map<String, String>> userMessages,
    double temperature = 0.85,
  }) async {
    final key = await settings.getApiKey();
    if (key == null || key.isEmpty) {
      throw const LlmException('请先在设置里填入智谱 GLM 的 API Key');
    }
    final model = await settings.getModel();

    final body = jsonEncode({
      'model': model,
      'temperature': temperature,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        ...userMessages,
      ],
    });
    final headers = {
      'Authorization': 'Bearer $key',
      'Content-Type': 'application/json',
    };

    LlmException? lastErr;
    for (int attempt = 0; attempt < _maxRetries; attempt++) {
      http.Response? resp;
      try {
        resp = await _client
            .post(Uri.parse(_endpoint), headers: headers, body: body)
            .timeout(_timeout);
      } on TimeoutException {
        lastErr = const LlmException('请求超时，网络可能不稳定');
      } on http.ClientException {
        lastErr = const LlmException('网络连接失败，请检查网络');
      } catch (_) {
        lastErr = const LlmException('网络异常，请稍后重试');
      }

      if (resp != null) {
        final code = resp.statusCode;
        if (code == 200) {
          try {
            final data = jsonDecode(utf8.decode(resp.bodyBytes));
            final content = data['choices']?[0]?['message']?['content'];
            if (content is String && content.trim().isNotEmpty) {
              return content.trim();
            }
            lastErr = const LlmException('模型返回为空，请重试');
          } on FormatException {
            lastErr = const LlmException('模型返回格式异常，请重试');
          }
        } else if (code == 401 || code == 403) {
          // 认证错误不重试，直接抛
          throw const LlmException('API Key 无效或无权限，请检查设置里的 Key');
        } else if (code == 429) {
          lastErr = const LlmException('请求过于频繁（限流），正在重试…');
        } else if (code >= 500) {
          lastErr = LlmException('智谱服务暂时不可用（$code），正在重试…');
        } else {
          // 其他 4xx 多为参数问题，不重试
          throw LlmException('接口报错 $code：${_briefBody(resp.bodyBytes)}');
        }
      }

      if (attempt < _maxRetries - 1) {
        await Future<void>.delayed(Duration(milliseconds: 400 * (1 << attempt)));
      }
    }
    throw lastErr ?? const LlmException('请求失败，请重试');
  }

  String _briefBody(List<int> bytes) {
    final s = utf8.decode(bytes, allowMalformed: true).trim();
    return s.length > 160 ? '${s.substring(0, 160)}…' : s;
  }
}
