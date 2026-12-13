"""Windows Apple Music fallback. No focus changes or synthetic key presses."""

import os
import subprocess
from pathlib import Path

_SCRIPT = r"""
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
$condition = [System.Windows.Automation.PropertyCondition]::new(
    [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
    [System.Windows.Automation.ControlType]::Slider)
$candidates = @()
foreach ($app in (Get-Process -Name AppleMusic -ErrorAction SilentlyContinue)) {
    if ($app.MainWindowHandle -eq 0) { continue }
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle)
    $sliders = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $condition)
    Write-Output "Apple Music sliders=$($sliders.Count)"
    foreach ($slider in $sliders) {
        $range = $null
        if (!$slider.TryGetCurrentPattern([System.Windows.Automation.RangeValuePattern]::Pattern, [ref]$range)) { continue }
        $r = $range.Current
        $label = $slider.Current.AutomationId + ' ' + $slider.Current.Name
        $named = $label -match 'seek|scrub|progress|playback position|track position|elapsed|timeline'
        Write-Output "Slider max=$($r.Maximum) current=$($r.Value) playbackLabel=$named"
        if ($label -match 'volume|balance|equalizer' -or !$slider.Current.IsEnabled -or $r.IsReadOnly) { continue }
        if ($r.Minimum -ne 0 -or $r.Maximum -le 0 -or $duration -le 0) { continue }
        $scale = $r.Maximum / $duration
        $seconds = [Math]::Abs($r.Maximum - $duration) -le 1.5
        $millis = [Math]::Abs($r.Maximum / 1000 - $duration) -le 1.5
        if (!$named -and (!$seconds -and !$millis -or $r.Maximum -le 100)) { continue }
        if ([Math]::Abs($r.Value / $scale - $position) -gt 4) { continue }
        $candidates += $range
    }
}
if ($candidates.Count -ne 1) { Write-Output 'No unique playback slider'; exit 2 }
$control = $candidates[0]
$control.SetValue([double]($target / $duration * $control.Current.Maximum))
Write-Output 'Slider request sent'
"""


def seek(pos, duration, target):
    if not duration or not 0 <= target <= duration:
        return False
    shell = (
        Path(os.environ["SystemRoot"])
        / "System32/WindowsPowerShell/v1.0/powershell.exe"
    )
    params = f"$position={pos:.4f}; $duration={duration:.4f}; $target={target:.4f}\n"
    try:
        result = subprocess.run(
            [str(shell), "-NoProfile", "-NonInteractive", "-Command", params + _SCRIPT],
            capture_output=True,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            text=True,
            errors="replace",
            timeout=6,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        print("Apple Music slider error", type(exc).__name__, flush=True)
        return False
    print(result.stdout.strip(), flush=True)
    return result.returncode == 0 and "Slider request sent" in result.stdout
