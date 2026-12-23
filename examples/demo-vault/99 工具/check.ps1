<#
  体检脚本 check.ps1 —— 只读体检（不修改库内文件）
  用法（Windows PowerShell 默认禁止运行脚本，必须带 -ExecutionPolicy Bypass）：
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/check.ps1"
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/check.ps1" -Days 30 -Save
  也可以直接双击 99 工具/check.cmd

  检查项（对应 AGENTS.md 第八节 8.3）：
    1 断链        2 孤立页      3 Raw 疑似未登记   4 index 缺页
    5 04 未回写   6 元数据      7 日期/待办        8 同步错误
#>
[CmdletBinding()]
param(
  [string]$Root = '',
  [int]$Days = 30,
  [switch]$Save
)
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }

$ErrorActionPreference = 'Stop'
$today = Get-Date
$cutoff = $today.AddDays(-$Days).Date
$skipDirs = @('个人知识库', '.dsh', '.obsidian', '.trash', '.sync-vault', '_OneDriveSyncLogs', '99 工具', '99 提示词库', '00 索引\体检')

function Rel([System.IO.FileInfo]$f) { return $f.FullName.Substring($Root.Length + 1) }
function Norm([string]$s) {
  $s = $s -replace '^\d{4}-\d{1,2}-\d{1,2}\s*[：:·\-]?\s*', ''
  $s = $s -replace '[\s（）()：:、，,。.\-_–—]', ''
  return $s
}
function Section([string]$title, [object[]]$items) {
  Write-Output ''
  Write-Output "== $title =="
  if ($null -eq $items -or $items.Count -eq 0) { Write-Output '  OK' }
  else { $items | ForEach-Object { Write-Output "  - $_" } }
}

$allFiles = Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object {
  $r = Rel $_
  (-not ($skipDirs | Where-Object { $r -like "$_*" })) -and ($_.Name -notlike '.*')
}
$mdFiles = @($allFiles | Where-Object { $_.Extension -eq '.md' })
$names = @{}
foreach ($f in $mdFiles) { $names[$f.BaseName] = $true }

# ---------- 1 断链 + 2 孤立页 ----------
$outLinks = @{}; $inLinks = @{}; $broken = @()
foreach ($f in $mdFiles) {
  $text = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8
  $targets = @()
  foreach ($m in [regex]::Matches($text, '\[\[([^\]]+)\]\]')) {
    $x = $m.Groups[1].Value
    $lp = (($x -replace '\\\|', '|') -split '\|')[0]
    $base = (($lp -split '#')[0] -split '/')[-1] -replace '\.md$', ''
    if ($base -match '\.(png|jpg|jpeg|gif|svg|pdf|docx|xlsx|doc|xlsm|ofd|excalidraw|base|ps1)$') { continue }
    if ([string]::IsNullOrWhiteSpace($base) -or $base -eq '…' -or $base -eq '文件名') { continue }
    $targets += $base
    if ($names.ContainsKey($base)) {
      if (-not $inLinks.ContainsKey($base)) { $inLinks[$base] = 0 }
      $inLinks[$base]++
    }
    else {
      $broken += [pscustomobject]@{ From = $f.BaseName; To = $base; IsLog = ($f.Name -eq 'log.md') }
    }
  }
  $outLinks[$f.BaseName] = ($targets | Select-Object -Unique).Count
}
$brokenReal = @($broken | Where-Object { -not $_.IsLog } | Sort-Object From, To -Unique)
$brokenLog = @($broken | Where-Object { $_.IsLog } | Sort-Object To -Unique)

$orphans = @()
foreach ($f in $mdFiles) {
  $b = $f.BaseName
  if ((-not $inLinks.ContainsKey($b)) -and ($outLinks[$b] -eq 0)) { $orphans += (Rel $f) }
}

# ---------- 3 Raw 疑似未登记 ----------
$idxPath = Join-Path $Root '02 Wiki\资料索引.md'
$idxText = if (Test-Path $idxPath) { Get-Content -LiteralPath $idxPath -Raw -Encoding UTF8 } else { '' }
$idxNorm = Norm $idxText
$rawFiles = @($allFiles | Where-Object { (Rel $_) -like '01 收进来 Raw*' -and $_.LastWriteTime -ge $cutoff })
$rawMissing = @()
foreach ($f in $rawFiles) {
  $baseHit = $idxText.Contains($f.BaseName) -or $idxText.Contains($f.Name)
  $n = Norm $f.BaseName
  $token = if ($n.Length -ge 4) { $n.Substring(0, [Math]::Min(8, $n.Length)) } else { $n }
  $tokenHit = $false
  if ($token.Length -ge 4 -and $idxNorm.Contains($token)) { $tokenHit = $true }
  if (-not ($baseHit -or $tokenHit)) { $rawMissing += (Rel $f) }
}

# ---------- 4 index 缺页 ----------
$indexPath = Join-Path $Root '00 索引\index.md'
$indexText = if (Test-Path $indexPath) { Get-Content -LiteralPath $indexPath -Raw -Encoding UTF8 } else { '' }
$idxMissing = @()
foreach ($f in $mdFiles | Where-Object { (Rel $_) -like '02 Wiki*' }) {
  if ($indexText -notmatch [regex]::Escape($f.BaseName)) { $idxMissing += (Rel $f) }
}

