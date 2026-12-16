# 每日数独

抓取 [GMPuzzles GAS](https://www.gmpuzzles.com/blog/)（Genuinely Approachable Sudoku）系列每日数独，自动归档盘面截图与规则（英文原文 + 中文翻译），并提供网页浏览、已解状态与用时记录。

数据来源：gmpuzzles.com 每日数独，作者包括 Wild Bill、Philip Newman、clover!、drsudoku 等。

## 目录结构

```
Sudoku/
├── backend/              # FastAPI 后端（接口 + 抓取调度 + 数据封装）
│   ├── main.py           # 路由与静态文件挂载
│   └── service.py        # 数据加载/查询/刷新/状态持久化
├── front/                # H5 前端（纯展示，调用后端接口）
│   ├── index.html
│   ├── style.css
│   ├── app.js
│   ├── favicon.png        # 浏览器标签页图标
│   └── apple-touch-icon.png  # 苹果设备主屏幕图标
├── source/
│   ├── json/             # 数据文件（见「数据文件说明」）
│   ├── scripts/          # 抓取/翻译/提取脚本
│   └── images/           # 盘面截图，按 年份/月份 存放
├── config.json           # 代理配置（留空 = 直连）
├── run.sh                # 本地一键启动脚本
├── Dockerfile            # 仅安装 Python 依赖，代码/数据通过挂载提供
├── docker-compose.yml    # NAS 部署编排（宿主端口 38789）
└── .venv/                # 本地虚拟环境（不提交、不拷贝）
```

## 本地运行（macOS）

```bash
./run.sh
```

首次运行会自动创建 `.venv` 并安装依赖（fastapi / uvicorn / beautifulsoup4 / lxml），然后启动服务：

- 页面：http://127.0.0.1:8000
- 接口：`/api/meta`、`/api/puzzles`、`/api/refresh`、`/api/status`

需要 Python 3.10+。

## 使用说明

- **启动自动检查**：服务启动时检查数据是否落后（最新一题早于昨天），落后则在后台增量抓取，不阻塞页面打开。
- **手动刷新**：页面上「刷新」按钮触发增量抓取（只抓最新日期所在月到当前月），已有数据、翻译、链接、截图全部保留。
- **已解标记**：卡片上标记完成时可填写「分 + 秒」用时，数据持久化到 `status.json`。不填时间则记录为 0 秒（界面不显示用时）。
- **中英文切换**：表头按钮切换规则原文/中文。
- **时间排序**：「时间 ↑ / 时间 ↓」按钮按日期正序/倒序排列卡片。
- **筛选与搜索**：按作者、已解状态筛选，支持日期/作者/标题/主题/规则关键词搜索。重复点击当前条件的按钮不会刷新页面。

## 配置

`config.json`（项目根目录）：

```json
{
  "proxy": ""
}
```

- `proxy` 留空：直连 gmpuzzles.com。
- `proxy` 填 `http://IP:端口`：抓取与图片下载均走该代理（NAS 有代理时可用）。
- 修改后点页面「刷新」按钮即生效，无需重启服务。
- 该文件已被 git 忽略（可能含代理凭据）。

## NAS / Docker 部署

1. 将整个项目目录拷贝到 NAS（**不需要** `.venv`、`node_modules`、`__pycache__`）。
2. 在 NAS 容器管理界面导入 `docker-compose.yml` 创建项目（会自动构建镜像，架构自动匹配），或 SSH 执行：

```bash
docker compose up -d --build
```

3. 访问 `http://NAS的IP:38789`（容器内端口 8000，宿主端口 38789）。

说明：

- `docker-compose.yml` 将整个项目目录挂载到容器 `/app`：代码、数据、截图、config.json 均在 NAS 目录中，容器重建不丢数据，改配置后重启容器即可。
- 镜像只装 Python 依赖，不含代码与数据（Dockerfile 配合挂载使用）。
- 容器常驻期间不会自动抓新题：想更新数据点页面「刷新」按钮，或重启容器触发启动检查。
- 更新 `front/` 下的静态文件（页面、图标）后无需重启容器，浏览器强刷即可；更新 `backend/`、`source/scripts/` 下的 Python 代码后需重启容器。
- `restart: unless-stopped`：NAS 重启后容器自动拉起。

## 数据文件说明

| 文件 | 说明 |
|---|---|
| `source/json/gas.json` | 全量数据（含日期/作者/标题/规则原文/中文翻译/链接/截图路径） |
| `source/json/gas_YYYY_MM.json` | 各月抓取的原始数据（重建 gas.json 的数据源） |
| `source/json/status.json` | 已解状态与用时 `{date: {done, time_sec}}` |
| `source/json/archive_cn.json` | 从用户存档（导出.xlsx / 数独存档2026.pdf）提取的翻译，翻译的一级来源 |
| `source/images/YYYY/MM/*.png` | 盘面截图 |

## 翻译机制

三级本地匹配，不依赖在线翻译服务：

1. **存档翻译**：`archive_cn.json` 中已有的翻译，按题目匹配直接使用；
2. **规则复用**：`rules_en` 完全相同的题目自动复用已有翻译；
3. **人工翻译表**：`source/scripts/merge_translations.py` 中的 `T` 字典兜底，键为「日期」或「日期|作者」。

补充翻译：在 `T` 字典中添加条目后，点页面「刷新」按钮重建数据即生效。

## 数据维护脚本

| 脚本 | 用途 |
|---|---|
| `source/scripts/scrape_gas.py` | 抓取指定年月（`python3 scrape_gas.py 2026 08`） |
| `source/scripts/merge_translations.py` | 翻译合并（含人工翻译表 `T` 字典），重建数据时自动调用 |
| `source/scripts/extract_xlsx.py` | 从 `source/导出.xlsx` 提取翻译生成 archive_cn.json |
| `source/scripts/extract_archive.py` | 从 `source/数独存档2026.pdf` 提取翻译生成 archive_cn.json |

提取脚本依赖源文件（导出.xlsx / 数独存档2026.pdf）放在 `source/` 目录下即可运行。
