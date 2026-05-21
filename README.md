# ChatBill

一句话记账 App - 说出消费内容，自动识别并记录。

## 功能特性

- **语音记账** - 按住麦克风，说一句话（如"今天中午吃饭花了50元"）即可记账
- **智能识别** - AI 自动识别金额、分类、收支类型
- **账单明细** - 按日期分组展示，支持增删改查
- **月度统计** - 饼图展示支出分布，柱状图展示日收支趋势，Top 支出排行
- **资产管理** - 管理你的资产账户和余额
- **AI 总结** - 基于当月账单数据生成财务分析
- **Google 登录** - Firebase Auth + Google Sign-In
- **订阅系统** - 免费版每月 5 次语音记账，Premium 无限使用

## 技术栈

| 模块 | 技术 |
|---|---|
| 框架 | Flutter 3.24 |
| 状态管理 | Riverpod |
| 数据库 | SQLite (sqflite) |
| 认证 | Firebase Auth + Google Sign-In |
| 网络 | http package |
| 图表 | fl_chart |
| 语音识别 | 自建 ASR 服务 (后端) |

## 项目结构

```
lib/
├── main.dart                   # 入口
├── config/
│   └── app_config.dart         # 配置（API 地址等）
├── data/
│   ├── models/                 # 数据模型
│   ├── db/                    # SQLite 数据库
│   └── repository/             # 数据仓库
├── services/
│   ├── auth_service.dart       # Google 登录
│   ├── asr_service.dart       # 语音识别
│   ├── voice_recording_service.dart  # 录音
│   └── server_api_service.dart # 后端 API
└── ui/
    ├── theme/                  # 主题
    ├── navigation/             # 导航
    ├── screens/                # 四个主页面
    └── voice/                  # 麦克风组件
```

## 构建

### 本地构建

```bash
flutter pub get
flutter build apk --debug    # 调试版
flutter build apk --release  # 发布版
```

### GitHub Actions 自动构建

推送到 GitHub 后，Actions 会自动：
- 在 `push` 和 `PR` 时构建 Debug APK
- 在 `main/master` 分支 `push` 时构建 Release APK
- APK 下载链接在 Actions 运行日志中

## API 配置

后端地址在 `lib/config/app_config.dart`：

```dart
static const String serverBaseUrl = 'http://43.130.32.168:8089';
static const String apiBaseUrl = '$serverBaseUrl/api';
```

## 平台配置

### Android

- 包名: `com.chatbill.app`
- Min SDK: 21
- Target SDK: 35
- 需要 `RECORD_AUDIO` 和 `INTERNET` 权限
- Firebase `google-services.json` 已配置

### iOS

- 需要在 `Info.plist` 配置 `NSMicrophoneUsageDescription`
- Firebase iOS 配置需要额外的 `GoogleService-Info.plist`
