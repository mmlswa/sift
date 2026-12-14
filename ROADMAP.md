# 路线图（草案）

这是一个个人项目，方向由 issue 讨论决定。下面只是当前的优先顺序，不代表承诺的时间表；想改顺序就在 issue 里说。

## 接下来

- **跨平台构建脚本**：现在只有 `app/tools/build_release.ps1`（Windows / PowerShell），macOS 与 Linux 贡献者出包要自己拼 `flutter build` 参数。补一个 `Makefile` 或 `build.sh` 是新人最舒服的入口。
- **源目录扩容与校对**：`app/assets/sources/source_catalog.json` 目前 152 个源、20 个分类，中文源与英文源都还有空位；分类边界也需要人肉过一遍。
- **源目录校验进 CI**：用 `app/tools/build_source_catalog.py` 的规则做一致性检查（字段完整、URL 可达、分类合法），让新增源不再靠人工审。
- **文案 i18n**：把界面文案抽成 arb，为真正的多语言做准备；顺带能修掉长文案在窄屏上的溢出。
- **图片版式边界 case**：极端长图、低清图、加载失败的组合还没收敛完，欢迎带截图来报。

## 中期

- **iOS 版本**：目前只有 Android。iOS 需要 Mac 环境、证书和审核准备；讨论见 issue。
- **主题与阅读密度**：跟随系统深浅色之外的独立主题、字号与卡片密度。
- **F-Droid / IzzyOnDroid 上架**：RSS 阅读器的核心分发渠道，前提是 LICENSE 明确 + 可复现构建。
- **模型适配层**：现在默认 DeepSeek、兼容任意 OpenAI 接口；想把提示词与失败降级策略也做成可替换的。

## 长期 / 待讨论

- **可选云同步**：默认关闭，优先自托管，不引入必须登录的云端内容库。
- **平板与大屏版式**：双栏、侧边目录。
- **离线全文缓存**：把读过的正文留在本地，离线也能翻回去。

## 怎么参与

每个方向都对应 issue 标签。想认领就在对应 issue 下留言，维护者会把它指派给你；第一次参与建议从 `good first issue` 开始。提交之前请读 [CONTRIBUTING.md](CONTRIBUTING.md)。
