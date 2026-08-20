# Restores the Claude Code plugin setup on a fresh machine.
# Usage:  powershell -ExecutionPolicy Bypass -File install.ps1
$ErrorActionPreference = 'Stop'

$claudeDir = "$env:USERPROFILE\.claude"
$repoDir = $PSScriptRoot

if (-not (Test-Path $claudeDir)) {
    throw "$claudeDir not found. Install Claude Code first: https://claude.com/claude-code"
}

$marketplaces = @{
    'cco'      = 'egorfedorov/claude-context-optimizer'
    'ponytail' = 'DietrichGebert/ponytail'
    'caveman'  = 'JuliusBrussee/caveman'
}
$plugins = @(
    'claude-context-optimizer@cco'
    'ponytail@ponytail'
    'caveman@caveman'
    'superpowers@claude-plugins-official'
)

foreach ($name in $marketplaces.Keys) {
    Write-Host "marketplace: $name"
    claude plugin marketplace add $marketplaces[$name]
}
foreach ($p in $plugins) {
    Write-Host "plugin: $p"
    claude plugin install $p
}

Copy-Item "$repoDir\statusline.ps1" "$claudeDir\statusline.ps1" -Force

# Skills written here rather than pulled from a marketplace, so they are copied, not installed.
# A skill that already exists is left alone: worklog carries Notion ids filled in by hand, and
# overwriting would replace them with this repo's placeholders. Delete the folder to take a new copy.
$skillsSrc = "$repoDir\skills"
if (Test-Path $skillsSrc) {
    New-Item -ItemType Directory -Force "$claudeDir\skills" | Out-Null
    foreach ($s in Get-ChildItem $skillsSrc -Directory) {
        if (Test-Path "$claudeDir\skills\$($s.Name)") {
            Write-Host "skill: $($s.Name) — already present, left alone"
        } else {
            Write-Host "skill: $($s.Name)"
            Copy-Item $s.FullName "$claudeDir\skills\" -Recurse
        }
    }
}

# settings.json ships with a placeholder so the repo carries no absolute user path.
$settings = Get-Content "$repoDir\settings.json" -Raw
$settings = $settings -replace '__USERPROFILE__', ($env:USERPROFILE -replace '\\', '\\\\')

$target = "$claudeDir\settings.json"
if (Test-Path $target) {
    Copy-Item $target "$target.bak" -Force
    Write-Host "existing settings.json backed up to settings.json.bak"
}
Set-Content $target $settings -Encoding utf8

Write-Host ""
Write-Host "Done. Restart Claude Code to load the plugins and statusline."
