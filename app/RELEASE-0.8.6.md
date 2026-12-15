# Sift 轻读 0.8.6（HarmonyOS）

> 2026-12-14。版本 `0.8.6` / build 26，包名 `com.sift.sift`。
> 定位：0.8.5 预审前撤审，修掉最后一处口径与排印问题后重新提交。

## 一、这一版改了什么

| 问题 | 处置 |
| --- | --- |
| 隐私门禁页标题写死 `Sift`，与后台应用名「Sift 轻读」不一致 | `privacy_screen.dart` 改用 `AppInfo.displayName` |
| 门禁页「你的控制」仍写「清除模型 Key」，与「已关闭生成式 AI 摘要」自相矛盾 | 删除该句，只保留清除阅读缓存 |
| 英文标题 `Xbox’s` 在 NotoSansSC 下排成 `Xbox’ s`（弯引号走全角字形） | 新增 `lib/services/typography.dart` 的 `fixApostrophes`，在 `DigestItem.fromJson` / `.demo` 入口拉直西文弯引号，正文段落同样处理；中文 `“ ”` 不动 |

## 二、验证

- `flutter analyze`：无问题。
- `flutter test`：88 项通过（新增 `test/typography_test.dart`、`test/setup_screen_test.dart`）。
- x64 模拟器（0.8.6 debug + `SIFT_LOCAL`）：首启门禁页标题为「Sift 轻读」；探索页标题显示 `Xbox's next Halo game is being built by Fortnite and C…`，不再有多余空隙。

## 三、出包与签名

```powershell
flutter build hap --release --target-platform ohos-arm64
java -jar hap-sign-tool.jar sign-app ... -inFile <unsigned.hap> -outFile <signed.hap>
# 复制成 entry-default.hap，与 pack.info、pac.json 放同一目录
java -jar app_packing_tool.jar --mode app --hap-path entry-default.hap --pack-info-path pack.info --out-path <unsigned.app>
java -jar hap-sign-tool.jar sign-app ... -inFile <unsigned.app> -outFile Sift-0.8.6-ohos-arm64-release.app
java -jar hap-sign-tool.jar verify-app -inFile Sift-0.8.6-ohos-arm64-release.app
```

- `.app`：`dist/Sift-0.8.6-ohos-arm64-release.app`，12,884,851 字节，SHA256 `189569F5DE59FEDA21F4C5041CE330183C8CAD556864C97AC24083F488E058B2`。
- 上传 AGC 后合法性「已达标」，包名/版本识别为 `com.sift.sift` `0.8.6（26）`。

## 四、AGC 侧动作

1. 撤销 0.8.5 审核（状态「已撤销上架」）。
2. 软件包管理上传 0.8.6 `.app`（使用场景「测试和正式上架」）。
3. 版本页「发布版本 → 去选择」切到 0.8.6。
4. 应用介绍截图：删除三张 0.8.3 时期竖图（首图文案为「模型可选，摘要可控」，与当前口径冲突），重传四张现场截图。
   - 尺寸要求 9:16 且 ≥1080×1920；模拟器原图 1256×2760 会被拒（「图片尺寸不符合要求」），需先裁成 9:16 再缩放到 1080×1920。
5. 保存草稿 → 智能预检「预检通过，请提交审核」→ 发布信息确认（`0.8.6(26)`、简体中文、发布范围）→ 提交。
6. 当前状态：**0.8.6 预审中**（预审 30–40 分钟，通过后自动转正式审核）。

## 五、提交时后台字段（沿用 0.8.5 已填内容）

- 应用名称：`Sift 轻读`；一句话简介：`本地优先的安静RSS阅读器`（13/17）。
- 隐私声明：隐私托管 →「Sift 轻读隐私政策」（协议 ID `2105061217843299712`）。
- AI 生成合成服务：不涉及。隐私标签：不收集个人信息。
- 备案信息：APP 服务器不在中国大陆（应用无服务端，数据全在本机）。
- 审核信息：不需登录，无测试账号；备注说明「无注册登录、无密钥功能、摘要均为源站原文、隐私政策走华为托管」。
- 客服：17370426007 / 3110537424@qq.com。

## 六、仍待办

- 软件包管理里保留一条 0.8.5 时期的 996 解析失败记录（历史试包，未删）。
- APP 备案（工信部，1–2 周）未办，本轮以「服务器不在中国大陆」通过校验，正式合规仍需补。
- GitHub `ohos/flutter-3.44` 推送仍被本机网络阻断。
