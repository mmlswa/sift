# Sift HarmonyOS 0.8.3 运行时验证

**日期：2026-12-09**
**设备：DevEco `SiftNext` 模拟器，HarmonyOS 7.0.0，API 26，x86_64**
**包：`dist/Sift-0.8.3-ohos-x64-debug.hap`（带 `SIFT_LOCAL=true`，未签名）**

## 连接与解锁

模拟器的 HDC 端口必须在 `10000–16555`，`5555` 会被拒绝：

```powershell
& 'D:\Program Files\Huawei\DevEco Studio\tools\emulator\Emulator.exe' `
  -start SiftNext -hdcPort 12580 -noWindow

$hdc = 'D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc tconn 127.0.0.1:12580
& $hdc list targets
```

开发者模式不会自动解锁。先唤醒再上滑：

```powershell
& $hdc shell power-shell wakeup
& $hdc shell uitest uiInput swipe 600 2200 600 500 500
```

## 安装与启动

```powershell
& $hdc install -r 'D:\dev\sift-demo\dist\Sift-0.8.3-ohos-x64-debug.hap'
& $hdc shell aa start -a EntryAbility -b com.sift.sift
```

## 已验证

截图保留在本机 `D:\dev\sift-demo\dist\`，未提交到仓库。

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| 首启隐私页 | 通过 | `dist/ohos-083-privacy.jpeg` |
| 同意后进入信息流 | 通过 | `dist/ohos-083-feed.jpeg` |
| AI 摘要标识 | 通过，卡片显示“AI 摘要” | `dist/ohos-083-feed.jpeg` |
| 设置页 / 模型卡片 | 通过 | `dist/ohos-083-settings-screen.jpeg` |
| Asset Store 保存 | 通过；写入后应用私有目录没有 `key_store.json` | `dist/ohos-083-keystore-saved.jpeg` |
| 进程重启后读取 | 通过；强制停止并重启后，设置页仍显示“使用本机 Key”，弹窗回填 16 位掩码 Key | `dist/ohos-083-keystore-saved.jpeg` |
| Asset Store 清除 | 通过；清空 Key 保存后显示“尚未配置 Key” | `dist/ohos-083-keystore-cleared.jpeg` |
| 无明文残留 | 通过；`grep -R SIFT_TEST_KEY_083` 在 `files/`、`preferences/` 无结果，也没有 `*key*` 文件 | 命令行记录 |

测试 Key 为假值 `SIFT_TEST_KEY_083`，没有发起真实模型请求。

## 复现保存/读取/清除

1. 设置 → 模型卡片“修改” → 模型 Key 填入 `SIFT_TEST_KEY_083` → 保存。
2. 检查沙箱：

```powershell
& $hdc shell "find /data/app/el2/100/base/com.sift.sift -maxdepth 5 -type f | grep -E 'key|settings'"
& $hdc shell "grep -R 'SIFT_TEST_KEY_083' /data/app/el2/100/base/com.sift.sift/files /data/app/el2/100/base/com.sift.sift/preferences 2>/dev/null"
```

预期：只有 `settings.json` 等普通文件，没有 `key_store.json`，也没有明文 Key。

3. 杀进程再启动，设置页应显示“使用本机 Key”。
4. 再次“修改”，清空 Key 并保存，设置页应显示“尚未配置 Key”。

## 仍未验证

- arm64 真机（Mate/Pura，HarmonyOS 6/7）安装与回归。
- 华为发布证书签名的 `.app` 与 AppGallery 云测试。
- 深色模式、字体缩放、返回手势的逐项走查。
- 真实模型 Key 的 AI 排序/摘要请求（本轮只验证安全存储，不发外部请求）。
