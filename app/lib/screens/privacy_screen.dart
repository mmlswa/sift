import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../services/settings.dart';
import '../theme.dart';
import '../widgets/page_frame.dart';

/// 首启隐私闸门。用户同意前不初始化信息流、不发起网络请求。
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  Future<void> _openUrl(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // 打不开链接时保留当前页，用户仍可阅读本地摘要。
    }
  }

  Future<void> _decline(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('不同意隐私政策'),
        content: const Text('Sift 需要在你同意后才能联网抓取内容。不同意将退出应用。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('再看一遍'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (leave == true) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: kPaper,
      body: SafeArea(
        child: PageFrame(maxWidth: kFormMaxWidth, child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 44, 28, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppInfo.displayName, style: theme.textTheme.displaySmall),
                    const SizedBox(height: 12),
                    Text(
                      '开始前，请阅读并同意隐私政策。',
                      style: siftText(size: 22, height: 1.35, color: kInk),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Sift 是本地优先的 RSS 阅读器。没有账号体系，不接入广告或行为分析 SDK。',
                      style:
                          siftText(size: 14.5, height: 1.75, color: kSecondary),
                    ),
                    const SizedBox(height: 28),
                    const _Point(
                      title: '只保存在本机',
                      body: '订阅源、关键词画像、收藏、稍后再看、字号和栏目设置都保存在本机，'
                          '由系统加密存储保护。',
                    ),
                    const _Point(
                      title: '什么时候联网',
                      body: '同意后才会拉取你订阅的 RSS、文章正文和封面，'
                          '请求直接发向各订阅源的公开地址，不经过本应用的服务器。',
                    ),
                    const _Point(
                      title: '不收集什么',
                      body: '不读取通讯录、位置、相册、设备标识，不接入推送 SDK，'
                          '不做用户画像上传，不向第三方出售数据。',
                    ),
                    const _Point(
                      title: '摘要来自源站',
                      body: '卡片上的摘要直接取自订阅源自带的摘要，不由本应用改写。'
                          '本版本不使用生成式模型，写作与推荐全部在本机完成。',
                    ),
                    const _Point(
                      title: '你的控制',
                      body: '可在设置里清空内容缓存、重置关键词画像；'
                          '卸载应用会删除本机数据。',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 18,
                      children: [
                        TextButton(
                          onPressed: () => _openUrl(AppInfo.privacyPolicyUrl),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: kAccent,
                            alignment: Alignment.centerLeft,
                          ),
                          child: const Text('查看完整隐私政策'),
                        ),
                        if (AppInfo.userAgreementUrl.isNotEmpty)
                          TextButton(
                            onPressed: () => _openUrl(AppInfo.userAgreementUrl),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: kAccent,
                              alignment: Alignment.centerLeft,
                            ),
                            child: const Text('用户协议'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '生效日期：${AppInfo.privacyVersion} · 版本 ${AppInfo.version}',
                      style:
                          siftText(size: 11.5, height: 1.6, color: kTertiary),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 20),
              decoration: const BoxDecoration(
                color: kPaper,
                border: Border(top: BorderSide(color: kHairline)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: () => AppSettings.instance.acceptPrivacy(),
                      child: const Text('同意并继续'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _decline(context),
                    style: TextButton.styleFrom(foregroundColor: kTertiary),
                    child: const Text('不同意，退出'),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: siftText(size: 14, weight: FontWeight.w600)),
          const SizedBox(height: 5),
          Text(body, style: siftText(size: 13, height: 1.8, color: kSecondary)),
        ],
      ),
    );
  }
}
