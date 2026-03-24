# change-model-claude-final.ps1
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1

if (-not $claudeProcess) {
    Write-Output "Claude not found"
    exit 1
}

$hwnd = $claudeProcess.MainWindowHandle
$root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32Final {
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern void mouse_event(int dwFlags, int dx, int dy, int dwData, int dwExtraInfo);
    public const int MOUSEEVENTF_LEFTDOWN = 0x02;
    public const int MOUSEEVENTF_LEFTUP = 0x04;
}
"@

[Win32Final]::SetForegroundWindow($hwnd)
Start-Sleep -Seconds 1

# Search for the button: try literal names first
$allButtons = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))

$found = $false
foreach ($btn in $allButtons) {
    $name = $btn.Current.Name
    if ($name -match "Sonnet|Opus|Haiku|Claude 3|모델") {
        Write-Output "Clicking button: $name"
        $pt = $btn.GetClickablePoint()
        [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point($pt.X, $pt.Y)
        Start-Sleep -Milliseconds 200
        [Win32Final]::mouse_event([Win32Final]::MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)
        [Win32Final]::mouse_event([Win32Final]::MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)
        Start-Sleep -Seconds 1
        
        # Type "Opus" or navigate
        # Let's try multiple ways to select Opus
        [System.Windows.Forms.SendKeys]::SendWait("Opus")
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
        Start-Sleep -Seconds 1
        $found = $true
        break
    }
}

if ($found) {
    Write-Output "SUCCESS"
} else {
    # If not found, try to find the text element
    $allTexts = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text)))
    foreach ($text in $allTexts) {
        $name = $text.Current.Name
        if ($name -match "Sonnet|Opus|Haiku") {
           Write-Output "Clicking text parent: $name"
           # Try to find a clickable point on the text itself or its parent
           try {
               $pt = $text.GetClickablePoint()
               [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point($pt.X, $pt.Y)
               Start-Sleep -Milliseconds 200
               [Win32Final]::mouse_event([Win32Final]::MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)
               [Win32Final]::mouse_event([Win32Final]::MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)
               Start-Sleep -Seconds 1
               [System.Windows.Forms.SendKeys]::SendWait("Opus")
               Start-Sleep -Milliseconds 500
               [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
               $found = $true
               break
           } catch { }
        }
    }
}

if ($found) { Write-Output "DONE" } else { Write-Output "FAIL" }