# ---------- 5 04 未回写项目页（只查 md 交付件） ----------
$projDir = Join-Path $Root '03 Projects 我的项目'
$projText = ''
if (Test-Path $projDir) {
  $projText = (@(Get-ChildItem -LiteralPath $projDir -Recurse -File -Filter *.md | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 }) -join "`n")
}
$outDir = Join-Path $Root '04 Outputs 输出成果'
$outMissing = @()
if (Test-Path $outDir) {
  $outMissing = @(Get-ChildItem -LiteralPath $outDir -File -Filter *.md | Where-Object { $_.Name -notlike '_*' -and $projText -notmatch [regex]::Escape($_.BaseName) } | ForEach-Object { $_.Name })
}

# ---------- 5.5 归档候选（05 规则：月度主题页次月 1–7 日） ----------
$monthStart = Get-Date -Year $today.Year -Month $today.Month -Day 1 -Hour 0 -Minute 0 -Second 0
$archiveCandidates = @()
$topicDir = Join-Path $Root '02 Wiki\主题'
if (Test-Path $topicDir) {
  foreach ($f in Get-ChildItem -LiteralPath $topicDir -File -Filter *.md) {
    if ($f.BaseName -match '^(\d{1,2})月') {
      $lines = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8 -TotalCount 8)
      $st = (($lines | Where-Object { $_ -match '^生命周期:' }) -replace '^生命周期:\s*', '')
      if ($st -ne '归档' -and $f.LastWriteTime -lt $monthStart) {
        $archiveCandidates += ("{0}（{1} 月页，文件修改 {2}；未闭环事项需先移交）" -f $f.Name, $Matches[1], $f.LastWriteTime.ToString('yyyy-MM-dd'))
      }
    }
  }
}

# ---------- 6 元数据 ----------
$metaFiles = @($mdFiles | Where-Object { (Rel $_) -match '^(02 Wiki|03 Projects 我的项目|04 Outputs 输出成果|05 Archives 历史输出归档)' })
$noFm = @(); $stale = @()
foreach ($f in $metaFiles) {
  $lines = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8)
  if ($lines.Count -eq 0 -or $lines[0] -ne '---') { $noFm += (Rel $f); continue }
  $end = 1
  while ($end -lt $lines.Count -and $lines[$end] -ne '---') { $end++ }
  $fm = ($lines[1..($end - 1)] -join "`n")
  $missing = @()
  $isArchived = ($fm -match '(?ms)^生命周期[：:]\s*(?:-\s*)?归档')
  if ($fm -match '(?m)^更新日期:\s*(\d{4}-\d{2}-\d{2})') {
    $d = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null)
    if ($d -lt $cutoff -and -not $isArchived) { $stale += ("{0}（更新日期: {1}）" -f (Rel $f), $Matches[1]) }
  }
  else { $missing += '更新日期' }
  if ($fm -notmatch '(?m)^页面类型:\s*\S') { $missing += '页面类型' }
  if ($fm -notmatch '(?m)^生命周期:\s*\S') { $missing += '生命周期' }
  if ($missing.Count -gt 0) { $noFm += ("{0}（缺 {1}）" -f (Rel $f), ($missing -join '、')) }
}

# ---------- 7 日期与待办 ----------
$dateIssues = @()
$mainPath = Join-Path $Root '当前主线.md'
if (Test-Path $mainPath) {
  $main = ((Get-Content -LiteralPath $mainPath -Raw -Encoding UTF8) -split '(?m)^## 资料与沿革',2)[0]
  if ($main -match '下次校对\*{0,2}[：:]?\s*(\d{4}-\d{2}-\d{2})') {
    $next = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null)
    if ($next -lt $today.Date) { $dateIssues += ("当前主线 下次校对 {0} 已过期" -f $Matches[1]) }
    elseif ($next -eq $today.Date) { $dateIssues += ("当前主线 {0} 今天到期" -f $Matches[1]) }
  }
  else { $dateIssues += '当前主线 未找到「下次校对」日期' }
  foreach ($m in [regex]::Matches($main, '\|\s*[^|]*\|\s*[^|]*\|\s*\*\*(\d{4}-\d{2}-\d{2})\*\*\s*\|')) {
    $d = [datetime]::ParseExact($m.Groups[1].Value, 'yyyy-MM-dd', $null)
    if ($d -lt $today.Date) { $dateIssues += ("承诺节点 {0} 已过，需确认状态" -f $m.Groups[1].Value) }
  }
}
$pcPath = Join-Path $Root '02 Wiki\判断候选\判断候选.md'
if (Test-Path $pcPath) {
  $pcText = Get-Content -LiteralPath $pcPath -Raw -Encoding UTF8
  $current = ($pcText -split '(?m)^## 原始记录',2)[0]
  $queue = [regex]::Match($current,'(?ms)^## 需要决定[ \t]*\r?\n(.*?)(?=^## |\z)')
  $pcCount = ([regex]::Matches($current,'(?m)^(?:> ?)?\|\s*\d+\s*\|')).Count
  $pcNeed = ([regex]::Matches($queue.Value,'(?m)^(?:> ?)?\|\s*\d+\s*\|')).Count
  if (-not $queue.Success -or $pcNeed -gt 3) { $dateIssues += '判断分区需要核对，请运行 verify.ps1' }
  Write-Output ("判断登记 {0} 条，须本人选择 {1} 条" -f $pcCount, $pcNeed)
}

