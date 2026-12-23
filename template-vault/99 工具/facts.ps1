<#
  facts.ps1 —— 只读取数脚本（不修改任何文件）

  用途：健康检查／全库统计时一次取全量实数，替代东查一条西查一条。
        日常开场与整理先用 brief.ps1（当前段＋精简取数）；本脚本不再默认每轮跑两次。

  用法（Windows PowerShell 默认禁止运行脚本，必须带 -ExecutionPolicy Bypass）：
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/facts.ps1"
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/facts.ps1" -Days 14
  也可以直接双击 99 工具/facts.cmd

  输出六段：
    1 库概览        工作区各目录 md 数、Raw 文件总数与最近新增数
    2 个人知识库    按目录计数、收集箱待处理／已处理
    3 标签分布      标签总数、按轴（领域／行业／议题）、有标签／无标签篇数
    4 近期改动      近 N 天新增或改动的页（工作区 ＋ 个人知识库）
    5 Raw 近 N 天   Raw 里新增的 md／二进制（配合 资料索引 判增量）
    6 索引新鲜度    index／log／资料索引／首页 的最后修改时间与距今
    7 待确认        全库 `⚠️ 待确认` 命中数（按页汇总）

  只读：不加 -Save 不写盘；带 -Save 只写一份报告到 00 索引/体检/，不改任何内容页。
#>
[CmdletBinding()]
param(
  [string]$Root,
  [int]$Days = 7,
  [switch]$Save
)

$ErrorActionPreference = 'Stop'
# PS 5.1 在 [CmdletBinding()] 下 param 默认值里取不到 $PSScriptRoot（为空），故改在体内取
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$today = Get-Date
$cutoff = $today.AddDays(-$Days)

$kbPath = Join-Path $Root '个人知识库'
$skipDirs = @('.dsh', '.obsidian', '.trash', '.sync-vault', '_OneDriveSyncLogs', 
              '99 工具', '99 提示词库', '00 索引\体检', '_附件')

$sb = New-Object System.Text.StringBuilder
function W([string]$s) { [void]$sb.AppendLine($s); Write-Output $s }
function Head([string]$t) { W ''; W "== $t ==" }

W ("# 库现状取数  {0}  范围：{1}" -f $today.ToString('yyyy-MM-dd HH:mm'), $Root)
W ("# 近期窗口：{0} 天（{1} 起）  只读" -f $Days, $cutoff.ToString('yyyy-MM-dd'))

