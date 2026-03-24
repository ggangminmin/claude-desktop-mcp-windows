# ask-claude.ps1
# Sends a prompt to the Claude desktop app on Windows using UI Automation.
# Accepts a Base64-encoded prompt to safely handle Unicode characters.

param(
    [Parameter(Mandatory = $true)]
    [string]$EncodedPrompt
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Decode the Base64 prompt
try {
    $promptBytes = [System.Convert]::FromBase64String($EncodedPrompt)
    $prompt = [System.Text.Encoding]::UTF8.GetString($promptBytes)
}
catch {
    Write-Output "ERROR: Failed to decode prompt: $($_.Exception.Message)"
    exit 1
}

# Load UI Automation assemblies
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms

try {
    # Find the Claude window
    $claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1

    if (-not $claudeProcess) {
        # Try broader search
        $claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "[Cc]laude" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    }

    if (-not $claudeProcess) {
        Write-Output "ERROR: Claude is not running or has no visible window."
        exit 1
    }

    # Bring Claude to foreground
    Add-Type @"
    using System;
    using System.Runtime.InteropServices;
    public class Win32Claude {
        [DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")]
        public static extern bool IsIconic(IntPtr hWnd);
    }
"@

    $hwnd = $claudeProcess.MainWindowHandle
    if ($hwnd -eq [IntPtr]::Zero) {
        Write-Output "ERROR: Cannot find Claude main window."
        exit 1
    }

    # Restore if minimized (SW_RESTORE = 9)
    if ([Win32Claude]::IsIconic($hwnd)) {
        [Win32Claude]::ShowWindow($hwnd, 9)
        Start-Sleep -Milliseconds 500
    }
    [Win32Claude]::SetForegroundWindow($hwnd)
    Start-Sleep -Seconds 1

    # Get the automation element for Claude window
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

    if (-not $root) {
        Write-Output "ERROR: Cannot get UI Automation element for Claude window."
        exit 1
    }

    # Save current clipboard
    $savedClipboard = $null
    try {
        $savedClipboard = [System.Windows.Forms.Clipboard]::GetText()
    }
    catch { }

    # Focus the input area
    $editCondition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::Edit
    )
    $docCondition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::Document
    )

    $inputElement = $null

    $edits = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $editCondition)
    if ($edits.Count -gt 0) {
        $inputElement = $edits[$edits.Count - 1]
    }

    if (-not $inputElement) {
        $docs = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $docCondition)
        if ($docs.Count -gt 0) {
            $inputElement = $docs[$docs.Count - 1]
        }
    }

    if ($inputElement) {
        try {
            $inputElement.SetFocus()
            Start-Sleep -Milliseconds 300
        }
        catch { }
    }

    # Clear existing text
    [System.Windows.Forms.SendKeys]::SendWait("^a")
    Start-Sleep -Milliseconds 100
    [System.Windows.Forms.SendKeys]::SendWait("{DELETE}")
    Start-Sleep -Milliseconds 200

    # Paste prompt
    [System.Windows.Forms.Clipboard]::SetText($prompt)
    Start-Sleep -Milliseconds 200
    [System.Windows.Forms.SendKeys]::SendWait("^v")
    Start-Sleep -Milliseconds 500
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")

    # Wait for response
    $maxWaitTime = 180
    $checkInterval = 2
    $totalWaitTime = 0
    $previousText = ""
    $stableCount = 0
    $requiredStableChecks = 3

    function Get-ClaudeText {
        param([System.Windows.Automation.AutomationElement]$rootEl)
        $textCondition = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text)
        $textElements = $rootEl.FindAll([System.Windows.Automation.TreeScope]::Descendants, $textCondition)
        $texts = @()
        foreach ($el in $textElements) {
            try {
                $name = $el.Current.Name
                if ($name -and $name.Trim() -ne "") { $texts += $name }
            }
            catch { }
        }
        return ($texts -join "`n")
    }

    Start-Sleep -Seconds 3

    while ($totalWaitTime -lt $maxWaitTime) {
        Start-Sleep -Seconds $checkInterval
        $totalWaitTime += $checkInterval
        $currentText = Get-ClaudeText -rootEl $root
        if ($currentText -eq $previousText -and $currentText.Length -gt 0) {
            $stableCount++
            if ($stableCount -ge $requiredStableChecks) { break }
        }
        else {
            $stableCount = 0
            $previousText = $currentText
        }
        if ($currentText -match [char]0x258D -or $currentText -match "Stop") { $stableCount = 0 }
    }

    $fullText = Get-ClaudeText -rootEl $root

    # Restore clipboard
    try {
        if ($savedClipboard) { [System.Windows.Forms.Clipboard]::SetText($savedClipboard) }
        else { [System.Windows.Forms.Clipboard]::Clear() }
    }
    catch { }

    if (-not $fullText -or $fullText.Trim() -eq "") {
        Write-Output "No response text found."
        exit 0
    }

    $responseText = $fullText
    $promptStart = $prompt.Substring(0, [Math]::Min(50, $prompt.Length))
    $promptEscaped = [regex]::Escape($promptStart)
    if ($fullText -match $promptEscaped) {
        $idx = $fullText.LastIndexOf($promptStart)
        if ($idx -ge 0) {
            $afterPrompt = $fullText.Substring($idx + $promptStart.Length)
            if ($afterPrompt.Trim().Length -gt 0) { $responseText = $afterPrompt.Trim() }
        }
    }

    $responseText = $responseText -replace "Copy$", "" -replace "Retry$", "" -replace "Claude can make mistakes.*$", ""
    Write-Output $responseText.Trim()
    exit 0
}
catch {
    Write-Output "ERROR: $($_.Exception.Message)"
    exit 1
}
