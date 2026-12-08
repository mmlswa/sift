# Sift 0.7.2

- 安装包内置 DeepSeek Key、`https://api.deepseek.com`、`deepseek-flash`，全新安装直接进入信息流，不再要求配置。
- 首页 8 推荐 + 6 探索；本次真机实测 14/14 条有封面（100%）。推荐前 7 条、探索前 5 条优先有图，候选窗 24 条先补原文页封面。
- 模型实测 `10+8`，`max_tokens: 16000`、`reasoning_effort: low`，避免推理 token 挤占 JSON 输出。
- 31 项测试通过；APK SHA256 `05617803F25D72DF475ED761831459558B651C6962DEE9AB7C6513DCFA36ED14`。
- Key 在 APK 内，任何拿到安装包的人都能提取；公开分发请换用受限额度 Key。
