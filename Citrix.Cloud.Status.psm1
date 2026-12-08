<#
    Copyright (c) 2024-2026 Oort Cloud Systems. See LICENSE in the repository root.
    Not affiliated with or endorsed by Cloud Software Group or Citrix.
    Module Name: Citrix.Cloud.Status
    Cross-platform (Windows PowerShell 5.1, and PowerShell 7 on Windows, macOS and Linux) module that reads the public Citrix Cloud service health dashboard at https://status.cloud.com. It returns the current status, the incident history and the scheduled maintenance calendar by reading the dashboard's public Atom feeds (/atom/incidents and /atom/maintenances). The dashboard is a StatusHub site and has no documented JSON API.

    SECURITY NOTE: No authentication and no secrets
    The status feeds are public, so this module does not sign in, does not need Citrix.Cloud.Authentication and does not store tokens or credentials. Requests are anonymous HTTPS GET requests to status.cloud.com (or the host you pass with -BaseUri). Feed text is returned as data and is never executed. Descriptions contain HTML, so do not render them in a web page without encoding them first. Use the DescriptionText property for plain text.
#>

# Windows PowerShell 5.1 does not negotiate TLS 1.2 by default on older .NET configurations
if ($PSVersionTable.PSVersion.Major -lt 6)
{
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
}

# Join-Path and $PSScriptRoot keep this working on Linux/macOS, where paths are case-sensitive and use '/'
$privateFiles = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'private') -Filter 'priv_*.ps1' -File -Recurse -ErrorAction SilentlyContinue)
$publicFiles  = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'public')  -Filter 'func_*.ps1' -File -Recurse -ErrorAction SilentlyContinue)

# Private helpers first, then public cmdlets
foreach ($file in ($privateFiles + $publicFiles))
{
    try
    {
        . $file.FullName
    }
    catch
    {
        throw "Failed to load '$($file.FullName)': $($_.Exception.Message)"
    }
}
if ($publicFiles.Count -gt 0)
{
    Export-ModuleMember -Function ($publicFiles.BaseName | ForEach-Object { ($_ -split '_', 2)[1] })
}
