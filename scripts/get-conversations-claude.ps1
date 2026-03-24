# get-conversations-claude.ps1
# Retrieves the list of conversations from the Claude desktop app on Windows
# using UI Automation to read sidebar elements.

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

try {
    # Find the Claude process
    $claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1

    if (-not $claudeProcess) {
        $claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "[Cc]laude" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    }

    if (-not $claudeProcess) {
        Write-Output "ERROR: Claude is not running."
        exit 1
    }

    $hwnd = $claudeProcess.MainWindowHandle
    if ($hwnd -eq [IntPtr]::Zero) {
        Write-Output "ERROR: Cannot find Claude main window."
        exit 1
    }

    # Bring window to foreground
    Add-Type @"
    using System;
    using System.Runtime.InteropServices;
    public class Win32ClaudeConv {
        [DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")]
        public static extern bool IsIconic(IntPtr hWnd);
    }
"@

    if ([Win32ClaudeConv]::IsIconic($hwnd)) {
        [Win32ClaudeConv]::ShowWindow($hwnd, 9)
        Start-Sleep -Milliseconds 500
    }
    [Win32ClaudeConv]::SetForegroundWindow($hwnd)
    Start-Sleep -Seconds 1

    $root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

    if (-not $root) {
        Write-Output "ERROR: Cannot get UI Automation element for Claude window."
        exit 1
    }

    # Strategy 1: Look for ListItem elements (conversation entries in sidebar)
    $listItemCondition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::ListItem
    )

    $listItems = $root.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        $listItemCondition
    )

    $conversations = @()

    foreach ($item in $listItems) {
        try {
            $name = $item.Current.Name
            if ($name -and $name.Trim() -ne "" -and $name -ne "New chat" -and $name -ne "New Chat") {
                $conversations += $name.Trim()
            }
        }
        catch { }
    }

    # Strategy 2: Try Button elements
    if ($conversations.Count -eq 0) {
        $buttonCondition = New-Object System.Windows.Automation.PropertyCondition(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::Button
        )

        $buttons = $root.FindAll(
            [System.Windows.Automation.TreeScope]::Descendants,
            $buttonCondition
        )

        foreach ($btn in $buttons) {
            try {
                $name = $btn.Current.Name
                if ($name -and $name.Trim() -ne "" -and
                    $name -ne "New chat" -and $name -ne "New Chat" -and
                    $name -ne "Close" -and $name -ne "Minimize" -and
                    $name -ne "Maximize" -and $name -ne "Restore" -and
                    $name -ne "Settings" -and $name -ne "Search" -and
                    $name.Length -gt 3) {
                    $conversations += $name.Trim()
                }
            }
            catch { }
        }
    }

    # Strategy 3: Try TreeItem elements
    if ($conversations.Count -eq 0) {
        $treeItemCondition = New-Object System.Windows.Automation.PropertyCondition(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::TreeItem
        )

        $treeItems = $root.FindAll(
            [System.Windows.Automation.TreeScope]::Descendants,
            $treeItemCondition
        )

        foreach ($tItem in $treeItems) {
            try {
                $name = $tItem.Current.Name
                if ($name -and $name.Trim() -ne "" -and $name -ne "New chat" -and $name -ne "New Chat") {
                    $conversations += $name.Trim()
                }
            }
            catch { }
        }
    }

    # Strategy 4: Try Hyperlink elements (Claude uses links for conversations)
    if ($conversations.Count -eq 0) {
        $hyperlinkCondition = New-Object System.Windows.Automation.PropertyCondition(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::Hyperlink
        )

        $links = $root.FindAll(
            [System.Windows.Automation.TreeScope]::Descendants,
            $hyperlinkCondition
        )

        foreach ($link in $links) {
            try {
                $name = $link.Current.Name
                if ($name -and $name.Trim() -ne "" -and
                    $name -ne "New chat" -and $name -ne "New Chat" -and
                    $name -ne "claude.ai" -and
                    $name.Length -gt 3) {
                    $conversations += $name.Trim()
                }
            }
            catch { }
        }
    }

    if ($conversations.Count -eq 0) {
        Write-Output "No conversations found"
    }
    else {
        # Output one conversation per line
        foreach ($conv in $conversations) {
            Write-Output $conv
        }
    }

    exit 0
}
catch {
    Write-Output "ERROR: $($_.Exception.Message)"
    exit 1
}