function Rel([System.IO.FileInfo]$f) { return $f.FullName.Substring($Root.Length + 1) }
function InSkip([string]$rel) {
  foreach ($d in $skipDirs) { if ($rel -eq $d -or $rel.StartsWith($d + '\')) { return $true } }
  return $false
}

# ---------- 取全量文件 ----------
$workFiles = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object {
  $r = Rel $_
  (-not (InSkip $r)) -and (-not $r.StartsWith('个人知识库\')) -and ($_.Name -notlike '.*')
})
$workMd = @($workFiles | Where-Object { $_.Extension -eq '.md' })
$rawFiles = @($workFiles | Where-Object { (Rel $_) -like '01 收进来 Raw*' })

$kbFiles = @()
$kbMd = @()
if (Test-Path -LiteralPath $kbPath) {
  $kbFiles = @(Get-ChildItem -LiteralPath $kbPath -Recurse -File -Force -ErrorAction SilentlyContinue)
  $kbMd = @($kbFiles | Where-Object { $_.Extension -eq '.md' })
}

# ---------- 1 库概览 ----------
Head '1 库概览（工作区，不含个人知识库／工具／回收站）'
W ("  md 总篇数        : {0}" -f $workMd.Count)
W ("  全部文件（含原件）: {0}" -f $workFiles.Count)
W ("  Raw 文件          : {0}（其中 md {1}）" -f $rawFiles.Count, (@($rawFiles | Where-Object { $_.Extension -eq '.md' }).Count))
$topDirs = @($workFiles | ForEach-Object { $r = Rel $_; $p = $r.Split('\'); if ($p.Count -gt 1) { $p[0] } else { '(库根)' } } |
  Group-Object | Sort-Object Count -Descending)
foreach ($g in $topDirs) {
  $mdN = @($workFiles | Where-Object { $r = Rel $_; $r.StartsWith($g.Name + '\') -and $_.Extension -eq '.md' }).Count
  W ("    {0,-22} 文件 {1,4}  md {2,4}" -f $g.Name, $g.Count, $mdN)
}

# ---------- 2 个人知识库 ----------
Head '2 个人知识库计数（只读，按磁盘实数）'
if ($kbMd.Count -eq 0) {
  W '  目录不存在或为空'
} else {
  W ("  md 总篇数 : {0}" -f $kbMd.Count)
  $kbTop = @($kbMd | ForEach-Object {
    $r = $_.FullName.Substring($kbPath.Length + 1); $p = $r.Split('\'); if ($p.Count -gt 1) { $p[0] } else { '(库根)' }
  } | Group-Object | Sort-Object Count -Descending)
  foreach ($g in $kbTop) {
    $n = $g.Count
    $extra = ''
    if ($g.Name -like '00 收集箱*') {
      $done = @($kbMd | Where-Object { $_.FullName -like "*$($g.Name)\_已处理\*" }).Count
      $note = @($kbMd | Where-Object { $_.FullName -like "*$($g.Name)\_收集箱说明.md" }).Count
      $pend = $n - $done - $note
      $extra = "（已处理 $done，待处理 $pend）" + $(if ($pend -eq 0) { '  ✅ 收集箱空' } else { '  ⚠️ 有待处理' })
    }
    W ("    {0,-40} {1,4}{2}" -f $g.Name, $n, $extra)
  }
}

# ---------- 3 标签分布 ----------
Head '3 标签分布（解析 frontmatter tags，块状列表与内联数组都认）'
$tagCount = @{}
$noFm = @()
$noTag = @()
$kbNoFm = 0
foreach ($f in $kbMd) {
  $txt = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8
  $m = [regex]::Match($txt, '(?s)^\uFEFF?---\r?\n(.*?)\r?\n---')
  if (-not $m.Success) { $kbNoFm++; $noFm += $f.BaseName; continue }
  $fm = $m.Groups[1].Value
  $tags = @()
  $bm = [regex]::Match($fm, '(?m)^tags:[ \t]*\r?\n((?:[ \t]+-[ \t]*.+\r?\n?)+)')
  if ($bm.Success) {
    $tags = @([regex]::Matches($bm.Groups[1].Value, '(?m)^[ \t]+-[ \t]*(.+?)\s*$') | ForEach-Object { $_.Groups[1].Value.Trim().Trim('"', "'") })
  } else {
    $im = [regex]::Match($fm, '(?m)^tags:[ \t]*\[(.*?)\]')
    if ($im.Success) { $tags = @($im.Groups[1].Value.Split(',') | ForEach-Object { $_.Trim().Trim('"', "'") } | Where-Object { $_ }) }
  }
  $tags = @($tags | Where-Object { $_ })
  if ($tags.Count -eq 0) { $noTag += $f.BaseName; continue }
  foreach ($t in $tags) { if ($tagCount.ContainsKey($t)) { $tagCount[$t]++ } else { $tagCount[$t] = 1 } }
}
W ("  不同标签值 : {0}" -f $tagCount.Count)
foreach ($axis in @('领域/', '行业/', '议题/')) {
  $vals = @($tagCount.Keys | Where-Object { $_ -like "$axis*" } | Sort-Object)
  W ("  {0,-6} : {1,3} 个  →  {2}" -f $axis.TrimEnd('/'), $vals.Count, ($(if ($vals.Count) { ($vals | ForEach-Object { "$_($($tagCount[$_]))" }) -join '、' } else { '无' })))
}
$other = @($tagCount.Keys | Where-Object { $_ -notlike '领域/*' -and $_ -notlike '行业/*' -and $_ -notlike '议题/*' } | Sort-Object)
W ("  其他轴 : {0} 个  →  {1}" -f $other.Count, $(if ($other.Count) { ($other | ForEach-Object { "$_($($tagCount[$_]))" }) -join '、' } else { '无' }))
W ("  有标签 : {0} 篇　无标签 : {1} 篇　无 frontmatter : {2} 篇" -f ($kbMd.Count - $noTag.Count - $kbNoFm), $noTag.Count, $kbNoFm)
if ($noFm.Count) { W ("    无 frontmatter：{0}" -f (($noFm | Select-Object -First 12) -join '、')) }
if ($noTag.Count) { W ("    有 frontmatter 但无 tags：{0}" -f (($noTag | Select-Object -First 12) -join '、')) }

# ---------- 4 近期改动 ----------
Head ("4 近 {0} 天新增或改动的页" -f $Days)
$recentWork = @($workMd | Where-Object { $_.LastWriteTime -ge $cutoff } | Sort-Object LastWriteTime)
W ("  工作区 md : {0} 篇" -f $recentWork.Count)
foreach ($f in $recentWork) { W ("    {0}  {1,7}B  {2}" -f $f.LastWriteTime.ToString('MM-dd HH:mm'), $f.Length, (Rel $f)) }
$recentKb = @($kbMd | Where-Object { $_.LastWriteTime -ge $cutoff } | Sort-Object LastWriteTime)
W ("  个人知识库 : {0} 篇" -f $recentKb.Count)
foreach ($f in ($recentKb | Select-Object -Last 30)) {
  W ("    {0}  {1,7}B  {2}" -f $f.LastWriteTime.ToString('MM-dd HH:mm'), $f.Length, $f.FullName.Substring($kbPath.Length + 1))
}
if ($recentKb.Count -gt 30) { W ("    …另有 {0} 篇较早，略" -f ($recentKb.Count - 30)) }

# ---------- 5 Raw 近 N 天 ----------
Head ("5 Raw 近 {0} 天新增／改动的文件（判增量用）" -f $Days)
$rawRecent = @($rawFiles | Where-Object { $_.LastWriteTime -ge $cutoff } | Sort-Object LastWriteTime)
W ("  共 {0} 个" -f $rawRecent.Count)
foreach ($f in $rawRecent) {
  W ("    {0}  {1,8}B  {2}" -f $f.LastWriteTime.ToString('MM-dd HH:mm'), $f.Length, (Rel $f))
}

# ---------- 6 索引新鲜度 ----------
Head '6 索引页新鲜度'
$watch = @(
  @('00 索引\index.md', '页面清单'),
  @('00 索引\log.md', '操作日志'),
  @('02 Wiki\资料索引.md', '材料登记'),
  @('首页.md', '导航入口'),
  @('AGENTS.md', '规则')
)
foreach ($w in $watch) {
  $p = Join-Path $Root $w[0]
  if (Test-Path -LiteralPath $p) {
    $f = Get-Item -LiteralPath $p
    $age = [int]($today - $f.LastWriteTime).TotalDays
    $flag = if ($age -gt 30) { '  ⚠️ 超 30 天未动' } else { '' }
    W ("  {0,-22} {1}  {2,7}B  {3} 天前{4}" -f $w[1], $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm'), $f.Length, $age, $flag)
  } else {
    W ("  {0,-22} ⚠️ 不存在：{1}" -f $w[1], $w[0])
  }
}
$logPath = Join-Path $Root '00 索引\log.md'
if (Test-Path -LiteralPath $logPath) {
  $logTail = @(Get-Content -LiteralPath $logPath -Encoding UTF8 | Where-Object { $_ -match '^- ' })
  W ("  log 条目 : {0} 条；最后一条：{1}" -f $logTail.Count, $(if ($logTail.Count) { $logTail[-1].Substring(0, [Math]::Min(110, $logTail[-1].Length)) } else { '无' }))
}

# ---------- 7 待确认 ----------
Head '7 「⚠️ 待确认」命中（按页汇总）'
$waiting = @()
$waitFiles = @($workMd | Where-Object { $r = Rel $_; $r -like '02 Wiki*' -or $r -like '03 Projects 我的项目*' -or $r -like '04 Outputs 输出成果*' -or $r -eq '当前主线.md' })
foreach ($f in $waitFiles) {
  $t = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8
  if ($f.FullName.StartsWith((Join-Path $Root '02 Wiki\')) -or $f.FullName.StartsWith((Join-Path $Root '03 Projects 我的项目\')) -or $f.FullName -eq (Join-Path $Root '当前主线.md')) {
    $t = ($t -split '(?m)^## (?:资料与沿革|原始记录)[ \t]*\r?$', 2)[0]
  }
  $c = ([regex]::Matches($t, '⚠️\s*待确认')).Count
  if ($c -gt 0) { $waiting += [pscustomobject]@{ Name = $f.BaseName; N = $c } }
}
$waiting = @($waiting | Sort-Object N -Descending)
W ("  共 {0} 页／{1} 处" -f $waiting.Count, (@($waiting | ForEach-Object { $_.N }) | Measure-Object -Sum).Sum)
foreach ($x in ($waiting | Select-Object -First 15)) { W ("    {0,-34} {1} 处" -f $x.Name, $x.N) }

# ---------- 汇总一行 ----------
Head '汇总'
W ("  工作区 md {0}｜Raw 文件 {1}｜个人知识库 md {2}｜标签 {3}｜近 {4} 天改动（工作区 {5}／个人库 {6}）" -f `
   $workMd.Count, $rawFiles.Count, $kbMd.Count, $tagCount.Count, $Days, $recentWork.Count, $recentKb.Count)

# ---------- 可选存档 ----------
if ($Save) {
  $dir = Join-Path $Root '00 索引\体检'
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $out = Join-Path $dir ("取数-{0}.md" -f $today.ToString('yyyyMMdd-HHmm'))
  [System.IO.File]::WriteAllText($out, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
  Write-Output ''
  Write-Output "报告已保存：$out"
}