# ---------- 8 同步 ----------
$errCount = 0; $errSamples = @(); $conflicts = @()
$syncDir = Join-Path $Root '_OneDriveSyncLogs'
if (Test-Path $syncDir) {
  $recent = @(Get-ChildItem -LiteralPath $syncDir -File -Filter *.md | Where-Object { $_.LastWriteTime -ge $today.AddDays(-7) })
  foreach ($sf in $recent) {
    $hits = @(Select-String -LiteralPath $sf.FullName -Pattern '\[ERR\]' -Encoding UTF8)
    $errCount += $hits.Count
    if ($hits.Count -gt 0) {
      foreach ($h in ($hits | Select-Object -Last 2)) {
        $line = $h.Line.Trim()
        $errSamples += ($sf.Name + ":" + $line.Substring(0, [Math]::Min(110, $line.Length)))
      }
    }
  }
}
$conflicts = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue |
  Where-Object { $_.Name -match 'conflict|冲突' -and $_.FullName -notmatch '个人知识库|\.obsidian|\.trash' } |
  ForEach-Object { Rel $_ } | Select-Object -First 20)

# ---------- 输出 ----------
Write-Output "知识库体检 · $($today.ToString('yyyy-MM-dd HH:mm')) · 范围 $Root"
Section '断链（不含 log 历史）' @($brokenReal | ForEach-Object { "$($_.From) → $($_.To)" })
Section 'log 历史死链（按只追加保留）' @($brokenLog | ForEach-Object { $_.To })
Section '孤立页（无入链且无出链）' $orphans
Section "Raw 近 $Days 天疑似未登记（需人工核对）" $rawMissing
Section 'index 缺页' $idxMissing
Section '04 未回写项目页' $outMissing
Section '归档候选（05 规则）' $archiveCandidates
Section '缺元数据' $noFm
Section '元数据过期' $stale
Section '日期与待办' $dateIssues
Section "同步 ERROR（近 7 天，共 $errCount 行）" @($errSamples | Select-Object -First 8)
Section '冲突文件' $conflicts

$summary = [ordered]@{
  '断链（非 log）'   = $brokenReal.Count
  'log 历史死链'     = $brokenLog.Count
  '孤立页'           = $orphans.Count
  'Raw 疑似未登记'   = $rawMissing.Count
  'index 缺页'       = $idxMissing.Count
  '04 未回写'        = $outMissing.Count
  '归档候选'         = $archiveCandidates.Count
  '缺元数据'         = $noFm.Count
  '元数据过期'       = $stale.Count
  '日期与待办问题'   = $dateIssues.Count
  '同步 ERROR 行'    = $errCount
  '冲突文件'         = $conflicts.Count
}
Write-Output ''
Write-Output '== 汇总 =='
$summary.GetEnumerator() | ForEach-Object { Write-Output ("  {0}: {1}" -f $_.Key, $_.Value) }

if ($Save) {
  $reportDir = Join-Path $Root '00 索引\体检'
  if (-not (Test-Path $reportDir)) { New-Item -ItemType Directory -Path $reportDir -Force | Out-Null }
  $reportPath = Join-Path $reportDir ("体检-{0}.md" -f $today.ToString('yyyyMMdd-HHmm'))
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine('# 知识库体检报告')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine(("> 生成：{0}　范围：{1}" -f $today.ToString('yyyy-MM-dd HH:mm'), $Root))
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('## 汇总')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('| 项 | 数量 |')
  [void]$sb.AppendLine('|---|---|')
  foreach ($k in $summary.Keys) { [void]$sb.AppendLine("| $k | $($summary[$k]) |") }
  $details = @(
    @('断链（不含 log 历史）', @($brokenReal | ForEach-Object { "$($_.From) → $($_.To)" })),
    @('log 历史死链', @($brokenLog | ForEach-Object { $_.To })),
    @('孤立页', $orphans),
    @("Raw 近 $Days 天疑似未登记", $rawMissing),
    @('index 缺页', $idxMissing),
    @('04 未回写项目页', $outMissing),
    @('缺元数据', $noFm),
    @('元数据过期', $stale),
    @('日期与待办', $dateIssues),
    @('同步 ERROR', @($errSamples | Select-Object -First 20)),
    @('冲突文件', $conflicts)
  )
  foreach ($d in $details) {
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("## $($d[0])")
    [void]$sb.AppendLine('')
    if ($d[1].Count -eq 0) { [void]$sb.AppendLine('无') }
    else { foreach ($line in $d[1]) { [void]$sb.AppendLine("- $line") } }
  }
  [System.IO.File]::WriteAllText($reportPath, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
  Write-Output ''
  Write-Output "报告已保存：$reportPath"
}
