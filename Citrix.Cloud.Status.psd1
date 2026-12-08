# SPDX-License-Identifier: MIT
# Copyright (c) 2024-2026 Oort Cloud Systems. See LICENSE in the repository root.
# Not affiliated with or endorsed by Cloud Software Group or Citrix.
@{
    # Script module file associated with this manifest
    RootModule = 'Citrix.Cloud.Status.psm1'

    # Version number of this module
    ModuleVersion = '1.0.0'

    # Supported PSEditions (Windows PowerShell 5.1 = Desktop, PowerShell 7 = Core)
    CompatiblePSEditions = @('Desktop', 'Core')

    # ID used to uniquely identify this module
    GUID = '30d7a08e-e444-4778-9ea1-4961ea265461'

    # Author of this module
    Author = 'Oort Cloud Systems'

    # Company or vendor of this module
    CompanyName = 'Oort Cloud Systems'

    # Copyright statement for this module
    Copyright = '(c) 2024-2026 Oort Cloud Systems. All rights reserved. Licensed under the MIT License.'

    # Description of the functionality provided by this module
    Description = 'Reads the public Citrix Cloud service health dashboard (status.cloud.com): current status, incident history and the scheduled maintenance calendar. No authentication is required. Not affiliated with or endorsed by Cloud Software Group or Citrix.'

    # Minimum version of the PowerShell engine required by this module
    PowerShellVersion = '5.1'

    # Functions to export from this module. Keep this list in step with the files in the public folder.
    FunctionsToExport = @(
        'Get-CitrixCloudMaintenance'
        'Get-CitrixCloudStatus'
        'Get-CitrixCloudStatusHistory'
    )

    # Cmdlets, variables and aliases are not exported. Use explicit empty arrays rather than wildcards.
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()

    # Private data to pass to the module specified in RootModule
    PrivateData = @{
        PSData = @{
            # Tags applied to this module. These help with module discovery in online galleries.
            Tags = @('Citrix', 'CitrixCloud', 'Status', 'ServiceHealth', 'Incidents', 'Maintenance', 'Atom', 'Windows', 'Linux', 'macOS', 'PSEdition_Desktop', 'PSEdition_Core')

            # A URL to the license for this module
            LicenseUri = 'https://github.com/bb8-a/Citrix.Cloud.Status/blob/main/LICENSE'

            # A URL to the main website for this project
            ProjectUri = 'https://github.com/bb8-a/Citrix.Cloud.Status'

            # Release notes for this module
            ReleaseNotes = 'Initial release. Get-CitrixCloudStatus, Get-CitrixCloudStatusHistory and Get-CitrixCloudMaintenance, built on the public status.cloud.com Atom feeds.'
        }
    }

    # HelpInfo URI of this module
    # HelpInfoURI = ''
}
