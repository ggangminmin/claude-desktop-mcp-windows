# change-model-claude-v2.ps1
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms

$claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1

if (-not $claudeProcess) {
    Write-Output "ERROR: Claude not found."
    exit 1
}

$hwnd = $claudeProcess.MainWindowHandle
$root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

# Bring to foreground
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32 {
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@
[Win32]::SetForegroundWindow($hwnd)
Start-Sleep -Seconds 1

# Find the current model button
$allButtons = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))

$modelBtn = $null
foreach ($btn in $allButtons) {
    if ($btn.Current.Name -match "Sonnet|Opus|Haiku|모델") {
        $modelBtn = $btn
        break
    }
}

if ($modelBtn) {
    # Click the button using SendKeys if Invoke is weird
    $pt = $modelBtn.GetClickablePoint()
    [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point($pt.X, $pt.Y)
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}") # Or mouse click if I had those tools
    # Let's try Move and Click if possible, but let's stick to Invoke first securely
    try {
        $inv = $modelBtn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
        $inv.Invoke()
    } catch {
       # Fallback: Just send Enter after focusing
       $modelBtn.SetFocus()
       [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
    }
    
    Start-Sleep -Seconds 2
    
    # Now send Down arrow keys to find Opus
    # Typically it's Sonnet -> Opus -> Haiku or similar.
    # Let's try to type "Opus" or just "O" and Enter
    [System.Windows.Forms.SendKeys]::SendWait("Opus")
    Start-Sleep -Milliseconds 500
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
    
    Write-Output "SUCCESS"
} else {
    Write-Output "ERROR: Model button not found"
}
