# change-model-claude.ps1
param([string]$targetModel = "Opus")

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$claudeProcess = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1

if (-not $claudeProcess) {
    Write-Output "ERROR: Claude not found."
    exit 1
}

$hwnd = $claudeProcess.MainWindowHandle
$root = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)

# Find the model selector button (it likely says "Sonnet 4.7", "Sonnet 4.6", "Opus", etc.)
$allButtons = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))

$modelButton = $null
foreach ($btn in $allButtons) {
    if ($btn.Current.Name -match "Sonnet|Opus|Haiku") {
        $modelButton = $btn
        break
    }
}

if (-not $modelButton) {
    Write-Output "ERROR: Model selector button not found."
    exit 1
}

# Click the model button
$invokePattern = $modelButton.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
$invokePattern.Invoke()
Start-Sleep -Milliseconds 1000

# After clicking, look for the target model in the menu
# Menus often appear as separate child windows or elements in the root
$allElements = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)

$targetBtn = $null
foreach ($el in $allElements) {
    if ($el.Current.Name -match $targetModel) {
        $targetBtn = $el
        break
    }
}

if (-not $targetBtn) {
    # Sometimes the menu is a separate window
    $desktop = [System.Windows.Automation.AutomationElement]::RootElement
    $allElements = $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($el in $allElements) {
        if ($el.Current.Name -match "Claude") {
           $btns = $el.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))
           foreach ($b in $btns) {
               if ($b.Current.Name -match $targetModel) {
                   $targetBtn = $b
                   break
               }
           }
        }
    }
}

if ($targetBtn) {
    try {
        $invoke = $targetBtn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
        $invoke.Invoke()
        Write-Output "SUCCESS: Changed model to $targetModel"
    } catch {
        # Try selection pattern if invoke fails
        Write-Output "ERROR: Failed to click $targetModel button."
        exit 1
    }
} else {
    Write-Output "ERROR: Could not find model option for $targetModel."
    exit 1
}
