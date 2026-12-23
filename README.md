# obsidian-agent-kb

**Agent-Ready Obsidian Knowledge Base · 让 AI 帮你把知识库按规则维护下去的起始套件**

[![version](https://img.shields.io/badge/version-0.1.0-0a625b)](#版本与状态) [![platform](https://img.shields.io/badge/platform-Windows%20%2B%20PowerShell-154d8c)](#环境要求) [![license](https://img.shields.io/badge/license-MIT-563096)](LICENSE)

![通用版规则与流程手册预览](docs/preview.png)

这不是又一个笔记模板，而是一套**给 AI 的工作规矩＋可执行工具＋可直接使用的 Obsidian 库骨架**。原始资料只读，Wiki 只保留当前答案，项目现场只抓本周重点，需要你拍板的事单独放，写错可追溯、写完有验证。

## 它解决什么问题

用 AI 整理资料常见的问题：把推测写成事实、把计划写成实绩、到处重复同一数字、改了新内容忘更新旧页、继续催已经办完的事、生成一堆不会再看的摘要。

本套件把工作法固化到文件与脚本：

- **Raw 原件只读**：外部入库只复制、保留源文件；AI 转出的入库文本版不改原文。
- **Wiki 结论有来源**：每条当前结论带依据与日期；同一事实只维护一处；旧值有去处。
- **先预览，确认写入**：整理新材料先只读并出五样预览；你说“确认写入”后才落盘。
- **行动可验收**：项目现场本周最多 0–3 项，写清对接人、复查时点、拿到什么才算有进展。
- **判断归主人**：只有真正需要取舍的事进判断候选；已办 ≠ 认可，忽略即停止提醒。
- **成果有版本**：对外成果进 04 后冻结，改版先归档旧版；不会拿今天的 Wiki 冒充当时的版本。
- **写完能验证**：自带 PowerShell 脚本检查表格、编号、双链、元数据，生成当前段简报或全库体检。
- **带操作手册**：一个离线 HTML 手册把“收到一份新文件后每一步怎么走”从头讲清楚。

## 仓库里有什么

```text
obsidian-agent-kb/
├── AI_INSTALL.md                 给 AI 的部署作业书（可验证步骤）
├── README.md                     本页：给人看
├── docs/handbook.html            通用版规则与流程手册（离线单文件 HTML）
├── examples/demo-vault/          虚构的“云杉社区花园”演示库
├── template-vault/               复制给用户的 Obsidian 库起点
│   ├── AGENTS.md                 AI 常驻规则（通用版）
│   ├── 首页.md / README.md
│   ├── 关于我.md / 当前主线.md   待主人确认的占位
│   ├── 00 索引/                  index、log
│   ├── 02 Wiki/                  判断候选、资料索引
│   ├── 03 Projects 我的项目/     项目现场模板入口
│   ├── 04 Outputs 输出成果/       对外版本规范
│   ├── 05 Archives 历史输出归档/  冻结历史规范
│   ├── 99 提示词库/              开场、整理、确认写入、教练、体检
│   ├── 99 工具/                  6 个脚本、说明、模板、HTML 手册
│   └── .dsh/skills/kb-maintainer/SKILL.md  随库提供的 DSH 项目技能
└── tests/smoke.ps1               模板与演示库自动冒烟测试
```

## 最快上手：交给 AI 部署

把仓库链接和下面这句话交给能读写本地文件的 AI（如 DeepSeek Harness）：

> 请阅读并严格按这个仓库的 `AI_INSTALL.md` 部署我的 Obsidian 知识库：  
> `https://github.com/Chrisessex/obsidian-agent-kb`  
> 目标路径我另行告诉你。不要覆盖已有目录，不要编造我的个人资料；部署完运行 `brief / facts / verify / check` 并如实汇报。

AI 会：

1. 检查模板、环境和目标路径（必须是新目录或空目录；已有非空目录会停下）。
2. 只复制 `template-vault/` 到你的目标目录，不把仓库历史或演示数据带进去。
3. 问你本人确认的称呼、角色、30–90 天重点，初始化 `关于我.md`、`当前主线.md`；没说的保留 `[待填写]`，不代编。
4. 经你同意后，用模板建立首个项目的 `项目现场.md`，只记你说的 0–3 项行动。
5. 跑通只读自检后告诉你：库路径、初始化了什么、还待补什么、怎么打开。

> 更细的部署清单与通过标准只在 [`AI_INSTALL.md`](AI_INSTALL.md)；它是 AI 执行用的，不是让你背的。

## 也可以自己手动安装

### 环境要求

- **Windows 10/11**（v0.1 首发）；Windows PowerShell 5.1+ 或 PowerShell 7。
- **Obsidian**（用于阅读与编辑；不装也能先有文件结构）。
- Git 可选（用于克隆或文本备份）；DSH 可选（用于内置技能与更顺的 AI 会话；规则本身是普通 Markdown，可用于任何能读写文件的 AI，其他 Agent 对 `.dsh/skills` 的识别取决于其支持情况）。

### 手动步骤

```powershell
git clone <你的仓库地址> <临时目录>
# 新建一个空的目标目录后，把 template-vault 内容复制进去（不要把 .git 一起当库内容）
Copy-Item -LiteralPath '<临时目录>\template-vault' -Destination '<你的目标库>' -Recurse
```

然后用 Obsidian 的「打开其他仓库」选择 `<你的目标库>`。修改 `关于我.md` 与 `当前主线.md`，按需复制 `99 工具\模板\项目现场模板.md` 到 `03 Projects 我的项目\<项目名>\项目现场.md`，更新 `00 索引\index.md` 与 `首页.md` 的项目入口。最后在库根运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "99 工具\brief.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "99 工具\verify.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "99 工具\check.ps1"
```

## 用起来是什么样

日常新会话，对 AI 说：

```text
读 AGENTS.md，按开场流程开始。
```

新收到文件：把它放进 `01 收进来 Raw/` 对应子目录，然后说：

```text
帮我整理新材料，先只出预览，不要写入。
```

你看完五样预览（读到／没读全、建议项目、建议 Wiki 页、关于我/主线要不要改、需你决定 0–3 项），改错或同意后说：

```text
确认写入
```

AI 按固定顺序写 Wiki／项目现场／必要时 04，追加日志，并用 `verify.ps1` 收口。之后：

- 想看本周先做什么：打开 `首页.md` 或 `03 Projects 我的项目/.../项目现场.md`。
- 想问口径：直接问；先看当前主题，再回原件，不让 AI 凭记忆。
- 想做体检：`读 99 提示词库/5 健康检查.md，照它执行。` 只检查先报告，你确认后再修。
- 想懂规则：浏览器打开 [`template-vault/99 工具/知识库规则与流程手册.html`](template-vault/99%20工具/知识库规则与流程手册.html)（仓库里的副本在 [`docs/handbook.html`](docs/handbook.html)）。

详细步骤和例子看演示库 [`examples/demo-vault`](examples/demo-vault)：那是**全部虚构**的“云杉社区花园”项目，演示一个周会纪要如何被编译成主题当前结论、项目现场行动与资料索引，并区分口头同意／预计／已取得书面证据。

## 六个工具各管什么

| 工具 | 何时用 | 做什么 |
|---|---|---|
| `brief.ps1` | 每次新会话、整理材料第一步 | 只读当前有效段＋精简取数：关于我全文，当前主线/所有项目现场/判断候选当前段，index，最近日志，近期 Raw 清单与关键文件新鲜度。默认近 7 天、最近 3 条日志。 |
| `facts.ps1` | 月度体检、全库统计或你要数字时 | 全量只读统计：库概览、可选个人目录、标签、近期改动、Raw 近期清单、索引新鲜度、⚠️待确认。`-Save` 仅另存报告到体检目录。**日常整理不要 brief 后又跑 facts。** |
| `verify.ps1` | 每次一批写入后 | 只读收口：表格列数、声明条数、判断编号对应、双链、更新日期。`-Files "页面1;页面2"` 定向；不带参数全库。 |
| `check.ps1` | 每月 1 日或结构大改 | 只读体检：断链、孤立、Raw 疑似未登记、index 缺页、04 未回写、元数据、日期待办、同步/冲突。 |
| `meta.ps1` | 新页面补元数据 | 幂等补 `更新日期/页面类型/生命周期`，先 `-DryRun` 可看将改什么。 |
| `commit.ps1` | 需要 Git 文本备份时 | 可选提交到目标库 Git；不作为验收替代。 |

Windows 也可以直接双击 `99 工具\*.cmd` 运行对应脚本。工具的具体输出与参数见 [`template-vault/99 工具/说明.md`](template-vault/99%20工具/说明.md)。

## 安全与隐私

- 本仓库是**通用公开模板**，不包含任何真实个人、客户或组织资料；演示库中“林晓／云杉社区花园”等全为虚构。
- 模板默认只读脚本不会上传内容；AI 部署时也不应把用户资料发到外部。**但 AI 服务本身可能接收你给它读的文本，请自行按数据敏感度决定。**
- 不要把自己的私密知识库直接提交到本公开仓库；建议用 GitHub Template 新建自己的**私有**资料库。
- Raw 原件只读靠规则与流程约束，不是操作系统权限锁。重要原件请保留库外备份，并谨慎授予 AI 写权限；需要更强保护可自行把 Raw 设为只读或使用独立私有库。

## 测试

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\smoke.ps1
```

测试会在 `tests/.tmp` 下复制模板做隔离验证，不改模板或演示库；断言 `brief/facts/verify/check` 的退出码与关键输出，期望 `RESULT: PASS`。v0.1.0 已在 Windows PowerShell 5.1 环境跑通（开发时日期 2026-12-23）。

## 版本与状态

- **v0.1.0**（2026-12-23）：首个通用起始套件。Windows-first；纯规则/模板/脚本，不依赖 DSH 特定插件运行时；附带可选的 `.dsh/skills/kb-maintainer/SKILL.md` 项目技能。
- 暂不含：Obsidian 首三方插件、自动升级器、macOS/Linux 脚本兼容、多人协作或权限系统。
- 后续可考虑：跨平台脚本、从旧库安全升级、更多可配置项、可选 DSH UI 增强插件。详见 [CHANGELOG.md](CHANGELOG.md)。

## 许可

[MIT License](LICENSE) — 可自由使用、修改、分发；请保留版权与许可声明。文档与模板可随你的项目调整。
