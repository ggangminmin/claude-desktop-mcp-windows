# change-model-claude-v3.ps1
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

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
public class Win32V3 {
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@
[Win32V3]::SetForegroundWindow($hwnd)
Start-Sleep -Seconds 1

# Try to find the button again
$allButtons = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))

$modelBtn = $null
foreach ($btn in $allButtons) {
    if ($btn.Current.Name -match "Sonnet|Opus|Haiku|Claude 3|모델") {
        Write-Output "Found button: $($btn.Current.Name)"
        $modelBtn = $btn
        break
    }
}

if ($modelBtn) {
    try {
        $modelBtn.SetFocus()
        Write-Output "Focused button."
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
        Write-Output "Sent Enter."
        Start-Sleep -Seconds 2
        
        # After clicking, let's try to type "Opus" or navigate
        [System.Windows.Forms.SendKeys]::SendWait("Opus")
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
        Write-Output "SUCCESS"
        exit 0
    } catch {
        Write-Output "ERROR: Failed during automation. $($_.Exception.Message)"
        exit 1
    }
} else {
    Write-Output "ERROR: Model button not found."
    exit 1
}
