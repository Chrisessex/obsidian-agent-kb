<#
  brief.ps1 -- 只读开工简报（当前段 + 精简取数）

  用途：每次新会话开场、日常整理新材料第一步。只吐当前有效段和 Raw 近期文件，
        不读折叠的「资料与沿革」「原始记录」，不输出个人知识库标签全量表。
        完整统计/体检仍用 facts.ps1、verify.ps1、check.ps1。

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/brief.ps1"
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/brief.ps1" -Days 14 -LogEntries 5

  只读：不写任何文件。
#>
[CmdletBinding()]
param(
  [string]$Root,
  [int]$Days = 7,
  [int]$LogEntries = 3
)

$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$today = Get-Date
$cutoff = $today.AddDays(-$Days)

$out = New-Object System.Text.StringBuilder
function W([string]$s) { [void]$out.AppendLine($s); Write-Output $s }
function Section([string]$title) { W ''; W ("## {0}" -f $title) }

function Write-UntilSection([string]$rel, [string]$stopPattern) {
  $p = Join-Path $Root $rel
  if (-not (Test-Path -LiteralPath $p)) { W ("  ⚠️ 缺少文件：{0}" -f $rel); return }
  $lines = Get-Content -LiteralPath $p -Encoding UTF8
  $stop = New-Object System.Text.RegularExpressions.Regex($stopPattern)
  $cut = $lines.Count
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($stop.IsMatch($lines[$i])) { $cut = $i; break }
  }
  $missingStop = ($cut -eq $lines.Count)
  $limit = if ($missingStop) { [Math]::Min($lines.Count, 80) } else { $cut }
  for ($i = 0; $i -lt $limit; $i++) { W $lines[$i] }
  if ($missingStop) {
    W ("  ⚠️ 未找到截断标题（{0}）：只显示前 {1} 行，请核对规则或标题。" -f $stopPattern, $limit)
  }
}

function Write-FullPage([string]$rel) {
  $p = Join-Path $Root $rel
  if (-not (Test-Path -LiteralPath $p)) { W ("  ⚠️ 缺少文件：{0}" -f $rel); return }
  foreach ($l in (Get-Content -LiteralPath $p -Encoding UTF8)) { W $l }
}

W ("# 开工简报  {0}  只读；范围 {1}" -f $today.ToString('yyyy-MM-dd HH:mm'), $Root)
W ("# 只输出当前段；折叠的「资料与沿革」「原始记录」按需再查。Raw 窗口 {0} 天，log 最近 {1} 条。" -f $Days, $LogEntries)

Section '一、关于我（全文）'
Write-FullPage '关于我.md'

Section '二、当前主线（到「资料与沿革」前）'
Write-UntilSection '当前主线.md' '^##\s+资料与沿革\s*$'

Section '三、项目现场（所有已建项目；到「资料与沿革」前：本周行动／需要决定／接下来／已形成输出）'
$projectRoot = Join-Path $Root '03 Projects 我的项目'
$projectSites = @()
if (Test-Path -LiteralPath $projectRoot) {
  $projectSites = @(Get-ChildItem -LiteralPath $projectRoot -Recurse -File -Filter '*项目现场.md' -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -notlike '_模板*' } | Sort-Object FullName)
}
if ($projectSites.Count -eq 0) {
  W '  （尚未建立项目现场。可复制 99 工具/模板/项目现场模板.md 到 03 Projects 我的项目/<项目名>/项目现场.md 后使用。）'
} else {
  foreach ($site in $projectSites) {
    W ''
    $projectName = Split-Path -Leaf (Split-Path -Parent $site.FullName)
    W ("### 项目｜{0}" -f $projectName)
    $relSite = $site.FullName.Substring($Root.Length + 1)
    Write-UntilSection $relSite '^##\s+资料与沿革\s*$'
  }
}

Section '四、判断候选（到「原始记录」前：需要决定／查证与观察／已办反馈／本人裁定）'
Write-UntilSection '02 Wiki/判断候选/判断候选.md' '^##\s+原始记录\s*$'

Section '五、全局目录 index'
Write-FullPage '00 索引/index.md'

