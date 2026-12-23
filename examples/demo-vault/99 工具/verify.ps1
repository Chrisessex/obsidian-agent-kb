<#
  verify.ps1 -- close-out verification (READ ONLY, changes no files)

  Purpose: run once after a batch of edits is on disk, replacing ad-hoc inline
  check scripts. An ad-hoc script that is itself wrong yields a false alarm,
  which costs more time than not checking. See AGENTS.md section 4, item 4.

  Usage (script execution is disabled by default on Windows PowerShell):
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/verify.ps1"
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/verify.ps1" -Files "02 Wiki/主题/营销与产品.md"
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/verify.ps1" -Files "a.md;b.md"
  Or double-click 99 工具/verify.cmd

  NOTE: save this file as UTF-8 with BOM. Windows PowerShell 5.1 reads a
  .ps1 without a UTF-8 BOM as ANSI, which mangles non-ASCII text into parse
  errors. Usage notes live in 说明.md.

  Checks:
    1 table     every row's cell count equals its header's cell count
    2 declared  a heading claiming (N items) must be followed by N data rows
    3 counts    unique decision IDs, original entries, queue and index link
    4 links     every [[wikilink]] target exists (-Files limits the scan)
    5 updated   pages in -Files carry today's 更新日期 in frontmatter

  Exit code: 0 all pass; 1 any FAIL.
#>
[CmdletBinding()]
param(
  [string]$Root,
  [string[]]$Files = @(),
  [switch]$Save
)

$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$today = (Get-Date).Date
$fails = New-Object System.Collections.ArrayList
$notes = New-Object System.Collections.ArrayList
$skipDirs = @('个人知识库', '.dsh', '.obsidian', '.trash', '.sync-vault', '_OneDriveSyncLogs', 
              '99 工具', '99 提示词库', '00 索引\体检', '_附件')
$indexedRoots = '^(00 索引|02 Wiki|03 Projects 我的项目|04 Outputs 输出成果|05 Archives 历史输出归档)'
$metaRoots = '^(02 Wiki|03 Projects 我的项目|04 Outputs 输出成果|05 Archives 历史输出归档)'

