# 觅途（Travel Navigator Mobile）

**「觅途」**是 [Travel Navigator AIOS](https://github.com/Know4Fun/travel-navigator-aios) 的 Flutter 移动客户端，面向多智能体旅行规划场景打造。项目以 **Android** 为首要目标平台（兼容 iOS 15+），采用 Material 3 手账杂志风（Editorial）界面设计，基于 MIT 协议开源。

客户端仅与后端 REST / SSE API 通信，**不在移动端存放任何大模型 API Key**；所有大模型调度（如 Qwen、DeepSeek）与工具调用均由后端统一代理执行。

## 核心功能

- **中文旅行规划表单**：支持目的地、天数、预算、同行人群、出行风格等结构化筛选与表单校验，以及执行模式与模型档位选择（含 Qwen / DeepSeek 档位）。
- **多轮对话与历史会话**：支持本地 Mock 演示流与云端 FastAPI REST/SSE 实时进度流、历史会话检索与恢复、显式重试、AIOS 遥测与基准对比视图。
- **行程、地图与导出**：时间轴日程卡片、OpenStreetMap / MapTiler 双源路线地图、可编辑中文语音输入、Markdown / PDF 导出及系统原生打印入口。
- **可选内测码鉴权**：支持 Bearer 内测码登录，凭证通过平台安全存储持久化。

## 当前进度

- **已完成（Stage 1 & Stage 2 基线）**：33/33 单元测试通过；完成手账杂志风 UI 升级、自适应应用图标、「觅途」全量品牌化与独立仓库拆分；通过真机本地 Mock REST/SSE 全链路与多身份隔离验收；已跑通「觅途 App → 云端 FastAPI/AIOS 后端 → 真实大模型 API」联调。
- **进行中（Stage 3）**：TC20 Profile 模式真机性能采样、TC11 中文语音听写、TC12 实时地图瓦片（MapTiler）、TC19 TalkBack 无障碍走查、Android 正式签名与公网 HTTPS 域名部署。

详细计划与验收记录见 [PLAN.md](PLAN.md) 与 [TEST-CASES.md](TEST-CASES.md)。

## 环境要求

- Flutter `3.44.7`、Dart `3.12.2`
- Android Studio / Android SDK（Android 构建与真机调试）
- Xcode 15+（如需 iOS 构建）
- Python 3.10+（如需在本地启动配套 FastAPI 后端）

## 快速开始

### 1. 默认配置运行（直连已配置的后端）

默认后端地址配置在 `lib/config/app_config.dart` 中，直接安装依赖并运行即可：

```bash
flutter pub get
flutter run
```

如需临时覆盖后端地址，可通过 `--dart-define` 指定：

```bash
flutter run --dart-define=API_BASE_URL=https://api.example.com
```

### 2. 纯本地 Mock 模式（无需后端与模型 Key）

传入 `API_BASE_URL=mock` 即可使用内置确定性样例数据体验完整交互流程：

```bash
flutter run --dart-define=API_BASE_URL=mock
```

### 3. 连接本地 Mock FastAPI 后端

在后端仓库 [travel-navigator-aios](https://github.com/Know4Fun/travel-navigator-aios) 根目录启动本地服务：

```bash
python -m pip install -r requirements.txt
AIOS_LLM_PROVIDER=mock SQLITE_DB_PATH=/tmp/travel-navigator-local.db \
  python -m uvicorn backend.api.main:app --host 0.0.0.0 --port 8000
```

随后在本仓库运行客户端（Android 模拟器使用 `10.0.2.2`，真机使用宿主机局域网 IP 或 `adb reverse tcp:8000 tcp:8000` 搭配 `127.0.0.1`）：

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

> 说明：Debug 构建在 Android 上允许局域网/调试用明文 HTTP；公开发布的 Release 构建默认关闭明文 HTTP，生产环境请配合 HTTPS 域名使用。

## 测试与构建

### 静态检查、单元测试与调试包

```bash
flutter analyze
flutter test
flutter build apk --debug
```

### 集成测试与 TC20 性能压测

- 连接真机后运行端到端 Mock 后端集成测试：
  ```bash
  flutter test integration_test/mock_backend_flow_test.dart \
    -d "$ANDROID_DEVICE_ID" \
    --dart-define=API_BASE_URL=http://127.0.0.1:8000
  ```
- 运行 TC20 Profile 模式冷启动与帧率基准测试：
  ```bash
  bash scripts/run_tc20_profile.sh
  ```

### Release 正式包构建与签名

1. 直接构建未签名 Release APK：
   ```bash
   flutter build apk --release
   ```
2. 如需签名分发，复制 `android/key.properties.example` 为 `android/key.properties`，填写本地 keystore 路径与密码（相关文件与 keystore 已加入 `.gitignore`，切勿提交到仓库）。构建后可通过以下命令校验签名：
   ```bash
   apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
   ```

### 地图瓦片合规与备选源

- 默认使用 OpenStreetMap 瓦片，须遵守 [OpenStreetMap 瓦片使用政策](https://operations.osmfoundation.org/policies/tiles/)（保留版权署名、标识应用 UA、遵循缓存头、禁止批量预抓取）。
- 若测试网络无法直连 OSM，可通过 `--dart-define=MAPTILER_API_KEY=<你的Key>` 切换至 MapTiler 备选瓦片源。

## 安全与部署说明

- 公网内测环境建议在后端开启内测码校验（`BETA_AUTH_ENABLED=true`）并使用持久化 SQLite 路径及 HTTPS 反向代理，部署脚本与 Caddy / systemd 样例见主仓库 [Travel Navigator AIOS](https://github.com/Know4Fun/travel-navigator-aios)。
- **切勿**将模型 API Key、内测码、签名 keystore 或个人服务器敏感凭证提交至本仓库。

## 项目文档

- [DESIGN.md](DESIGN.md)：手账杂志风视觉规范与排版体系
- [SPEC.md](SPEC.md)：R1–R8 功能需求、无障碍与性能指标
- [PLAN.md](PLAN.md)：分阶段规格驱动开发计划
- [TEST-CASES.md](TEST-CASES.md)：TC01–TC20 测试用例与验收证据
- [docs/LEARNING-GUIDE.md](docs/LEARNING-GUIDE.md)：Flutter 客户端实现导读
