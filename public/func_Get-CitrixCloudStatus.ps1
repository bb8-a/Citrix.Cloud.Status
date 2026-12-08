function Get-CitrixCloudStatus
{
<#
    .SYNOPSIS
        Returns the current Citrix Cloud service health from the status page (status.cloud.com).

    .DESCRIPTION
        The Get-CitrixCloudStatus cmdlet summarises the current state of Citrix Cloud. It reads the public incident and maintenance feeds
        of status.cloud.com through Get-CitrixCloudStatusHistory and Get-CitrixCloudMaintenance and returns one summary object:

        Status                Operational when there are no open incidents, Incident when there are, or Maintenance when only maintenance is running.
        ActiveIncidents       Incidents that are not resolved.
        ActiveMaintenances    Maintenance windows running now.
        UpcomingMaintenances  Maintenance windows that start within -UpcomingDays.

        The status page publishes events, not a per-service up/down table, so a service that is not named in an open incident is treated as
        healthy. Use -Service or -Group to check one service or region.

        No authentication is needed, so you do not have to run Connect-CitrixCloud first.

        Compatible with Windows PowerShell 5.1 and PowerShell 7+ (Windows, macOS, Linux).

    .PARAMETER Service
        Limits the summary to this service name, exactly as it is named on the status page.

    .PARAMETER Group
        Limits the summary to this group name, exactly as it is named on the status page.

    .PARAMETER UpcomingDays
        How many days ahead to look for upcoming maintenance, from 0 to 90. The default is 7.

    .PARAMETER BaseUri
        The base URI of the status page. Defaults to https://status.cloud.com.

    .PARAMETER TimeoutSec
        The request timeout in seconds. The default is 30.

    .EXAMPLE
        PS C:\> Get-CitrixCloudStatus

        Returns the overall status with any open incidents and current or upcoming maintenance.

    .EXAMPLE
        PS C:\> (Get-CitrixCloudStatus).ActiveIncidents | Select-Object Start, Title, IncidentType

        Lists the open incidents.

    .INPUTS
        None

    .OUTPUTS
        System.Management.Automation.PSCustomObject (Citrix.Cloud.StatusSummary)

    .NOTES
        Copyright (c) 2024-2026 Oort Cloud Systems. All rights reserved.
        Licensed under the MIT License; see the LICENSE file in the repository root.
        Not affiliated with or endorsed by Cloud Software Group or Citrix.

    .LINK
        Get-CitrixCloudStatusHistory

    .LINK
        Get-CitrixCloudMaintenance

    .LINK
        https://docs.citrix.com/en-us/citrix-cloud/overview/service-health
#>
    [CmdletBinding(PositionalBinding = $false, HelpUri = 'https://docs.citrix.com/en-us/citrix-cloud/overview/service-health')]
    [OutputType([pscustomobject])]
    param
    (
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Service,
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Group,
        [Parameter()]
        [ValidateRange(0, 90)]
        [int]$UpcomingDays = 7,
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$BaseUri = 'https://status.cloud.com',
        [Parameter()]
        [ValidateRange(1, 300)]
        [int]$TimeoutSec = 30
    )
    begin
    {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $cmdName = $PSCmdlet.MyInvocation.MyCommand.Name
        $operationId = "CitrixCloudStatus_Summary"
        $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Information,Start $cmdName (ParameterSet: $($PSCmdlet.ParameterSetName)).")
        try
        {
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Success,Begin block completed in $($sw.ElapsedMilliseconds) ms.")
        }
        catch
        {
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Error,Begin block failed: $($_.Exception.Message)")
            $PSCmdlet.ThrowTerminatingError($_)
        }
        finally
        {
            $sw.Stop()
        }
    }
    process
    {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try
        {
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Information,Start process block.")
            $filter = @{ BaseUri = $BaseUri; TimeoutSec = $TimeoutSec }
            if ($PSBoundParameters.ContainsKey('Service'))
            {
                $filter['Service'] = $Service
            }
            if ($PSBoundParameters.ContainsKey('Group'))
            {
                $filter['Group'] = $Group
            }
            # Open incidents can be older than a week, so look back the full 180 days the feed allows
            $activeIncidents = @(Get-CitrixCloudStatusHistory -Days 180 -ActiveOnly @filter -errorAction Stop)
            $maintenance = @(Get-CitrixCloudMaintenance -DaysAhead $UpcomingDays -DaysBack 7 @filter -errorAction Stop)
            $activeMaintenances = @($maintenance | Where-Object { $_.State -eq 'Active' })
            $upcomingMaintenances = @($maintenance | Where-Object { $_.State -eq 'Upcoming' })
            if ($activeIncidents.Count -gt 0)
            {
                $overall = 'Incident'
            }
            elseif ($activeMaintenances.Count -gt 0)
            {
                $overall = 'Maintenance'
            }
            else
            {
                $overall = 'Operational'
            }
            $summary = [pscustomobject][ordered]@{
                Status = $overall
                ActiveIncidentCount = $activeIncidents.Count
                ActiveMaintenanceCount = $activeMaintenances.Count
                UpcomingMaintenanceCount = $upcomingMaintenances.Count
                ActiveIncidents = $activeIncidents
                ActiveMaintenances = $activeMaintenances
                UpcomingMaintenances = $upcomingMaintenances
                RetrievedUtc = [DateTime]::UtcNow
                Source = $BaseUri.TrimEnd('/')
            }
            $summary.PSObject.TypeNames.Insert(0, 'Citrix.Cloud.StatusSummary')
            $PSCmdlet.WriteObject($summary)
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Success,Process block completed in $($sw.ElapsedMilliseconds) ms (Status: $overall).")
        }
        catch
        {
            $err = $_
            $statusCode = $null
            $retryAfter = $null
            $resp = $err.Exception.Response
            if ($resp)
            {
                $statusCode = [int]$resp.StatusCode
                if ($statusCode -eq 429)
                {
                    if ($resp.Headers -is [System.Net.WebHeaderCollection])
                    {
                        $retryAfter = $resp.Headers['Retry-After']
                    }
                    elseif ($resp.Headers.RetryAfter -and $resp.Headers.RetryAfter.Delta)
                    {
                        $retryAfter = $resp.Headers.RetryAfter.Delta.TotalSeconds
                    }
                }
            }
            $detail = $err.Exception.Message
            if ($statusCode) { $detail = 'HTTP {0}: {1}' -f $statusCode, $detail }
            if ($retryAfter) { $detail = '{0} (rate limited, retry after {1} s)' -f $detail, $retryAfter }
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Error,Process block failed: $detail")
            $PSCmdlet.ThrowTerminatingError($err)
        }
        finally
        {
            $sw.Stop()
        }
    }
    end
    {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try
        {
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Information,Start end block.")
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Success,End block completed in $($sw.ElapsedMilliseconds) ms. Finished $cmdName.")
        }
        catch
        {
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Error,End block failed: $($_.Exception.Message)")
            $PSCmdlet.ThrowTerminatingError($_)
        }
        finally
        {
            $sw.Stop()
        }
    }
}
