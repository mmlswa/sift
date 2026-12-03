import 'package:flutter/material.dart';

import '../models/model_config.dart';
import '../services/api_client.dart';
import '../services/key_store.dart';
import 'feed_screen.dart';

/// 首次启动只做一件事：配置自己的模型。不填问卷、不选兴趣。
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _apiKeyCtrl = TextEditingController();
  final _baseUrlCtrl = TextEditingController(text: ModelConfig.defaultBaseUrl);
  final _modelCtrl = TextEditingController(text: ModelConfig.defaultModel);

  final _api = ApiClient();
  bool _testing = false;
  bool _obscure = true;
  String? _testMessage;
  bool _testOk = false;

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _baseUrlCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  ModelConfig get _config => ModelConfig(
        baseUrl: _baseUrlCtrl.text.trim(),
        apiKey: _apiKeyCtrl.text.trim(),
        model: _modelCtrl.text.trim(),
      );

  Future<void> _test() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    final result = await _api.testModel(_config);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testOk = result.ok;
      _testMessage = result.ok
          ? '接口可用${result.latencyMs != null ? '（${result.latencyMs} ms）' : ''}'
          : result.message;
    });
  }

  Future<void> _saveAndEnter() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await KeyStore.instance.save(_config);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => FeedScreen(config: _config)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 48, 28, 40),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sift', style: theme.textTheme.displaySmall),
                const SizedBox(height: 10),
                Text(
                  '先配置你自己的模型，之后打开即阅读。\n不需要选兴趣，也不填问卷。',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 36),
                Text('模型配置', style: theme.textTheme.labelSmall),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _apiKeyCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    hintText: 'sk-...',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? '请填写 API Key' : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _baseUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'API Base URL',
                    helperText: '支持任意 OpenAI 兼容接口',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (value.isEmpty) return '请填写接口地址';
                    if (!value.startsWith('http')) return '接口地址需以 http 开头';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _modelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Model',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? '请填写模型名称' : null,
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: _testing ? null : _test,
                      child: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('测试接口'),
                    ),
                    const SizedBox(width: 14),
                    if (_testMessage != null)
                      Expanded(
                        child: Text(
                          _testMessage!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: _testOk ? const Color(0xFF2F6E4F) : theme.colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _saveAndEnter,
                    child: const Text('开始阅读'),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'API Key 保存在本机 Keychain / Keystore，不会明文上传到服务器，也不会写入日志。\n'
                  '模型调用可能产生费用，费用由你的模型服务商结算。发送给模型服务商的内容包含文章摘录和你的兴趣画像。',
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12.5, height: 1.7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
