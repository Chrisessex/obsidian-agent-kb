<#
  提交 commit.ps1 —— 把库内文本改动提交到 Git
  用法：
    pwsh -File "99 工具/commit.ps1"
    pwsh -File "99 工具/commit.ps1" -Message "整理 12 月材料"
#>
[CmdletBinding()]
param(
  [string]$Root = '',
  [string]$Message
)
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$ErrorActionPreference = 'Stop'
$git = 'C:\Program Files\Git\cmd\git.exe'
if (-not (Test-Path $git)) { $git = 'git' }
if (-not $Message) { $Message = '更新 ' + (Get-Date -Format 'yyyy-MM-dd HH:mm') }

& $git -C $Root add -A
$changes = @(& $git -C $Root status --short)
if ($changes.Count -eq 0) { Write-Output '没有改动，跳过提交。'; return }
Write-Output "本次改动 $($changes.Count) 个文件："
$changes | Select-Object -First 30 | ForEach-Object { Write-Output "  $_" }
& $git -C $Root commit -m $Message | Out-Null
Write-Output ''
Write-Output '已提交。最近 3 次提交：'
& $git -C $Root log --oneline -3
