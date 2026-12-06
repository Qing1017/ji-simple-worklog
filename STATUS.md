# 当前进度（2026-11-22 21:25 保存）

## 一句话
App 代码已全部写完并通过静态检查；**APK 还没构建出来**，卡在 Gradle 下载 Android 构建依赖（dl.google.com 超时）。

## 位置
- 工程：`C:\Users\ing\Documents\deepseek-harness\default-workspace\ji_simple_worklog`
- 源码快照：`C:\Users\ing\Documents\deepseek-harness\default-workspace\ji_simple_worklog_source.zip`（不含 build/.dart_tool）
- 工具链：Flutter 3.50.1（D:/dev/flutter）、JDK 17（D:/dev/jdk17）、Android SDK 36（D:/dev/android-sdk）
- Gradle 缓存：D:/dev/gradle

## 已完成
1. 工具链从零装好，`flutter doctor` 除 licenses 外全绿。
2. `flutter create` 生成 android/ios 脚手架。
3. 业务代码全部落盘并通过 `flutter analyze`：0 error（26 条 info 均为 Flutter 3.50 的 material 弃用提示）。
   - 5 个 Tab：工时首页（双色块日历 + 农历 + 汇总卡）、统计（15 项 + 双环形 + 双折线）、薪水、补扣、我的。
   - 计时器（时间戳落库可恢复）、补记表单、日详情、主题色 8 色、背景图复制到 App 私有目录。
4. `dart run build_runner build` 已生成 `app_database.g.dart`。
5. `flutter pub get` 成功（riverpod/drift/fl_chart/image_picker/lunar 等）。
6. 已给项目 `android/settings.gradle.kts`、`android/build.gradle.kts` 以及 Flutter SDK 自带的 `flutter_tools/gradle/settings.gradle.kts` 加阿里云 Maven 镜像。

## 卡点
- `flutter build apk --release` 失败在：`Could not download builder-9.1.1.jar (com.android.tools.build:builder)`，来源 `https://dl.google.com/...`，Read timed out。
- 第 3 次构建（已加镜像）运行 15 分钟无任何输出、Gradle 缓存 20 分钟内 0 个新 jar，按用户要求已停止。
- 没有生成任何 APK 或 intermediates。

## 恢复构建
```bash
export JAVA_HOME='D:/dev/jdk17' ANDROID_HOME='D:/dev/android-sdk' ANDROID_SDK_ROOT='D:/dev/android-sdk' GRADLE_USER_HOME='D:/dev/gradle'
export PATH="/d/dev/flutter/bin:/d/dev/jdk17/bin:$PATH"
cd /c/Users/ing/Documents/deepseek-harness/default-workspace/ji_simple_worklog
flutter build apk --release --verbose
```

## 备选方案
- A：先把 AGP 9.x 依赖用镜像预先灌入 Gradle 缓存，再离线构建；或把 AGP 降到 8.x（需同时降 Kotlin/compileSdk）。
- B：把 `ji_simple_worklog_source.zip` 拿到有 Android Studio 的电脑上直接 `flutter build apk`。
- C：继续在本机重试（只差依赖下载）。
## 2026-11-22 22:19 APK 构建成功
- 产物：build/app/outputs/flutter-apk/app-release.apk（55.9MB，universal：arm64-v8a/armeabi-v7a/x86_64）
- 交付副本：workspace/极简记工时-1.0.0.apk、D:/dev/极简记工时-1.0.0.apk
- package com.jijian.ji_simple_worklog，label 极简记工时，debug 签名（可安装测试）
- 关键修复：仓库全换阿里云（android/settings.gradle.kts、android/build.gradle.kts、flutter_tools/gradle/settings.gradle.kts、sqlite3_flutter_libs 的 build.gradle）；drift 降 2.28.2 + sqlite3 2.9.4 避免 jni 的 NDK 依赖；path_provider_android 固定 2.2.23；安装 NDK r28c；关闭 lint（JDK17 跑 AGP9 lint 会 NoSuchMethodError List.removeLast）；暂时移除 home_widget（0.7.0 旧 AGP 脚本）。

## 2026-12-06 出包规矩（重要，改流程前先读）
- **成品只保留一份，位置固定为：`C:\Users\ing\Documents\deepseek-harness\default-workspace\极简记工时-<version>.apk`。**
- **不要再往 `D:\dev` 复制成品。** `D:\dev` 自 2026-12-06 起只放工具链（flutter / android-sdk / jdk17 / gradle），不放 APK。旧的「workspace + D:/dev 双份」做法已废止——同日清理了 D 盘 70 个重复包（与工作区字节完全一致）与工作区 80 个历史版本。
- 出包统一走 `ji_simple_worklog/tools/release_apk.sh`：构建 → 按 pubspec 版本号复制到工作区 → 若 `D:\dev` 出现同版本副本则自动删除并告警。
- 需要留历史版本时，打包放进云盘/移动硬盘做异地备份，不要在本机堆第二份。
