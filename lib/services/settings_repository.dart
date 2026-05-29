import 'package:shared_preferences/shared_preferences.dart';

/// 配置存储：API key / 模型。从 LlmService 拆出，职责单一。
class SettingsRepository {
  static const _kApiKey = 'glm_api_key';
  static const _kModel = 'glm_model';
  static const defaultModel = 'glm-4-plus';

  Future<String?> getApiKey() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kApiKey);
  }

  Future<void> setApiKey(String key) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kApiKey, key.trim());
  }

  Future<String> getModel() async {
    final p = await SharedPreferences.getInstance();
    final m = p.getString(_kModel);
    return (m == null || m.isEmpty) ? defaultModel : m;
  }

  Future<void> setModel(String model) async {
    final p = await SharedPreferences.getInstance();
    final m = model.trim();
    await p.setString(_kModel, m.isEmpty ? defaultModel : m);
  }
}