function Rel([System.IO.FileInfo]$f) { return $f.FullName.Substring($Root.Length + 1) }
function InSkip([string]$rel) {
  foreach ($d in $skipDirs) { if ($rel -eq $d -or $rel.StartsWith($d + '\')) { return $true } }
  return $false
}
function Fail([string]$msg) { [void]$fails.Add($msg) }
function Note([string]$msg) { [void]$notes.Add($msg) }
function Cells([string]$line) {
  $t = $line -replace '\\\|', [char]1
  return ([regex]::Matches($t, '\|')).Count - 1
}

# ---------- all md (link-target lookup) ----------
$allMd = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue |
  Where-Object { $_.Extension -eq '.md' -and -not (InSkip (Rel $_)) })
$names = @{}
foreach ($f in $allMd) { $names[$f.BaseName] = $true }

# ---------- targets ----------
# Called via -File, "a.md,b.md" arrives as one string; accept , and ; separators.
$fileList = @()
foreach ($p in $Files) { foreach ($q in ($p -split '[,;]')) { if ($q.Trim()) { $fileList += $q.Trim() } } }

if ($fileList.Count -gt 0) {
  $targets = @()
  foreach ($p in $fileList) {
    $full = if ([System.IO.Path]::IsPathRooted($p)) { $p } else { Join-Path $Root $p }
    if (Test-Path -LiteralPath $full) { $targets += (Get-Item -LiteralPath $full) }
    else { Fail "missing file: $p" }
  }
}
else {
  $targets = @($allMd | Where-Object { (Rel $_) -match $indexedRoots })
}

# ---------- per file: tables + declared counts ----------
$tableChecked = 0
$sectionChecked = 0
foreach ($f in $targets) {
  $rel = Rel $f
  $lines = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8)
  # Count tables and headings in collapsed source blocks as well.
  $lines = @($lines | ForEach-Object { $_ -replace '^> ?', '' })
  $n = $lines.Count

  # 1 table cell counts
  $i = 0
  while ($i -lt $n) {
    if (-not $lines[$i].TrimStart().StartsWith('|')) { $i++; continue }
    $j = $i
    while ($j -lt $n -and $lines[$j].TrimStart().StartsWith('|')) { $j++ }
    $head = Cells $lines[$i]
    $tableChecked++
    for ($k = $i; $k -lt $j; $k++) {
      $c = Cells $lines[$k]
      if ($c -ne $head) {
        $snip = $lines[$k].Trim()
        if ($snip.Length -gt 42) { $snip = $snip.Substring(0, 42) + '...' }
        Fail ("{0}:{1} table has {2} cells, header has {3} | {4}" -f $rel, ($k + 1), $c, $head, $snip)
      }
    }
    $i = $j
  }

  # 2 declared count vs actual rows
  # Only a heading whose parenthetical is EXACTLY (N 条/页/行/项) is treated as an
  # item count. Text like (82 个合同包，已启动 6 个) is a description, not a count.
  # If the section holds tables, count table data rows (headers and |---| skipped);
  # only when it has no table do bullet lines count as items.
  $hs = @()
  for ($k = 0; $k -lt $n; $k++) { if ($lines[$k] -match '^(#{1,6})\s') { $hs += $k } }
  for ($a = 0; $a -lt $hs.Count; $a++) {
    $hLine = $lines[$hs[$a]]
    if ($hLine -notmatch '（\s*(\d+)\s*(条|页|行|项|个)\s*）') { continue }
    $declared = [int]$Matches[1]
    $level = ([regex]::Match($hLine, '^(#{1,6})')).Groups[1].Value.Length
    $start = $hs[$a] + 1
    $end = $n
    for ($b = $a + 1; $b -lt $hs.Count; $b++) {
      $lv = ([regex]::Match($lines[$hs[$b]], '^(#{1,6})')).Groups[1].Value.Length
      if ($lv -le $level) { $end = $hs[$b]; break }
    }
    $tblRows = 0
    $bullets = 0
    for ($k = $start; $k -lt $end; $k++) {
      $t = $lines[$k].TrimStart()
      if ($t.StartsWith('|')) {
        if ($lines[$k] -match '^\s*\|[\s\-:|]+\|\s*$') { continue }        # separator
        $next = if ($k + 1 -lt $n) { $lines[$k + 1] } else { '' }
        if ($next -match '^\s*\|[\s\-:|]+\|\s*$') { continue }             # header row
        $tblRows++
      }
      elseif ($t -match '^- ') { $bullets++ }
    }
    $rows = if ($tblRows -gt 0) { $tblRows } else { $bullets }
    $sectionChecked++
    if ($rows -ne $declared) {
      $title = $hLine.Trim()
      if ($title.Length -gt 36) { $title = $title.Substring(0, 36) + '...' }
      Fail ("{0}:{1} heading claims {2}, section has {3} | {4}" -f $rel, ($hs[$a] + 1), $declared, $rows, $title)
    }
  }
}

# ---------- 3 decision register ----------
$pcPath = Join-Path $Root '02 Wiki\判断候选\判断候选.md'
$indexPath = Join-Path $Root '00 索引\index.md'
if ((Test-Path -LiteralPath $pcPath) -and (Test-Path -LiteralPath $indexPath)) {
  $pcText = Get-Content -LiteralPath $pcPath -Raw -Encoding UTF8
  $parts = @($pcText -split '(?m)^## 原始记录[ \t]*\r?$')
  $rx = '(?m)^(?:> ?)?\|\s*(\d+)\s*\|[^\r\n]*'
  if ($parts.Count -ne 2) { Fail 'decision register needs one 原始记录 section' }
  else {
    $seen = @{}
    $original = @{}
    foreach ($m in [regex]::Matches($parts[0], $rx)) {
      $id = $m.Groups[1].Value
      if ($seen.ContainsKey($id)) { Fail "duplicate active ID $id" }
      $seen[$id] = $true
      $row = ($m.Value -replace '\\\|', '／') -split '\|'
      if ($row.Count -ne 6 -or -not $row[3].Trim() -or -not $row[4].Trim()) { Fail "decision $id needs opinion and follow-up" }
    }
    foreach ($m in [regex]::Matches($parts[1], $rx)) {
      $id = $m.Groups[1].Value
      if ($original.ContainsKey($id)) { Fail "duplicate original ID $id" }
      $original[$id] = $true
      if (-not $seen.ContainsKey($id)) { Fail "missing active ID $id" }
    }
    foreach ($id in $seen.Keys) { if (-not $original.ContainsKey($id)) { Fail "missing original ID $id" } }
    $queue = [regex]::Match($parts[0],'(?ms)^## 需要决定[ \t]*\r?\n(.*?)(?=^## |\z)')
    if (-not $queue.Success -or $queue.Value -notmatch '本人意见' -or $queue.Value -notmatch '后续处理') { Fail 'decision queue or required columns missing' }
    $pending = [regex]::Matches($queue.Value, $rx)
    if ($pending.Count -gt 3) { Fail 'more than three decisions' }
    foreach ($m in $pending) {
      $cells = ($m.Value -replace '\\\|', '／') -split '\|'
      if ($cells[3] -match '已办|已完成|忽略|待观察|已解决|认可|否决|裁定') { Fail ("closed decision still pending: " + $m.Groups[1].Value) }
    }
    # Empty decision register is valid for a new vault.
    Note ("decision IDs {0} / originals {1} / pending {2}" -f $seen.Count,$original.Count,$pending.Count)
  }
  if ((Get-Content -LiteralPath $indexPath -Raw -Encoding UTF8) -notmatch '\[\[判断候选(?:\||#|\]\])') { Fail 'index missing decision register link' }
} else { Fail 'missing decision register or index' }

# ---------- 4 broken links ----------
$linkChecked = 0
foreach ($f in $targets) {
  $rel = Rel $f
  $text = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8
  foreach ($m in [regex]::Matches($text, '\[\[([^\]\r\n]+)\]\]')) {
    $x = $m.Groups[1].Value
    $lp = (($x -replace '\\\|', '|') -split '\|')[0]
    $base = (($lp -split '#')[0] -split '/')[-1].Trim()
    if ([string]::IsNullOrWhiteSpace($base) -or $base -eq '…' -or $base -eq '文件名') { continue }
    $isFile = $base -match '\.(png|jpg|jpeg|gif|svg|pdf|docx|doc|xlsx|xlsm|xls|ofd|excalidraw|base|ps1|cmd|md)$'
    $linkChecked++
    if ($isFile) {
      $stem = [System.IO.Path]::GetFileNameWithoutExtension($base)
      if ($names.ContainsKey($stem)) { continue }
      $hit = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq $base })
      if ($hit.Count -gt 0) { continue }
      if ($f.Name -ne 'log.md') { Fail ("{0} missing attachment target: {1}" -f $rel, $base) }
      continue
    }
    if (-not $names.ContainsKey($base)) {
      if ($f.Name -ne 'log.md') { Fail ("{0} broken link: {1}" -f $rel, $base) }
    }
  }
}

