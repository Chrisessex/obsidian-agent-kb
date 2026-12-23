<#
  补元数据 meta.ps1 —— 给 Wiki / 项目 / 04 / 05 页面补 frontmatter
  字段：更新日期 / 页面类型 / 生命周期
  幂等：已有非空字段不覆盖；只补缺失或空值。
  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/meta.ps1" -DryRun
    powershell -NoProfile -ExecutionPolicy Bypass -File "99 工具/meta.ps1"
#>
[CmdletBinding()]
param(
  [string]$Root = '',
  [switch]$DryRun
)
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$ErrorActionPreference = 'Stop'

function Get-Rel([System.IO.FileInfo]$f) { return $f.FullName.Substring($Root.Length + 1) }

function Get-Type([string]$rel) {
  if ($rel -like '02 Wiki\主题\*') { return '主题' }
  if ($rel -like '02 Wiki\人物组织\*') { return '人物组织' }
  if ($rel -like '02 Wiki\判断候选\*') { return '判断候选' }
  if ($rel -like '02 Wiki\项目背景\*') { return '项目背景' }
  if ($rel -eq '02 Wiki\资料索引.md') { return '索引' }
  if ($rel -like '03 Projects 我的项目\_模板*') { return '模板' }
  if ($rel -like '03 Projects 我的项目\*项目现场.md') { return '项目' }
  if ($rel -eq '03 Projects 我的项目\项目地图.md') { return '项目' }
  if ($rel -like '04 Outputs 输出成果\*') { return '输出' }
  if ($rel -like '05 Archives 历史输出归档\*') { return '说明' }
  return '说明'
}

function Get-Status([string]$rel, [string]$text) {
  if ($rel -like '05 Archives 历史输出归档\*') {
    if ($rel -like '05 Archives 历史输出归档\_说明.md') { return '在用' }
    return '归档'
  }
  if ($rel -like '04 Outputs 输出成果\*') {
    if ($text -match '前稿|待会签') { return '草稿' }
    return '在用'
  }
  return '在用'
}

function Get-Updated([string]$text, [System.IO.FileInfo]$f) {
  if ($text -match '最近更新[：:]\s*(\d{4}-\d{2}-\d{2})') { return $Matches[1] }
  if ($f.BaseName -match '^(\d{4}-\d{2}-\d{2})') { return $Matches[1] }
  return $f.LastWriteTime.ToString('yyyy-MM-dd')
}

$targets = @()
foreach ($d in @('02 Wiki', '03 Projects 我的项目', '04 Outputs 输出成果', '05 Archives 历史输出归档')) {
  $p = Join-Path $Root $d
  if (Test-Path $p) { $targets += Get-ChildItem -LiteralPath $p -Recurse -File -Filter *.md }
}

$changed = @()
foreach ($f in $targets) {
  $rel = Get-Rel $f
  $text = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8
  $lines = @(Get-Content -LiteralPath $f.FullName -Encoding UTF8)
  $type = Get-Type $rel
  $status = Get-Status $rel $text
  $hasFm = ($lines.Count -gt 0 -and $lines[0] -eq '---')
  if ($hasFm) {
    $end = 1
    while ($end -lt $lines.Count -and $lines[$end] -ne '---') { $end++ }
    # 兼容旧英文键，顺手改名
    $fm = @($lines[1..($end - 1)])
    $fm = @($fm | ForEach-Object {
        $_ -replace '^updated:', '更新日期:' -replace '^type:', '页面类型:' -replace '^status:', '生命周期:'
      })
    $fm = @($fm | Where-Object { $_ -notmatch '^(更新日期|页面类型|生命周期):\s*$' })
    $fmText = $fm -join "`n"
    $add = @()
    if ($fmText -notmatch '(?m)^更新日期:\s*\S') { $add += ("更新日期: " + (Get-Updated $text $f)) }
    if ($fmText -notmatch '(?m)^页面类型:\s*\S') { $add += ("页面类型: $type") }
    if ($fmText -notmatch '(?m)^生命周期:\s*\S') { $add += ("生命周期: $status") }
    if ($add.Count -eq 0 -and ($fm -join "`n") -eq (($lines[1..($end - 1)]) -join "`n")) { continue }
    $newLines = @('---') + $fm + $add + @('---') + @($lines[($end + 1)..($lines.Count - 1)])
  }
  else {
    $newLines = @('---', ("更新日期: " + (Get-Updated $text $f)), ("页面类型: $type"), ("生命周期: $status"), '---', '') + $lines
  }
  $changed += $rel
  if (-not $DryRun) {
    $out = ($newLines -join "`n")
    [System.IO.File]::WriteAllText($f.FullName, $out, (New-Object System.Text.UTF8Encoding($false)))
  }
}
Write-Output ("{0} 个文件{1}：" -f $changed.Count, $(if ($DryRun) { '将补元数据' } else { '已补元数据' }))
$changed | ForEach-Object { Write-Output "  $_" }
