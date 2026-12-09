import 'package:flutter/material.dart';

import '../models/model_config.dart';
import '../services/key_store.dart';
import '../services/model_feed.dart';
import '../services/settings.dart';
import '../theme.dart';
import 'feed_screen.dart';

/// 首次启动：只填可选的模型 API，不填任何服务地址、隧道或端口。
///
/// 不填 Key 时使用本地关键词排序；内容抓取直接访问各 RSS 源。
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _apiKeyCtrl = TextEditingController();
  final _baseUrlCtrl = TextEditingController(text: ModelConfig.defaultBaseUrl);
  final _modelCtrl = TextEditingController(text: ModelConfig.defaultModel);

  bool _testing = false;
  bool _obscure = true;
  bool _testOk = false;
  String? _testMessage;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await KeyStore.instance.load();
    if (saved == null || !mounted) return;
    setState(() {
      _apiKeyCtrl.text = saved.apiKey;
      _baseUrlCtrl.text = saved.baseUrl;
      _modelCtrl.text = saved.model;
    });
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _baseUrlCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  void _setMessage(String message, {required bool ok}) {
    if (!mounted) return;
    setState(() {
      _testMessage = message;
      _testOk = ok;
    });
  }

  Future<void> _test() async {
    final key = _apiKeyCtrl.text.trim();
    if (key.isEmpty) {
      _setMessage('先填模型 Key', ok: false);
      return;
    }
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    try {
      final config = ModelConfig(
        baseUrl: _baseUrlCtrl.text.trim().isEmpty
            ? ModelConfig.defaultBaseUrl
            : _baseUrlCtrl.text.trim(),
        apiKey: key,
        model: _modelCtrl.text.trim().isEmpty
            ? ModelConfig.defaultModel
            : _modelCtrl.text.trim(),
      );
      final reply = await ModelFeed().testModel(config);
      _setMessage('模型可用 · $reply', ok: true);
    } catch (e) {
      _setMessage(e is FormatException ? e.message : '模型连不上，检查地址和网络',
          ok: false);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _saveAndEnter() async {
    final key = _apiKeyCtrl.text.trim();
    if (key.isEmpty) {
      await _skip();
      return;
    }
    try {
      await KeyStore.instance.save(
        ModelConfig(
          baseUrl: _baseUrlCtrl.text.trim().isEmpty
              ? ModelConfig.defaultBaseUrl
              : _baseUrlCtrl.text.trim(),
          apiKey: key,
          model: _modelCtrl.text.trim().isEmpty
              ? ModelConfig.defaultModel
              : _modelCtrl.text.trim(),
        ),
      );
    } catch (_) {
      _setMessage('Key 保存失败，可先跳过，用本地排序进入', ok: false);
      return;
    }
    await AppSettings.instance.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const FeedScreen()),
    );
  }

  /// 不填 Key 也能完成首启，审核员和普通用户都能直接看到首页。
  Future<void> _skip() async {
    await AppSettings.instance.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const FeedScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: kPaper,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 44, 28, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sift', style: theme.textTheme.displaySmall),
              const SizedBox(height: 12),
              Text(
                '一个安静的信息流。\n模型 API 是可选项：填了用 AI 排序和摘要，不填也能按本地规则阅读。',
                style: siftText(size: 16, height: 1.7, color: kSecondary),
              ),
              const SizedBox(height: 40),
              Text('模型 API（可选）', style: theme.textTheme.labelSmall),
              const SizedBox(height: 12),
              TextField(
                controller: _baseUrlCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '模型 API 地址',
                  hintText: 'https://api.deepseek.com',
                  helperText: 'OpenAI 兼容接口，只填网络地址',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _modelCtrl,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '模型名称',
                  hintText: 'deepseek-flash',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: '模型 Key',
                  hintText: 'sk-...',
                  helperText: '不填也能用本地排序；Key 只保存在本机',
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 20),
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
                        : const Text('测试模型'),
                  ),
                  const SizedBox(width: 14),
                  if (_testMessage != null)
                    Expanded(
                      child: Text(
                        _testMessage!,
                        style: siftText(
                          size: 12.5,
                          height: 1.5,
                          color: _testOk
                              ? const Color(0xFF2F6E4F)
                              : theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 34),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _saveAndEnter,
                  child: const Text('保存并开始'),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: TextButton(
                  onPressed: _skip,
                  style: TextButton.styleFrom(foregroundColor: kSecondary),
                  child: const Text('先不配置，用本地排序进入'),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '内容由本机按关键词检索，交给你填的在线模型挑选后保存在本地，不需要填任何服务地址。'
                '模型调用可能产生费用，由你的模型服务商结算。',
                style: siftText(size: 12, height: 1.75, color: kTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
