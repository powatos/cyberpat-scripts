#Requires -Version 5.1
# #Requires -RunAsAdministrator

[CmdletBinding()]
param(

)

$ErrorActionPreference = 'Continue'

class InstalledApp {
    [int]$Index
    [string]$DisplayName
    [string]$DisplayVersion
    [string]$Publisher
    [string]$InstallLocation
    [string]$UninstallString
    [string]$QuietUninstallString
    [string[]]$UserSID

}

# Gets installed system apps
function Get-MachineApps {
    $Paths = @(
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )

    Get-ItemProperty $Paths -ErrorAction Continue |
        Where-Object { $_.DisplayName } |
            ForEach-Object {
                [InstalledApp]@{
                    DisplayName = $_.DisplayName
                    DisplayVersion = $_.DisplayVersion
                    Publisher            = $_.Publisher
                    InstallLocation      = $_.InstallLocation
                    UninstallString      = $_.UninstallString
                    QuietUninstallString = $_.QuietUninstallString
                }
            }

}

# Gets local installed apps
function Get-UserApps {
    $Profiles = Get-CimInstance Win32_UserProfile |
        Where-Object { -not $_.Special }

    foreach ($prof in $Profiles) {
        $SID = $prof.SID
        $MountName = $SID
        $Root = "Registry::HKEY_USERS\$MountName"
        $LoadedByScript = $false

        if (-not (Test-Path $Root)) {
            $Hive = Join-Path $prof.LocalPath 'NTUSER.DAT'

            if (-not (Test-Path $Hive)) {
                Write-Warning "Missing registry hive for $SID"
                continue
            }

            $MountName = "AppInventory_$([guid]::NewGuid().ToString('N'))"
            $Root = "Registry::HKEY_USERS\$MountName"

            reg.exe load "HKU\$MountName" "$Hive" | Out-Null

            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Could not load registry hive for $SID"
                continue
            }

            $LoadedByScript = $true
        }

        try {
            $Paths = @(
                "$Root\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
                "$Root\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
            )

            Get-ItemProperty -Path $Paths -ErrorAction Continue |
                Where-Object { $_.DisplayName } |
                ForEach-Object {
                    [InstalledApp] @{
                        DisplayName          = $_.DisplayName
                        DisplayVersion       = $_.DisplayVersion
                        Publisher            = $_.Publisher
                        InstallLocation      = $_.InstallLocation
                        UninstallString      = $_.UninstallString
                        QuietUninstallString = $_.QuietUninstallString
                        UserSID              = $SID
                    }
                }
        }
        finally {
            if ($LoadedByScript) {
                [GC]::Collect()
                [GC]::WaitForPendingFinalizers()

                reg.exe unload "HKU\$MountName" | Out-Null

                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "Could not unload hive for $SID"
                }
            }
        }
    }
}


# Idk apparently gets other apps
function Get-AppxApps {
    $Packages = Get-AppxPackage -AllUsers -PackageTypeFilter Main, Bundle |
        Where-Object {
            -not $_.IsFramework -and
            -not $_.IsResourcePackage -and
            -not $_.NonRemovable
        }

    $Bundles = @(
        $Packages | Where-Object { $_.IsBundle }
    )

    $SupportsAllUsers = (
        Get-Command Remove-AppxPackage
    ).Parameters.ContainsKey('AllUsers')

    foreach ($Package in $Packages) {

        if (-not $Package.IsBundle) {
            $MatchingBundle = $Bundles | Where-Object {
                $_.PackageFamilyName -eq $Package.PackageFamilyName -and
                $_.Version -eq $Package.Version
            }

            if ($MatchingBundle) {
                continue
            }
        }

        $Users = @(
            $Package.PackageUserInformation |
                Where-Object { $_.InstallState -eq 'Installed' } |
                ForEach-Object { $_.UserSecurityId.ToString() }
        )

        if ($Users.Count -eq 0) {
            continue
        }

        $UninstallString = $null

        if (-not $Package.NonRemovable -and $SupportsAllUsers) {
            $UninstallString = "Remove-AppxPackage -Package '$($Package.PackageFullName)' -AllUsers"
        }

        [InstalledApp] @{
            DisplayName          = $Package.Name
            DisplayVersion       = $Package.Version.ToString()
            Publisher            = $Package.Publisher
            InstallLocation      = $Package.InstallLocation
            UninstallString      = $UninstallString
            QuietUninstallString = $null
            UserSID              = $Users
        }
    }
}

$AllApps = @(
    Get-MachineApps
    Get-UserApps
    Get-AppxApps
)

for ($i = 0; $i -lt $AllApps.Count; $i++) {
    $AllApps[$i].Index = $i

    
}

[InstalledApp[]]$DeleteQueue = $AllApps | 
    Out-GridView -Title "Choose apps to delete" -OutputMode Multiple

if ($DeleteQueue.Count -eq 0) {
    exit 0
}

foreach ($App in $DeleteQueue) {
    Write-Output $app.DisplayName

    $uninstallPath = if ($app.QuietUninstallString) {$app.QuietUninstallString} else {$app.UninstallString}
    if ("" -eq $uninstallPath) {
        Write-Warning "Error while uninstalling: $($app.DisplayName) does not have a valid uninstall path!"
        Continue;
    }

    $prefix = $uninstallPath.substring(0, 3)

    if (($prefix -eq "C:\") -or ($prefix -eq "`"C:")) {

        if (-not $uninstallPath.StartsWith('"') -and $uninstallPath -match '^(?i)(.+?\.(exe|bat|cmd|com))\b\s*(.*)$') {
            $uninstallPath = "`"$($matches[1])`" $($matches[3])".Trim()
        }
        $sb = [scriptblock]::Create("& $uninstallPath")
        & $sb

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Uninstall failed for $app using $uninstallPath"
        }

    } elseif ($prefix -eq "Msi") {

        if (-not $uninstallPath.StartsWith('"')) {
            $uninstallPath = $uninstallPath -replace '^(?i)msiexec(\.exe)?\b', '"msiexec.exe"'
        }
        $sb = [scriptblock]::Create("& $uninstallPath")
        & $sb

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Uninstall failed for $app using $uninstallPath"
        }

    } elseif ($prefix -eq "Rem") {

        try {
            $sb = [scriptblock]::Create($uninstallPath)
            & $sb
        } catch {
            Write-Warning "Uninstall failed for $app using $uninstallPath"
        }

    } else {
        Write-Warning "Invalid uninstaller for $($AllApps[$i].DisplayName): $($uninstallPath)"
    }


} 