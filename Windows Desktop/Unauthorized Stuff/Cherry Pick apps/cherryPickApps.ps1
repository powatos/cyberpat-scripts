#Requires -Version 5.1
# #Requires -RunAsAdministrator

[CmdletBinding()]
param(

)

$ErrorActionPreference = 'Stop'

$Win32Apps = Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*,
                              HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*,
                              HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* |
                              Where-Object { $_.DisplayName } |
                              Select-Object DisplayName, DisplayVersion, UninstallString, QuietUninstallString
$StoreApps = Get-AppxPackage |
             Select-Object @{N='Name';E={$_.Name}},
                           @{N='Version';E={$_.Version}},
                           @{N='Source';E={'Microsoft Store'}}

Write-Output $Win32Apps | Select-Object UninstallString, QuietUninstallString