# change-model-claude-v4.ps1
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms

$claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
$hwnd = $claudeProcess.MainWindowHandle
$root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32V4 {
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@
[Win32V4]::SetForegroundWindow($hwnd)
Start-Sleep -Seconds 1

# Search all buttons and find one containing "메뉴" or "Sonnet"
$allButtons = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))

foreach ($btn in $allButtons) {
    if ($btn.Current.Name -match "메뉴|토글|Sonnet|Opus|Haiku") {
        Write-Output "Clicking: $($btn.Current.Name)"
        $btn.SetFocus()
        Start-Sleep -Milliseconds 200
        [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
        Start-Sleep -Seconds 1
        [System.Windows.Forms.SendKeys]::SendWait("Opus")
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
        # Check if changed (wait more)
        Start-Sleep -Seconds 1
        break
    }
}
Write-Output "FINISHED"
