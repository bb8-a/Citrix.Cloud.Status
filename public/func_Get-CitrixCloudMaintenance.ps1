function Get-CitrixCloudMaintenance
{
<#
    .SYNOPSIS
        Retrieves the scheduled maintenance calendar from the Citrix Cloud status page (status.cloud.com).

    .DESCRIPTION
        The Get-CitrixCloudMaintenance cmdlet reads the public maintenances Atom feed of the Citrix Cloud service health dashboard
        (https://status.cloud.com/atom/maintenances) and returns one object per maintenance window, soonest first.

        Each result includes Id, Title, Groups, Services (name and status), Start, End, Created, Updated, Description, Link and State.
        All times are UTC. State is Upcoming, Active or Completed, calculated from Start and End and the current time.

        No authentication is needed, so you do not have to run Connect-CitrixCloud first. The feed accepts these filters, which this
        cmdlet sends to the server: limit, days_after, days_before, service and group.

        Compatible with Windows PowerShell 5.1 and PowerShell 7+ (Windows, macOS, Linux).

    .PARAMETER DaysAhead
        How many days into the future to look, from 0 to 90. The default is 30.

    .PARAMETER DaysBack
        How many days into the past to look, from 1 to 180. The default is 7, which also catches windows that started earlier and are
        still running.

    .PARAMETER Limit
        The maximum number of maintenance windows to return, from 1 to 200. The default is 100.

    .PARAMETER Service
        Returns only maintenance that affects this service name, exactly as it is named on the status page.

    .PARAMETER Group
        Returns only maintenance for this group name, exactly as it is named on the status page.

    .PARAMETER State
        Returns only windows in one of these states: Upcoming, Active or Completed.

    .PARAMETER BaseUri
        The base URI of the status page. Defaults to https://status.cloud.com.

    .PARAMETER TimeoutSec
        The request timeout in seconds. The default is 30.

    .EXAMPLE
        PS C:\> Get-CitrixCloudMaintenance

        Returns maintenance from the last 7 days to the next 30 days.

    .EXAMPLE
        PS C:\> Get-CitrixCloudMaintenance -State Upcoming -DaysAhead 90 | Format-Table Start, End, Title -AutoSize

        Shows the maintenance calendar for the next 90 days.

    .EXAMPLE
        PS C:\> Get-CitrixCloudMaintenance -State Active

        Shows maintenance that is running now.

    .INPUTS
        None

    .OUTPUTS
        System.Management.Automation.PSCustomObject (Citrix.Cloud.StatusMaintenance)

    .NOTES
        Copyright (c) 2024-2026 Oort Cloud Systems. All rights reserved.
        Licensed under the MIT License; see the LICENSE file in the repository root.
        Not affiliated with or endorsed by Cloud Software Group or Citrix.

    .LINK
        Get-CitrixCloudStatus

    .LINK
        Get-CitrixCloudStatusHistory

    .LINK
        https://docs.citrix.com/en-us/citrix-cloud/overview/service-health
#>
    [CmdletBinding(PositionalBinding = $false, HelpUri = 'https://docs.citrix.com/en-us/citrix-cloud/overview/service-health')]
    [OutputType([pscustomobject])]
    param
    (
        [Parameter()]
        [ValidateRange(0, 90)]
        [int]$DaysAhead = 30,
        [Parameter()]
        [ValidateRange(1, 180)]
        [int]$DaysBack = 7,
        [Parameter()]
        [ValidateRange(1, 200)]
        [int]$Limit = 100,
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Service,
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Group,
        [Parameter()]
        [ValidateSet('Upcoming', 'Active', 'Completed')]
        [string[]]$State,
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
        $operationId = "CitrixCloudStatus_Maintenances"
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
            $query = New-Object System.Collections.Generic.List[string]
            $query.Add(('limit={0}' -f $Limit))
            $query.Add(('days_after={0}' -f $DaysAhead))
            $query.Add(('days_before={0}' -f $DaysBack))
            if ($PSBoundParameters.ContainsKey('Service'))
            {
                $query.Add('service={0}' -f [System.Uri]::EscapeDataString($Service))
            }
            if ($PSBoundParameters.ContainsKey('Group'))
            {
                $query.Add('group={0}' -f [System.Uri]::EscapeDataString($Group))
            }
            $uri = '{0}/atom/maintenances?{1}' -f $BaseUri.TrimEnd('/'), ($query -join '&')
            $headers = @{ Accept = 'application/atom+xml, application/xml;q=0.9, */*;q=0.8' }
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Information,Request GET $uri.")
            # Invoke-RestMethod on PowerShell 7 returns only the <entry> items of an Atom feed, so read the raw XML instead
            $response = Invoke-WebRequest -Uri $uri -Method Get -Headers $headers -UseBasicParsing -TimeoutSec $TimeoutSec -errorAction Stop
            $content = $response.Content
            if ($content -is [byte[]])
            {
                $content = [System.Text.Encoding]::UTF8.GetString($content)
            }
            # Strip a byte order mark before casting to XML
            $feed = [xml](([string]$content).TrimStart([char]0xFEFF))
            $windows = @(ConvertFrom-CitrixStatusFeed -Feed $feed -Kind Maintenance)
            if ($PSBoundParameters.ContainsKey('State'))
            {
                $windows = @($windows | Where-Object { $_.State -in $State })
            }
            $count = 0
            foreach ($window in ($windows | Sort-Object -Property Start))
            {
                $PSCmdlet.WriteObject($window)
                $count++
            }
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Success,Process block completed in $($sw.ElapsedMilliseconds) ms ($count maintenance window(s) returned).")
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
