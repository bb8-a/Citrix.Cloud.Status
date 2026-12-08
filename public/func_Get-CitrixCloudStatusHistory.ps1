function Get-CitrixCloudStatusHistory
{
<#
    .SYNOPSIS
        Retrieves the incident history from the Citrix Cloud status page (status.cloud.com).

    .DESCRIPTION
        The Get-CitrixCloudStatusHistory cmdlet reads the public incidents Atom feed of the Citrix Cloud service health dashboard
        (https://status.cloud.com/atom/incidents) and returns one object per incident, newest first.

        The feed lists every status update as a separate entry, so the cmdlet groups the updates by incident and reports the latest one.
        Each result includes IncidentId, Title, Groups (regions or platform groups), Services (name and status), IncidentType (the latest
        update, for example investigating, monitoring or resolved), Active, Start, End (when it was resolved), LastUpdated, UpdateCount,
        Description (HTML), DescriptionText, Link and Updates (every update, oldest first). All times are UTC. Active is $true while the
        latest update is not resolved. Use -Updates to get the raw updates instead of the grouped incidents.

        No authentication is needed, so you do not have to run Connect-CitrixCloud first. The feed accepts these filters, which this
        cmdlet sends to the server: limit, days_before, service and group.

        Compatible with Windows PowerShell 5.1 and PowerShell 7+ (Windows, macOS, Linux).

    .PARAMETER Days
        How many days back to look, from 1 to 180. The default is 30.

    .PARAMETER Limit
        The maximum number of incidents to return, from 1 to 200. The default is 100.

    .PARAMETER Service
        Returns only incidents that affect this service name, exactly as it is named on the status page.

    .PARAMETER Group
        Returns only incidents for this group name, exactly as it is named on the status page.

    .PARAMETER ActiveOnly
        Returns only incidents that are not resolved. Ignored with -Updates.

    .PARAMETER Updates
        Returns each status update as its own object (Citrix.Cloud.StatusIncidentUpdate), newest first, instead of one object per incident.

    .PARAMETER BaseUri
        The base URI of the status page. Defaults to https://status.cloud.com.

    .PARAMETER TimeoutSec
        The request timeout in seconds. The default is 30.

    .EXAMPLE
        PS C:\> Get-CitrixCloudStatusHistory

        Returns the incidents of the last 30 days.

    .EXAMPLE
        PS C:\> Get-CitrixCloudStatusHistory -Days 90 | Select-Object Start, Title, IncidentType, Services

        Shows 90 days of incidents with their type and affected services.

    .EXAMPLE
        PS C:\> Get-CitrixCloudStatusHistory -ActiveOnly

        Returns incidents that are still open.

    .INPUTS
        None

    .OUTPUTS
        System.Management.Automation.PSCustomObject (Citrix.Cloud.StatusIncident)

    .NOTES
        Copyright (c) 2024-2026 Oort Cloud Systems. All rights reserved.
        Licensed under the MIT License; see the LICENSE file in the repository root.
        Not affiliated with or endorsed by Cloud Software Group or Citrix.

    .LINK
        Get-CitrixCloudStatus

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
        [ValidateRange(1, 180)]
        [int]$Days = 30,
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
        [switch]$ActiveOnly,
        [Parameter()]
        [switch]$Updates,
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
        $operationId = "CitrixCloudStatus_Incidents"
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
            $query.Add(('days_before={0}' -f $Days))
            if ($PSBoundParameters.ContainsKey('Service'))
            {
                $query.Add('service={0}' -f [System.Uri]::EscapeDataString($Service))
            }
            if ($PSBoundParameters.ContainsKey('Group'))
            {
                $query.Add('group={0}' -f [System.Uri]::EscapeDataString($Group))
            }
            $uri = '{0}/atom/incidents?{1}' -f $BaseUri.TrimEnd('/'), ($query -join '&')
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
            $updateList = @(ConvertFrom-CitrixStatusFeed -Feed $feed -Kind Incident)
            $count = 0
            if ($Updates)
            {
                foreach ($update in ($updateList | Sort-Object -Property Updated, UpdateSeq -Descending))
                {
                    $PSCmdlet.WriteObject($update)
                    $count++
                }
            }
            else
            {
                $incidents = @()
                foreach ($incidentGroup in ($updateList | Group-Object -Property IncidentId))
                {
                    $ordered = @($incidentGroup.Group | Sort-Object -Property Updated, UpdateSeq -Descending)
                    $latest = $ordered[0]
                    $first = $ordered[$ordered.Count - 1]
                    $started = $first.IncidentStarted
                    if ($null -eq $started)
                    {
                        $started = $first.Start
                    }
                    $ended = $null
                    if ($latest.Resolved)
                    {
                        $ended = $latest.Start
                    }
                    $incident = [pscustomobject][ordered]@{
                        IncidentId = $incidentGroup.Name
                        Title = $latest.Title
                        Groups = $latest.Groups
                        Services = $latest.Services
                        IncidentType = $latest.IncidentType
                        Active = (-not $latest.Resolved)
                        Start = $started
                        End = $ended
                        LastUpdated = $latest.Updated
                        UpdateCount = $ordered.Count
                        Description = $latest.Description
                        DescriptionText = $latest.DescriptionText
                        Link = $latest.Link
                        Updates = @($ordered | Sort-Object -Property Updated)
                    }
                    $incident.PSObject.TypeNames.Insert(0, 'Citrix.Cloud.StatusIncident')
                    $incidents += $incident
                }
                $selected = $incidents
                if ($ActiveOnly)
                {
                    $selected = @($selected | Where-Object { $_.Active })
                }
                foreach ($incident in ($selected | Sort-Object -Property Start -Descending))
                {
                    $PSCmdlet.WriteObject($incident)
                    $count++
                }
            }
            $PSCmdlet.WriteVerbose("$([DateTime]::Now.ToString('yyyy-MM-dd hh:mm:ss tt zzz')),$operationId,Success,Process block completed in $($sw.ElapsedMilliseconds) ms ($count result(s) returned from $($updateList.Count) feed entries).")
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
