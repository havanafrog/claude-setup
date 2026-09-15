# Combined statusline: context usage + caveman + ponytail + superpowers.
# Claude Code allows only one statusLine command, so this fans stdin out to each plugin's script.

# Both encodings must be set BEFORE the first Console.In/Out touch — .NET caches the reader/writer
# on first access, so setting these after ReadToEnd() below would be a no-op for this call.
# Without InputEncoding, PS 5.1 decodes the UTF-8 JSON Claude Code sends using the system ANSI
# codepage. On a non-English Windows install that mangles any non-ASCII byte in the payload — a
# Korean-named cwd is the common case here — and the mangled text sometimes contains a stray
# backslash that ConvertFrom-Json reads as an invalid escape sequence. That throws, the whole
# TokenBadge function returns $null under the catch below, and the entire usage row silently
# vanishes: not a formatting glitch, no context/rate-limit numbers for the whole session.
# OutputEncoding has the same fix for a different symptom — PS 5.1 emits the bar glyphs in the
# system ANSI codepage otherwise, which turns them into "?".
# Both fail harmlessly on hosts that do not expose a console.
try {
    [Console]::InputEncoding = [Text.Encoding]::UTF8
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
} catch { }

$in = [Console]::In.ReadToEnd()
$cache = "$env:USERPROFILE\.claude\plugins\cache"
$esc = [char]27

function Badge($glob) {
    # ponytail: glob the version dir so plugin updates don't break the path.
    $s = Get-ChildItem $glob -ErrorAction SilentlyContinue | Select-Object -First 1
    # Plugin scripts use Write-Host, so capture the information stream (6) too.
    if ($s) { ($in | & $s.FullName 6>&1 | Out-String).Trim() }
}

$BARW = 8     # every bar is this wide, so the badges keep a stable column

function Bar($frac, $cells = $BARW) {
    # Whole cells only. /usage draws an eighth-block for the remainder, but it paints the empty part
    # as a background colour, so the narrow glyph sits flush. Against a ░ track the same glyph reads
    # as a dropped, half-height character, so the bar is rounded to whole cells instead.
    # Glyphs come from code points because this file is BOM-less and literal ones would mojibake.
    if ($frac -lt 0) { $frac = 0 }
    if ($frac -gt 1) { $frac = 1 }
    $full = [int][math]::Round($frac * $cells)
    (([string][char]0x2588) * $full) + (([string][char]0x2591) * ($cells - $full))
}

function Row($label, $pct) {
    $hue = if ($pct -ge 80) { 203 } elseif ($pct -ge 50) { 179 } else { 78 }   # red / amber / green
    "$esc[38;5;${hue}m$label $(Bar ($pct / 100)) $("$pct%".PadLeft(4))$esc[0m"
}

function CachedLimits {
    # rate_limits only rides on stdin for Pro/Max, and only after the first API reply of the session.
    # ~/.claude.json holds the last fetch, which covers the gap.
    $out = @{}
    $f = Join-Path $env:USERPROFILE ".claude.json"
    if (-not (Test-Path $f)) { return $out }
    # Get-Content reads this in the ANSI codepage, which mangles the UTF-8 in it and breaks the parse.
    try { $lim = ([IO.File]::ReadAllText($f) | ConvertFrom-Json).cachedUsageUtilization.utilization.limits } catch { return $out }
    $map = @{ session = '5h'; weekly = 'wk' }
    foreach ($l in $lim) {
        $lab = $map["$($l.group)"]
        if (-not $lab -or $l.percent -eq $null) { continue }
        # Claude Code only refreshes this cache now and then, so a window can have reset since it was
        # written. Its percent belongs to the window that ended, not the one running now.
        if ([datetimeoffset]::Parse($l.resets_at) -le [datetimeoffset]::UtcNow) { continue }
        $out[$lab] = [int]$l.percent
    }
    $out
}

function TokenBadge {
    # Claude Code hands us context_window and rate_limits directly; no transcript parsing needed.
    try {
        $j = $in | ConvertFrom-Json
        $pct = @{}

        $cw = $j.context_window
        if ($cw -and ($null -ne $cw.used_percentage)) { $pct['ctx'] = [int]$cw.used_percentage }

        $names = @{ five_hour = '5h'; seven_day = 'wk' }
        if ($j.rate_limits) {
            foreach ($p in $j.rate_limits.PSObject.Properties) {
                $label = $names[$p.Name]
                if (-not $label -or $p.Value.used_percentage -eq $null) { continue }
                $pct[$label] = [int]$p.Value.used_percentage
            }
        }

        # Fill per window, not all-or-nothing: stdin can carry the weekly one and still be missing 5h.
        $cached = CachedLimits
        foreach ($k in $cached.Keys) { if (-not $pct.ContainsKey($k)) { $pct[$k] = $cached[$k] } }

        # Fixed order, and a window we have no number for keeps its slot so the columns never jump.
        # ctx used to be dropped silently instead of getting the same placeholder as 5h/wk, which
        # made the whole usage row vanish whenever context_window came back empty — worse than a
        # visible "--", since it looked like the statusline had stopped working at all.
        $seg = @()
        foreach ($k in 'ctx', '5h', 'wk') {
            if ($pct.ContainsKey($k)) { $seg += Row $k $pct[$k] }
            else { $seg += "$esc[38;5;245m$k $(([string][char]0x2591) * $BARW)    --$esc[0m" }
        }

        $seg -join "$esc[38;5;240m | $esc[0m"
    } catch {
        # Swallowing this used to leave zero evidence when the usage row silently stopped
        # rendering. Dump what Claude Code actually sent so the next occurrence is diagnosable
        # instead of another guess. Overwritten every call, so this never grows.
        try { "$(Get-Date -Format o) $($_.Exception.Message)`n$in" | Out-File -FilePath "$env:TEMP\claude-statusline-debug.log" -Encoding utf8 -Force } catch { }
        return $null
    }
}

# Two rows: usage on top, then the plugin badges with the live model beside them.
# caveman/ponytail print via Write-Host at call time, so the usage row must go out first.
$tb = TokenBadge
if ($tb) { Write-Host $tb }

$model = $null
try {
    $mj = $in | ConvertFrom-Json
    if ($mj.model.display_name) {
        $name = $mj.model.display_name.Split("(")[0].Trim()
        if ("$($mj.model.id)" -match "1m") { $name += " 1M" }
        $model = "$esc[38;5;180m[$name]$esc[0m"
    }
} catch { }

$parts = @(
    Badge "$cache\caveman\caveman\*\src\hooks\caveman-statusline.ps1"
    Badge "$cache\ponytail\ponytail\*\hooks\ponytail-statusline.ps1"
    # superpowers ships no statusline script and has no mode state; static badge.
    "$esc[38;5;110m[SUPERPOWERS]$esc[0m"
    $model
)

($parts | Where-Object { $_ -and $_.ToString().Trim() }) -join " "
