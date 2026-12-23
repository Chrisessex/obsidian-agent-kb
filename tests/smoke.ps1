<#
  smoke.ps1 — 验证模板与虚构演示库可运行、结构干净
  只在 tests/.tmp 下复制模板做写入测试前的隔离；不改模板，也不改演示库。
  用法：powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$tmpRoot = Join-Path $PSScriptRoot '.tmp'
$copy = Join-Path $tmpRoot 'smoke-vault'
$ps = (Get-Command powershell.exe -ErrorAction SilentlyContinue).Source
if (-not $ps) { $ps = (Get-Process -Id $PID).Path }
$fails = 0

function Run-VaultScript([string]$vault, [string]$name, [string[]]$extra = @()) {
  $scriptPath = Join-Path $vault "99 工具\$name"
  $out = & $ps -NoProfile -ExecutionPolicy Bypass -File $scriptPath @extra 2>&1 | Out-String
  return [pscustomobject]@{ Exit = $LASTEXITCODE; Text = $out }
}
function Assert-True([bool]$condition, [string]$message) {
  if ($condition) { Write-Output "  PASS  $message" }
  else { Write-Output "  FAIL  $message"; $script:fails++ }
}
function Check-Vault([string]$vault, [string]$label, [bool]$withProject) {
  Write-Output "== $label =="
  $brief = Run-VaultScript $vault 'brief.ps1'
  Assert-True ($brief.Exit -eq 0) 'brief.ps1 exit 0'
  Assert-True ($brief.Text -match '## 一、关于我（全文）') 'brief includes 关于我'
  Assert-True ($brief.Text -match '## 七、精简取数') 'brief includes compact metrics'
  if ($withProject) {
    Assert-True ($brief.Text -match '### 项目｜001 云杉社区花园') 'brief discovers project by folder name'
    Assert-True ($brief.Text -match '本周行动') 'brief includes project current section'
  } else {
    Assert-True ($brief.Text -match '尚未建立项目现场') 'empty template gently notes no project yet'
  }
  $facts = Run-VaultScript $vault 'facts.ps1'
  Assert-True ($facts.Exit -eq 0) 'facts.ps1 exit 0'
  Assert-True ($facts.Text -match '== 汇总 ==') 'facts includes summary'
  Assert-True ($facts.Text -notmatch '共 [1-9]\d* 页／[1-9]\d* 处') 'facts has no placeholder-marker noise'
  $verify = Run-VaultScript $vault 'verify.ps1'
  Assert-True ($verify.Exit -eq 0 -and $verify.Text -match 'RESULT: PASS') 'verify.ps1 PASS'
  $check = Run-VaultScript $vault 'check.ps1'
  Assert-True ($check.Exit -eq 0) 'check.ps1 exit 0'
  $tail = ($check.Text -split '== 汇总 ==')[-1]
  $issues = [regex]::Matches($tail,':\s*([1-9]\d*)\s*$','Multiline')
  Assert-True ($issues.Count -eq 0) 'check.ps1 summary has zero issues'
  if ($issues.Count -gt 0) { Write-Output ($tail.Trim()) }
}

Write-Output 'obsidian-agent-kb smoke tests'
if (Test-Path -LiteralPath $copy) { Remove-Item -LiteralPath $copy -Recurse -Force }
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $repo 'template-vault') -Destination $copy -Recurse -Force
Check-Vault $copy 'fresh template copy (isolated)' $false
Check-Vault (Join-Path $repo 'examples\demo-vault') 'fictional demo vault' $true
if (Test-Path -LiteralPath $copy) { Remove-Item -LiteralPath $copy -Recurse -Force }
if ($fails -gt 0) { Write-Output "RESULT: FAIL ($fails)"; exit 1 }
Write-Output 'RESULT: PASS'
