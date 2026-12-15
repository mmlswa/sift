import 'package:flutter/material.dart';

import '../app_info.dart';
import '../models/model_config.dart';
import '../services/key_store.dart';
import '../services/model_feed.dart';
import '../services/settings.dart';
import '../theme.dart';
import '../widgets/page_frame.dart';
import 'feed_screen.dart';

/// 首次启动。当前送审版本不配置模型：一页说明，一个按钮进入。
/// 如需恢复模型配置，把 AppInfo.aiSummaryEnabled 改回 true 即可。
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
    if (AppInfo.aiSummaryEnabled) _loadSaved();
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
      await _enter();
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
    await _enter();
  }

  /// 不配置任何东西也能完成首启，审核员和普通用户都能直接看到首页。
  Future<void> _enter() async {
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
        child: PageFrame(
          maxWidth: kFormMaxWidth,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 44, 28, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppInfo.displayName, style: theme.textTheme.displaySmall),
                const SizedBox(height: 12),
                Text(
                  '一个安静的信息流。\n订阅源、排序与摘要全部在本机完成，不需要注册，也不需要填任何密钥。',
                  style: siftText(size: 16, height: 1.7, color: kSecondary),
                ),
                const SizedBox(height: 36),
                if (!AppInfo.aiSummaryEnabled) ...[
                  Text('怎么开始', style: theme.textTheme.labelSmall),
                  const SizedBox(height: 12),
                  const _Step(
                    index: '1',
                    title: '直接进入',
                    body: '首次打开带有 152 个随包订阅源，按系统语言偏好先排好一版。',
                  ),
                  const _Step(
                    index: '2',
                    title: '按兴趣收窄',
                    body: '在「设置 → 关键词」里加几个词，本机按词权重调整顺序。',
                  ),
                  const _Step(
                    index: '3',
                    title: '随时可清',
                    body: '缓存、关键词画像、收藏都在本机，设置里可一键清除。',
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _enter,
                      child: const Text('开始阅读'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '本版本不使用生成式模型：标题、摘要与链接都来自订阅源原文。',
                    style: siftText(size: 12, height: 1.75, color: kTertiary),
                  ),
                ] else ...[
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
                        tooltip: _obscure ? '显示密钥' : '隐藏密钥',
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
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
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
                      onPressed: _enter,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.index, required this.title, required this.body});

  final String index;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kInk,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              index,
              style: siftText(size: 11.5, color: Colors.white, height: 1.1),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: siftText(size: 14, weight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(body,
                    style:
                        siftText(size: 12.5, height: 1.7, color: kSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