Section ("六、操作日志（最后 {0} 条主条目及其明细）" -f $LogEntries)
$logPath = Join-Path $Root '00 索引/log.md'
if (Test-Path -LiteralPath $logPath) {
  $logLines = @(Get-Content -LiteralPath $logPath -Encoding UTF8)
  $starts = @()
  for ($i = 0; $i -lt $logLines.Count; $i++) { if ($logLines[$i] -match '^- ') { $starts += $i } }
  if ($starts.Count -gt 0) {
    $from = $starts[[Math]::Max(0, $starts.Count - $LogEntries)]
    for ($i = $from; $i -lt $logLines.Count; $i++) { W $logLines[$i] }
  } else { W '  （无日志条目）' }
} else { W '  ⚠️ 缺少 00 索引/log.md' }

Section '七、精简取数（磁盘实数；完整标签/待确认统计另跑 facts.ps1）'
$skipDirs = @('.dsh', '.obsidian', '.trash', '.sync-vault', '_OneDriveSyncLogs', 
              '99 工具', '99 提示词库', '00 索引\体检', '_附件')
function Rel([System.IO.FileInfo]$f) { return $f.FullName.Substring($Root.Length + 1) }
function InSkip([string]$rel) {
  foreach ($d in $skipDirs) { if ($rel -eq $d -or $rel.StartsWith($d + '\')) { return $true } }
  return $false
}
$workFiles = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object {
  $r = Rel $_; (-not (InSkip $r)) -and (-not $r.StartsWith('个人知识库\')) -and ($_.Name -notlike '.*')
})
$workMd = @($workFiles | Where-Object { $_.Extension -eq '.md' })
$rawFiles = @($workFiles | Where-Object { (Rel $_) -like '01 收进来 Raw*' })
$rawMd = @($rawFiles | Where-Object { $_.Extension -eq '.md' })
$kbPath = Join-Path $Root '个人知识库'
$kbMd = @()
if (Test-Path -LiteralPath $kbPath) {
  $kbMd = @(Get-ChildItem -LiteralPath $kbPath -Recurse -File -Filter '*.md' -Force -ErrorAction SilentlyContinue)
}
$recentWork = @($workMd | Where-Object { $_.LastWriteTime -ge $cutoff })
$recentKb = @($kbMd | Where-Object { $_.LastWriteTime -ge $cutoff })
$rawRecent = @($rawFiles | Where-Object { $_.LastWriteTime -ge $cutoff } | Sort-Object LastWriteTime)
W ("  工作区 md {0}｜Raw 文件 {1}（md {2}）｜个人知识库 md {3}｜近 {4} 天改动：工作区 {5} 篇／个人库 {6} 篇" -f $workMd.Count, $rawFiles.Count, $rawMd.Count, $kbMd.Count, $Days, $recentWork.Count, $recentKb.Count)
W ("  Raw 近 {0} 天新增/改动：{1} 个" -f $Days, $rawRecent.Count)
foreach ($f in $rawRecent) { W ("    {0}  {1,8}B  {2}" -f $f.LastWriteTime.ToString('MM-dd HH:mm'), $f.Length, (Rel $f)) }
foreach ($w in @(
  @('00 索引\index.md', '页面清单'), @('00 索引\log.md', '操作日志'), @('02 Wiki\资料索引.md', '材料登记'),
  @('首页.md', '导航入口'), @('AGENTS.md', '规则'))) {
  $p = Join-Path $Root $w[0]
  if (Test-Path -LiteralPath $p) {
    $f = Get-Item -LiteralPath $p
    $age = [int]($today - $f.LastWriteTime).TotalDays
    W ("  {0,-10} 更新 {1}（{2} 天前）" -f $w[1], $f.LastWriteTime.ToString('MM-dd HH:mm'), $age)
  } else { W ("  {0,-10} ⚠️ 缺少 {1}" -f $w[1], $w[0]) }
}
if (Test-Path -LiteralPath $logPath) {
  $entries = @(Get-Content -LiteralPath $logPath -Encoding UTF8 | Where-Object { $_ -match '^- ' })
  if ($entries.Count -gt 0) {
    $last = $entries[$entries.Count - 1]
    W ("  log 共 {0} 条；最后一条：{1}" -f $entries.Count, $last.Substring(0, [Math]::Min(150, $last.Length)))
  }
}
W ''
Write-Output '—— 简报结束；历史附栏与完整统计类数据按需另查，不默认加载。——'