# ---------- 5 更新日期 = today (only with -Files) ----------
$dateChecked = 0
if ($fileList.Count -gt 0) {
  foreach ($f in $targets) {
    $rel = Rel $f
    if ($rel -notmatch $metaRoots) { continue }
    $head = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8 -TotalCount 12)
    $m = @($head | Where-Object { $_ -match '^更新日期:\s*(\d{4}-\d{2}-\d{2})' })
    if ($m.Count -eq 0) { Fail ("{0} has no 更新日期" -f $rel); continue }
    $d = [datetime]::ParseExact(($m[0] -replace '^更新日期:\s*', '').Trim(), 'yyyy-MM-dd', $null)
    $dateChecked++
    if ($d -ne $today) {
      Fail ("{0} 更新日期 is {1}, today is {2}" -f $rel, $d.ToString('yyyy-MM-dd'), $today.ToString('yyyy-MM-dd'))
    }
  }
}

# ---------- output ----------
Write-Output ("verify: {0:yyyy-MM-dd HH:mm} | files {1} | {2}" -f (Get-Date), $targets.Count, $Root)
Write-Output ''
Write-Output '== FAIL =='
if ($fails.Count -eq 0) { Write-Output '  none' } else { $fails | ForEach-Object { Write-Output "  - $_" } }
if ($notes.Count -gt 0) {
  Write-Output ''
  Write-Output '== NOTE =='
  $notes | ForEach-Object { Write-Output "  - $_" }
}
Write-Output ''
Write-Output ("checked: tables {0} | declared-count sections {1} | links {2} | updated-dates {3}" -f $tableChecked, $sectionChecked, $linkChecked, $dateChecked)
if ($fails.Count -eq 0) { Write-Output 'RESULT: PASS' } else { Write-Output ("RESULT: FAIL ({0})" -f $fails.Count) }

if ($Save) {
  $dir = Join-Path $Root '00 索引\体检'
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $out = Join-Path $dir ("收口-{0}.md" -f (Get-Date).ToString('yyyyMMdd-HHmm'))
  $sb = New-Object System.Text.StringBuilder
  $verdict = if ($fails.Count -eq 0) { 'PASS' } else { "FAIL ($($fails.Count))" }
  [void]$sb.AppendLine('# 收口验证')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine(("> {0:yyyy-MM-dd HH:mm}　文件 {1} 个　{2}" -f (Get-Date), $targets.Count, $verdict))
  [void]$sb.AppendLine('')
  if ($fails.Count -eq 0) { [void]$sb.AppendLine('无问题。') }
  else { foreach ($x in $fails) { [void]$sb.AppendLine("- $x") } }
  [System.IO.File]::WriteAllText($out, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
  Write-Output "saved: $out"
}

if ($fails.Count -gt 0) { exit 1 }
