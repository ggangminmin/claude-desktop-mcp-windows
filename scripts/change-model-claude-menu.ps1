# change-model-claude-menu.ps1
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms

$claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
$hwnd = $claudeProcess.MainWindowHandle
$root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32Menu {
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@
[Win32Menu]::SetForegroundWindow($hwnd)
Start-Sleep -Seconds 1

# Try to find "메뉴 토글" button
$btn = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, "메뉴 토글"))) | Select-Object -First 1

if ($btn) {
    $btn.SetFocus()
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
    Start-Sleep -Seconds 1
    # Look for Opus in menu
    [System.Windows.Forms.SendKeys]::SendWait("Opus")
    Start-Sleep -Milliseconds 500
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
    Write-Output "SUCCESS"
} else {
    Write-Output "FAIL"
}
