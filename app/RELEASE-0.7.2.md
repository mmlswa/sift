# Sift 0.7.2 交付说明

## 分发包

- APK：`Sift-0.7.2.apk`
- 大小：53,554,830 bytes
- SHA256：`05617803F25D72DF475ED761831459558B651C6962DEE9AB7C6513DCFA36ED14`
- CDN：https://aka.doubaocdn.com/s/xJ0el8QzrH

## 免配置

- 安装包内置 DeepSeek Key、`https://api.deepseek.com`、`deepseek-flash`。
- 全新安装启动直接进入信息流，不出现模型地址/Key 配置页。
- 用户手动保存的模型配置仍优先于内置配置。
- Key 只存在于 APK 和系统安全存储，不写入 Git 仓库。
- 提醒：任何拿到 APK 的人都能提取内置 Key；如需公开分发，建议换成受限额度 Key。

## 首页配图

- 最终 8 条推荐 + 6 条探索，共 14 条；本次真机实测 14/14 有封面（100%）。
- 排序器给推荐前 7 条、探索前 5 条设置图片优先配额，候选窗 24 条先补原文页封面，再定最终版面。
- 封面抓取最多 8 路并发、5 秒超时，失败才回退无图。

## 模型链路

- 真机日志：`Sift curate ok: 10+8`，HTTP 200，`finish=stop`，23 秒。
- `max_tokens: 16000`、`reasoning_effort: low`、超时 120 秒；避免推理 token 挤占输出导致 JSON 截断。
- 31 项 Flutter 测试全部通过；`flutter analyze` 仅 9 条 `material.dart` deprecated info。

## 验收截图

- `v072_final_home.png`：安装后直接进入信息流，首卡大图 + 模型改写标题/摘要/理由。
- `v072_final_settings.png`：设置页显示 `deepseek-flash`、`https://api.deepseek.com`、源库 152（20 类）、排序池 24、推荐 8、探索 6。
