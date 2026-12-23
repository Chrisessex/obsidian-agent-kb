# AI_INSTALL.md — 给 AI 的部署作业书

> **给接手部署的 AI：** 你正在阅读的是 `obsidian-agent-kb` v0.1.0 的部署指南。请把本文件当作必须执行的检查清单，不要只做口头说明后声称完成；每一步都以实际文件、命令输出或用户确认作证据。
> **目标：** 把 `template-vault/` 安装成用户自己的 Obsidian 知识库，初始化基本资料与首个项目（经同意），然后跑通只读自检。不要提交、推送或上传用户的任何资料。

## 0. 先建立边界

- 本仓库有两种目录：`template-vault/` 是可复制的**模板源**，请保持只读；`examples/demo-vault/` 是虚构演示，不要当作用户的正式库。用户目标目录记为 `<VAULT>`，必须是新目录或空目录。
- **绝不覆盖已有目录或文件。** 若 `<VAULT>` 已存在且非空：停止复制，报告里面有什么，请用户另给空路径；不得删除、改名或清空它来“腾地方”。
- 不要复制仓库 `.git/`、`docs/`、`tests/`、`examples/` 到用户库；只复制 `template-vault/` 的内容。不要读取或发布任何私人目录（模板中只有占位与虚构示例）。
- 首选 **Windows 10/11**。需要 Windows PowerShell 5.1+。Obsidian、Git 是可选工具：没装 Obsidian 仍可先完成文件部署；没装 Git 可跳过 Git 备份（脚本 `commit.ps1` 不使用）。不要擅自安装或升级系统软件。
- 不修改用户已有 DSH profile 的其他插件；本仓库的 Skill 随库内 `.dsh/skills/kb-maintainer/` 自动被发现，无需全局安装。只有用户明确要求全局可用时，再建议复制到用户级技能目录并说明影响。
- 本仓库不包含真实个人/组织资料；不要在部署时自行编造用户姓名、职位、金额、日期或决策。未知项保留 `[待填写]` 并列入告知。

## 1. 先问最少必要信息

在写入前向用户确认以下内容；用户暂时不答的标记可选，用占位符继续，不要卡死整个部署：

1. **安装位置 `<VAULT>`**：必须是新的空目录绝对路径（例如 `D:\Knowledge\my-kb` 或用户 OneDrive 下的新文件夹）。不要默认用别人的路径。
2. **称呼或姓名**、所在城市/时区（可只填称呼）。
3. **当前角色或主要工作**：一两句即可；如果暂时不想填写，保留 `[待填写]`。
4. **当前主线**：未来 30–90 天最重要的 1–3 件事、有没有硬截止日或承诺。只记录用户说的；不要从模板示例猜。
5. **是否建立第一个项目现场**：可选。若要，询问项目名、项目一句话目标、本周（或最近 7 天）最值得追的 0–3 件事与对接角色。未确认就不建项目页。

若用户只给一句话“帮我装好”，先用本地仓库路径安装骨架，保留占位；只询问安装路径与称呼即可，其他首次会话时再补问。

## 2. 取得仓库

- 如果当前工作目录已经是仓库克隆（能看到 `template-vault/AGENTS.md`），直接使用。
- 否则克隆到**临时位置**（不是 `<VAULT>`，这样目录保持干净），例如：

```powershell
# 将 <REPO_URL> 换成实际 GitHub 地址；<TEMP_DIR> 换成任意尚不存在的临时路径
git clone --depth 1 <REPO_URL> <TEMP_DIR>
```

- 无 Git 时让用户下载仓库 Release 的 zip 并解压到临时目录；不要因为下载失败就编造文件。核对模板存在：`test-kit.ps1` 或 `template-vault/AGENTS.md`、`template-vault/99 工具/brief.ps1`。

## 3. 创建 `<VAULT>` 并复制模板

仅在确认目标不存在或为空后执行（PowerShell）：

