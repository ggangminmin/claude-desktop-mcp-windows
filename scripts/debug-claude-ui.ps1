# debug-claude-ui.ps1
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1

if (-not $claudeProcess) {
    Write-Output "Claude not found."
    exit 1
}

$hwnd = $claudeProcess.MainWindowHandle
$root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

function List-Elements {
    param($element, $depth = 0)
    $indent = "  " * $depth
    try {
        $name = $element.Current.Name
        $type = $element.Current.ControlType.ProgrammaticName
        Write-Output "$indent[$type] : $name"
    } catch { }

    $children = $element.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($child in $children) {
        List-Elements $child ($depth + 1)
    }
}

List-Elements $root
