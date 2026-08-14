# Combined statusline: caveman + ponytail + superpowers.
# Claude Code allows only one statusLine command, so this fans stdin out to each plugin's script.
$in = [Console]::In.ReadToEnd()
$cache = "$env:USERPROFILE\.claude\plugins\cache"
$esc = [char]27

function Badge($glob) {
    # ponytail: glob the version dir so plugin updates don't break the path.
    $s = Get-ChildItem $glob -ErrorAction SilentlyContinue | Select-Object -First 1
    # Plugin scripts use Write-Host, so capture the information stream (6) too.
    if ($s) { ($in | & $s.FullName 6>&1 | Out-String).Trim() }
}

$parts = @(
    Badge "$cache\caveman\caveman\*\src\hooks\caveman-statusline.ps1"
    Badge "$cache\ponytail\ponytail\*\hooks\ponytail-statusline.ps1"
    # superpowers ships no statusline script and has no mode state; static badge.
    "$esc[38;5;110m[SUPERPOWERS]$esc[0m"
)

($parts | Where-Object { $_ -and $_.ToString().Trim() }) -join ' '