```powershell
$SOURCE = '<仓库临时目录>\template-vault'
$VAULT  = '<用户的绝对目标路径>'
if (Test-Path -LiteralPath $VAULT) {
  $existing = @(Get-ChildItem -LiteralPath $VAULT -Force)
  if ($existing.Count -gt 0) { throw '目标目录非空：停止，不要覆盖。请用户另选空目录。' }
} else {
  New-Item -ItemType Directory -Path $VAULT -Force | Out-Null
}
Copy-Item -Path (Join-Path $SOURCE '*') -Destination $VAULT -Recurse -Force
```

- PowerShell 的 `Copy-Item -Path (Join-Path $SOURCE '*')` 会复制普通与隐藏目录（包括 `.obsidian`、`.dsh`、`.gitignore`）；复制后确认它们存在。若某些隐藏项未复制，单独 `Copy-Item -Recurse` 补齐，不改源。
- **不要复制 `template-vault/99 工具/模板/` 之外的非模板文件**；它们是模板的一部分应当保留。不要复制仓库根的 `README.md`、`AI_INSTALL.md`、`LICENSE` 到库根（库根已有模板版 README）。
- 校验：`$VAULT\AGENTS.md`、`$VAULT\00 索引\index.md`、`$VAULT\02 Wiki\判断候选\判断候选.md`、`$VAULT\99 工具\brief.ps1`、`$VAULT\.dsh\skills\kb-maintainer\SKILL.md` 均存在。

## 4. 初始化个人资料与当前主线

仅修改 `<VAULT>\关于我.md`、`<VAULT>\当前主线.md` 两页，原则：**只写用户确认的内容，其余保留 `[待填写]`**。

1. 把模板示意日期 `2026-12-23` 统一改为实际初始化日期 `YYYY-MM-DD`（这两页及相关 frontmatter；不要改 `.ps1` 里的示例日期）。
2. `关于我.md`：填「一句话」「基本身份」「专业背景」「当前工作上下文」「工作偏好」中用户给出的内容；没答的字段不改写，不留空口。可在“长期目标与盲区”保留待填写。
3. `当前主线.md`：
   - 改状态为 `V1（已初始化）`，上次校对为今天，下次校对建议为 **今天 + 14 天**（或用户指定日）。
   - 将「未来 30–90 天最重要的三件事」表中 `[待填写]` 行替换为用户说的事项，只填用户提供的；不足 3 件就保留未填行或注明“其余待补”，不要造目标。
   - 承诺表：只填用户明确给的承诺与截止日；验收依据写用户能拿到的证据，不确定保留“待核”。
   - 版本记录保留 V1 并写“初始化为用户个人知识库，由用户提供信息”。
   - 其他模板行可保留为待填写。
4. `首页.md`：不改通用内容；若创建了项目，再把项目现场入口改为实际双链并按 Obsidian 语法嵌入「本周行动」。
5. `log.md`：追加一行实际部署记录（格式见 AGENTS）。例如：
   `- YYYY-MM-DD | 初始化 | <库名或用户称呼>的知识库 | 部署 v0.1.0；已填写关于我/当前主线中用户提供的信息，其余待补。`
   部署日志只能追加，不改原有种子行。

## 5. 可选：建立第一个项目现场（必须用户确认）

1. 用户确认项目名后创建 `<VAULT>\03 Projects 我的项目\<项目名>\项目现场.md`，内容以 `99 工具/模板/项目现场模板.md` 为起点。
2. 填：项目名与当前阶段、本周日期范围、0–3 条本周行动（每条：何时查｜找谁、追什么｜拿到什么才算有进展）、需要决定（没有写当前无，不硬造判断编号）、接下来、已形成输出（为空可保留表头）、资料与沿革。写清哪些是“建议”哪些是“已定安排”。
3. 更新 `00索引/index.md` 的「03 Projects 我的项目」段，登记 `[[项目现场]]` 或带路径链接并区分项目名；更新 `首页.md` 的入口指向该项目现场（避免与其他同名项目冲突时使用路径）。
4. 追加一行部署/初始化项目日志；新项目页 frontmatter `更新日期` 用当天。
5. 若没有用户确认，保留“暂无项目”，不要创建空项目页；`brief.ps1` 会友好提示尚未建立项目。

