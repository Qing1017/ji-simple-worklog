# 在 iPhone 上安装「极简记工时」（无 Mac，免费 Apple ID）

> 结论：这台 Windows 电脑无法编译 iOS 包；iOS 必须在 macOS + Xcode 上编译。
> 没有 Mac 时的最省事方案是：**GitHub Actions 的 macOS 机器编译出未签名 IPA → Windows 上用 Sideloadly 以你的免费 Apple ID 签名安装**。
> 免费 Apple ID 的限制：证书 **7 天**过期，到期需要重新签名（数据不会丢）；同时最多 3 个自签 App。

---

## 一、准备

| 需要 | 说明 |
| --- | --- |
| GitHub 账号 | 免费即可；私有仓库也能用 Actions（免费额度 2000 分钟/月，macOS 按 10 倍折算，够构建几十次） |
| Windows 电脑 | 已安装 iTunes 或 Apple Devices（用于驱动与信任，**不要**用 Microsoft Store 版 iTunes） |
| iPhone | iOS 15 及以上；数据线 |
| 免费 Apple ID | 开启双重认证；Sideloadly 会要一个“App 专用密码” |

---

## 二、让 GitHub 帮你编译

1. 把 `ji_simple_worklog` 整个目录推到 GitHub（`.github/workflows/ios-unsigned.yml` 会一起上传）：
   ```bash
   cd ji_simple_worklog
   git init
   git add .
   git commit -m "init"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/ji_simple_worklog.git
   git push -u origin main
   ```
2. 打开仓库 → **Actions** → 左侧 **Build unsigned iOS IPA** → **Run workflow**。
3. 等待约 10–20 分钟（首次要装 Flutter 和 CocoaPods 缓存）。绿勾后进入该次运行，页面底部 **Artifacts** 下载 `Runner-unsigned-ipa`。
4. 解压得到 `Runner-unsigned.ipa`。

> 如果 Actions 页面提示需要开启工作流，点一下 “I understand my workflows, go ahead and enable them”。

---

## 三、Windows 上签名安装

1. 安装 **Sideloadly**（https://sideloadly.io），并安装 Apple 官方的 **Apple Devices**（或 iTunes 经典版）。
2. iPhone 用数据线连电脑，手机上点「信任此电脑」。
3. 打开 Sideloadly：
   - **IPA** 选择 `Runner-unsigned.ipa`；
   - **Apple ID** 填你的 Apple ID；
   - 点 **Start**，输入 Apple ID 密码；
   - 若开了双重认证，会要求输入验证码；也可以先在 appleid.apple.com 生成「App 专用密码」填进去。
4. 首次安装会提示 **Bundle ID 冲突**（因为 `com.jijian.jiSimpleWorklog` 可能已被占用）：在 Sideloadly 的 **Bundle ID** 框里改成唯一值，例如：
   ```
   com.<你的名字拼音>.jiworklog
   ```
5. 安装完成后，iPhone 上：
   - 设置 → 通用 → **VPN 与设备管理** → 开发者 App → 信任你的 Apple ID；
   - iOS 16+ 还需要：设置 → 隐私与安全性 → **开发者模式** 打开并重启手机。
6. 桌面出现「极简记工时」即可使用。

---

## 四、7 天续签

免费证书 7 天过期，App 会打不开（提示“无法验证 App”）。续签方式：

- **Sideloadly**：重新把同一个 IPA 拖进去、Start 一次即可覆盖安装，**本地数据保留**；
- **AltStore**（可选）：电脑装 AltServer，手机装 AltStore，同一 Wi-Fi 下自动续签，省得每周手动。

> 注意：不要卸载 App 再装，卸载会连同 SQLite 数据一起删掉。需要长期留存请先用「我的 → 数据管理 → 导出备份」。
> WebDAV 密码存在 iOS Keychain，卸载重装后需要重新填一次。

---

## 五、已知注意事项

- iOS 版本要求：`IPHONEOS_DEPLOYMENT_TARGET = 15.0`（`ios/Runner.xcodeproj`）。
- 显示名已是「极简记工时」（`ios/Runner/Info.plist` 的 `CFBundleDisplayName`）。
- 插件均已支持 iOS：`sqlite3_flutter_libs`、`flutter_secure_storage`（Keychain）、`share_plus`、`file_selector`、`path_provider`；`image_picker` 已移除。
- 云端编译产物是**未签名**的，不能直接安装，必须经过 Sideloadly/AltStore/Xcode 之一签名。
- 若构建失败，优先看 Actions 日志里的 `pod install` 或 `Xcode build` 段；常见原因是 Flutter 版本与 Xcode 不匹配，可把 workflow 里的 `flutter-version` 改成 `3.50.1` 之外的其他 stable。

---

## 六、替代方案（不想用 GitHub）

1. **租云 Mac**（MacinCloud / MacStadium，约 $1/小时）：远程桌面里装 Xcode，按 `flutter build ios` + Xcode Run 直装，1 小时内完成；免费 Apple ID 同样 7 天。
2. **Codemagic 免费额度**（500 分钟/月）：同样只能产出未签名 IPA，仍需 Sideloadly 签名。
3. 不建议购买淘宝/闲鱼的共享证书或企业证书：随时被吊销，App 直接打不开。