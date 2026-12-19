# StrataWeb — Material You 风格 Strata 状态监控面板

[English](README.md) | **简体中文**

面向 [Strata](https://github.com/Niko1221/Strata) 本地大语言模型推理服务的极简 **Material You (Material Design 3)** 实时状态监控面板。

将 Strata 默认偏向对话界面的 Web 页面（`serve/web/index.html`）替换为纯粹的遥测与状态监控看板，并打包为**单个自包含离线 HTML 文件**——**无需修改任何后端 `.py` 代码**，也**不依赖任何外部 CDN 资源**。

![StrataWeb 监控面板预览](docs/assets/dashboard-preview-zh.png)

---

## ✨ 核心特性

- **原汁原味的 Material You (Material Design 3) 动态取色**
  - 基于 `@material/material-color-utilities`（`Hct`、`SchemeTonalSpot`、`MaterialDynamicColors`、`Blend.harmonize`）动态生成完整 M3 Tonal 调色板。
  - 默认跟随系统深浅色（`prefers-color-scheme`），支持手动切换深色 / 浅色模式。
  - 内置 4 套精选种子主色（靛蓝、鼠尾草绿、暖陶土、深海青）及自定义取色器，状态与主题切换均带平滑过渡动画。
- **单文件离线部署**
  - 使用 `vite-plugin-singlefile` 将 Vue、Vuetify、ECharts 与 MDI SVG 图标完整内联进单个 `dist/index.html`，完全兼容 Strata `serve/webfiles.py` 的静态文件白名单限制。
  - 保留原版 `/api-monitor`（`monitor.html`）不做改动。
- **实时模型与多 Slot 并发遥测**
  - 实时**模型工作状态**卡片，支持多 Slot 并发批处理（`--batch N`）、单路加速检测，以及 `空闲中` / `预填充` / `思考中` / `生成中` / `装载中` / `卸载中` / `已卸载` / `排队中` / `生图中` / `会话保存与恢复` 等全状态实时胶囊指示。
  - 独立的**装载 / 卸载模型**控制按钮（`POST /load`、`POST /unload`），附带二次确认弹窗与推理忙碌防误触保护。
- **核心 KPI 卡片与交互式 ECharts 折线图**
  - **6 张核心 KPI 卡片**：推理速度（Decode / Prefill）、VRAM 显存与专家常驻、系统内存 RAM、显存专家命中率 / KV 复用率、对话缓存（挂起会话）、草稿加速（DFlash2 / MTP）。
  - **5 张交互式图表**：
    1. 推理速度趋势（Decode / Prefill tok/s 变化曲线）
    2. 实时资源占用（固定 60 格滚动 VRAM / RAM，支持 GiB / % 切换）
    3. CPU / GPU 占用率（固定 60 格滚动百分比）
    4. GPU 温度与功耗（固定 60 格滚动 °C / W 双轴）
    5. 缓存与草稿效率（专家命中率、KV 复用率、草稿接受率 %）
  - **分页式近期请求记录**：桌面端采用无滚动条分页表格，移动端自动切换为 Material You 堆叠卡片视图。
- **宽屏与 Android 移动端响应式适配**
  - 宽屏（`>= 1360px`）采用 Bento 栅格布局，移动端针对触控体验与安全区（`viewport-fit=cover`、动态 `theme-color`）做了专项优化，零横向溢出。
- **双语国际化与配置持久化**
  - 内置 **简体中文 / English** 界面语言并支持跟随浏览器语言自动识别。
  - 所有配置项（语言、主题模式、种子色、轮询间隔 `1s/2s/5s`、暂停状态、GiB/% 单位及可选 `Bearer` API 密钥）自动持久化至 `localStorage`。

---

## 🚀 快速开始

### 方式一：单脚本一键部署（无需安装 Node.js）

`apply.ps1` 与 `apply.sh` 均支持**脱离仓库单独运行**——会自动探测本机 Strata 安装路径（PATH、常规安装包、Scoop、Chocolatey、Winget、Homebrew），并从 GitHub Releases 自动下载最新 `index.html` 完成部署：

**Windows (PowerShell)：**

```powershell
irm https://raw.githubusercontent.com/EdgeAtZero/StrataWeb/main/apply.ps1 | iex
```

**Linux / macOS / Git Bash：**

```bash
curl -fsSL https://raw.githubusercontent.com/EdgeAtZero/StrataWeb/main/apply.sh | bash
```

*（也可以只下载 `apply.ps1` / `apply.sh` 单文件后运行 `.\apply.ps1 -Download` 或 `./apply.sh --download`，或通过 `-Version v1.0.0` / `--version v1.0.0` 指定版本。）*

### 方式二：从源码编译部署

#### 环境要求

- Node.js `>= 18`
- 正在运行的本地 Strata 服务

#### 安装依赖与构建

```bash
npm install
npm run build
```

构建完成后会在 `dist/index.html` 生成单文件监控面板。

#### 仓库内一键部署

##### Windows (PowerShell)

使用 [apply.ps1](apply.ps1) 自动编译、备份原版 `index.html` 并完成部署（无需重启 Strata）：

```powershell
# 编译并部署（自动检测 PATH、常规安装包、Scoop、Chocolatey、Winget 或 STRATA_WEB_DIR，也可通过 -TargetDir 指定）
.\apply.ps1 -Build

# 直接部署已编译的 dist\index.html
.\apply.ps1

# 跳过本地编译，直接从 GitHub Releases 下载最新版本部署
.\apply.ps1 -Download

# 部署到自定义 Strata web 目录
.\apply.ps1 -Build -TargetDir "path\to\strata\control\serve\web"

# 从备份还原 Strata 原版 index.html
.\apply.ps1 -Restore
```

##### Linux / macOS / Git Bash

使用 [apply.sh](apply.sh) 编译、下载、备份并部署：

```bash
chmod +x apply.sh

# 编译并部署（自动检测 PATH / 常见路径，或通过 --target-dir / STRATA_WEB_DIR 指定）
./apply.sh --build

# 跳过本地编译，直接从 GitHub Releases 下载最新版本部署
./apply.sh --download

# 部署到自定义 Strata web 目录
./apply.sh --target-dir "/path/to/strata/control/serve/web"

# 从备份还原 Strata 原版 index.html
./apply.sh --restore
```

部署完成后，在浏览器中打开你的 Strata 服务地址（默认 `http://127.0.0.1:8080/`）即可使用。

---

## 🔌 对接的 Strata API

| 接口 | 用途 |
| :--- | :--- |
| `GET /health` | 服务健康状态、当前模型名、上下文上限、装载状态 |
| `GET /v1/status` | 引擎版本、运行时长、并发配置、活跃请求数、GPU / 内存快照 |
| `GET /metrics?requests=all` | 实时推理与多 Slot 状态、请求历史、专家/KV/对话缓存统计、硬件遥测与历史曲线 |
| `GET /api/requests` | 当 `/metrics` 不可用时的请求历史自动回退接口 |
| `POST /load` / `POST /unload` | 按需装载或卸载模型 |

支持在**设置**弹窗中配置可选的 `Authorization: Bearer <apiKey>` 鉴权头。

---

## 🛠️ 技术栈

- **前端框架**：[Vue 3](https://vuejs.org/) + [Vite 6](https://vite.dev/)
- **UI 与 Material Design 3**：[Vuetify](https://vuetifyjs.com/)（MD3 Blueprint）+ [`@material/material-color-utilities`](https://github.com/material-foundation/material-color-utilities) + `@mdi/js`
- **数据可视化**：[Apache ECharts 6](https://echarts.apache.org/) + `vue-echarts`
- **单文件打包**：[`vite-plugin-singlefile`](https://github.com/richardtallent/vite-plugin-singlefile)

---

## 📁 项目结构

```text
StrataWeb/
├── apply.ps1                        # Windows 一键编译 / 部署 / 还原脚本
├── apply.sh                         # Linux / macOS 一键编译 / 部署 / 还原脚本
├── index.html                       # 入口 HTML（含无闪烁系统主题启动脚本）
├── vite.config.js                   # Vite + Vuetify + 单文件构建配置
├── docs/
│   └── assets/
│       ├── dashboard-preview.png    # 英文版 README 预览截图
│       └── dashboard-preview-zh.png # 中文版 README 预览截图
└── src/
    ├── App.vue                      # 主布局与遥测数据编排
    ├── main.js                      # 应用初始化与按需引入的 ECharts 模块
    ├── plugins/vuetify.js           # Vuetify MD3 Blueprint 配置
    ├── styles/app.css               # M3 字阶、Tonal 容器与色彩过渡动画
    ├── utils/format.js              # 数值、Token、上下文与时间格式化工具
    ├── composables/
    │   ├── useM3Theme.js            # 动态 HCT Material You 调色引擎
    │   ├── useI18n.js               # 中英文国际化
    │   └── useStrataMonitor.js      # 轮询调度、环形缓存与模型装卸控制
    └── components/
        ├── TopStatusBar.vue         # 极简顶栏 + 模型装卸与设置入口
        ├── ModelStateCard.vue       # 全局与多 Slot 实时工作状态看板
        ├── KpiCardsGrid.vue         # 6 张核心遥测 KPI 卡片
        ├── ChartsSection.vue        # 5 张交互式 ECharts 折线图
        ├── RecentRequestsTable.vue  # 桌面分页表格 / 移动端卡片列表
        ├── SettingsDialog.vue       # 主题、轮询频率与 API 鉴权设置弹窗
        ├── M3SegmentedButton.vue    # MD3 描边分段按钮组件
        └── M3Switch.vue             # MD3 胶囊开关组件
```

---

## 📄 开源协议

本项目基于 [MIT License](LICENSE) 开源。