## 6. 日期、元数据与 Skill 自检

- 确认已编辑的页 frontmatter `更新日期` 是实际初始化日；模板其他页可保持种子日期。
- Skill 已位于 `<VAULT>\.dsh\skills\kb-maintainer\SKILL.md`（DSH 会把它当项目级技能发现）；不需要写入 `~/.dsh/skills`，也不要改其他 profile。若用户不用 DSH，这个目录无害，可保留。
- 可选：提示用户用 Obsidian 的“打开其他仓库 → 选择 `<VAULT>` 文件夹”；不要假设用户已登录、已同步或已打开。若安装了 Obsidian 且有可行方式，可生成 `obsidian://open?path=...` 链接但不要强制启动。

## 7. 必跑冒烟测试（Windows PowerShell）

在 `<VAULT>` 上依次执行并读**真实输出**：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<VAULT>\99 工具\brief.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<VAULT>\99 工具\facts.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<VAULT>\99 工具\verify.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<VAULT>\99 工具\check.ps1"
```

验收标准（初始骨架／填写后均应满足基本项）：

| 命令 | 应该看到 | 若失败怎么办 |
|---|---|---|
| `brief` | 读取到「关于我」「当前主线」「判断候选」「index」「log」与精简取数；有项目时列每个 `项目现场`；退出码 0。 | 检查是否把脚本复制全、PowerShell 是否可用；读输出错误，不掩盖。 |
| `facts` | 库概览、近期改动、索引新鲜度、待确认统计；初始库文件计数正常，退出码0。 | 检查 PowerShell 版本或文件是否损坏，回报错误原文。 |
| `verify` | `RESULT: PASS`，退出码0；空判断候选库应显示 `decision IDs 0 / originals 0 / pending 0` 且不报错。 | 按 FAIL 修正新库自身；若与模板自身无关，回报问题与证据。 |
| `check` | 初始骨架无硬伤：断链/孤立/Raw疑似未登记/index缺页/04未回写/缺元数据/日期待办均应 0 或合理说明；刚填写完可能有个别待补提醒，应逐条判断是否真实。 | 不改历史日志来消警告；只修本次部署引入的问题或报告待用户确认项。 |

> 不要在模板源 `template-vault` 上跑会写文件的命令；`verify`/`check` 可加 `-Save` 但冒烟测试默认不加，保持目标干净。`commit.ps1` 等用户明确需要 Git 时再用，部署时不要自动提交或推送。

## 8. 交付报告模板（给用户）

```text
已完成部署：obsidian-agent-kb v0.1.0
库路径：<VAULT>
已初始化：AGENTS/首页/索引/判断候选/资料索引/99 工具/提示词/Skill/个人资料页/项目现场（如有）
仍待你填写：[列出保留的占位，如长期目标、部分承诺]
自检：brief=正常；facts=正常；verify=RESULT: PASS；check=关键项全0或列实际问题
如何打开：Obsidian → 打开其他仓库 → 选择该文件夹
下一步：新会话对 AI 说“读 AGENTS.md，按开场流程开始”；第一次整理材料先说“先只出预览，不要写入”。
未验证/未做：Obsidian 是否安装、Git 备份、云同步、首个项目（如未确认）
```

若任一步失败、目录已存在、无权限或环境不满足，立即停下说明具体阻塞，不继续写入、不假报成功。

## 9. 用户可直接复制的一句话

```text
请阅读并严格按这个仓库的 AI_INSTALL.md 部署 Obsidian 知识库：
https://github.com/<owner>/obsidian-agent-kb
目标路径由我先告知；不要覆盖已有目录，不编造我的个人资料，部署后跑 brief/facts/verify/check 并如实汇报。
```
