# check-claude.ps1
# Checks if the Claude desktop app is installed and running on Windows.
# If not running, attempts to launch it.

$ErrorActionPreference = "Stop"

try {
    # Check if Claude process is running
    $process = Get-Process -Name "Claude" -ErrorAction SilentlyContinue

    if (-not $process) {
        # Also check for "claude" (lowercase)
        $process = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" } | Select-Object -First 1
    }

    if (-not $process) {
        # Try to find and launch Claude
        $possiblePaths = @(
            "$env:LOCALAPPDATA\Programs\claude-desktop\Claude.exe",
            "$env:LOCALAPPDATA\AnthropicClaude\Claude.exe",
            "$env:LOCALAPPDATA\Programs\Claude\Claude.exe",
            "$env:ProgramFiles\Claude\Claude.exe",
            "$env:ProgramFiles(x86)\Claude\Claude.exe"
        )

        # Also search the Start Menu shortcuts
        $startMenuPaths = @(
            "$env:APPDATA\Microsoft\Windows\Start Menu\Programs",
            "$env:ProgramData\Microsoft\Windows\Start Menu\Programs"
        )

        $claudePath = $null

        # Check known paths
        foreach ($p in $possiblePaths) {
            if (Test-Path $p) {
                $claudePath = $p
                break
            }
        }

        # If not found, search Start Menu for shortcut
        if (-not $claudePath) {
            foreach ($menuPath in $startMenuPaths) {
                $shortcut = Get-ChildItem -Path $menuPath -Recurse -Filter "Claude*.lnk" -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($shortcut) {
                    $shell = New-Object -ComObject WScript.Shell
                    $target = $shell.CreateShortcut($shortcut.FullName).TargetPath
                    if (Test-Path $target) {
                        $claudePath = $target
                        break
                    }
                }
            }
        }

        # Try Microsoft Store app launch as fallback
        if (-not $claudePath) {
            try {
                $appx = Get-AppxPackage | Where-Object { $_.Name -like '*Claude*' -or $_.Name -like '*Anthropic*' } | Select-Object -First 1
                if ($appx) {
                    Start-Process "shell:AppsFolder\$($appx.PackageFamilyName)!App" -ErrorAction Stop
                    Start-Sleep -Seconds 5
                    $process = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" } | Select-Object -First 1
                    if ($process) {
                        Write-Output "OK"
                        exit 0
                    }
                }
            }
            catch {
                # Ignore, will fall through to error
            }
        }

        if ($claudePath) {
            Start-Process $claudePath
            Start-Sleep -Seconds 5
            $process = Get-Process | Where-Object { $_.ProcessName -match "^[Cc]laude$" } | Select-Object -First 1
            if ($process) {
                Write-Output "OK"
                exit 0
            }
            else {
                Write-Output "ERROR: Claude was launched but process not detected."
                exit 1
            }
        }
        else {
            Write-Output "ERROR: Claude desktop app not found. Please install Claude from https://claude.ai/download"
            exit 1
        }
    }
    else {
        Write-Output "OK"
        exit 0
    }
}
catch {
    Write-Output "ERROR: $($_.Exception.Message)"
    exit 1
}
