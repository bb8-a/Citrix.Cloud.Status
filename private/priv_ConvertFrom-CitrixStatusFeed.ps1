function ConvertFrom-CitrixStatusFeed
{
<#
    .SYNOPSIS
        Converts a status.cloud.com (StatusHub) Atom feed into PowerShell objects.

    .DESCRIPTION
        Private helper used by Get-CitrixCloudStatus, Get-CitrixCloudStatusHistory and Get-CitrixCloudMaintenance. It reads every entry of
        the incidents or maintenances feed and returns one object per entry (for incidents, one status update). Elements are matched by local name, so the status: namespace
        prefix does not matter, and a missing element returns $null instead of failing (safe under Set-StrictMode).

    .PARAMETER Feed
        The Atom feed as an XML document.

    .PARAMETER Kind
        Incident or Maintenance. Selects the output type name and the Active/State calculation.

    .NOTES
        Copyright (c) 2024-2026 Oort Cloud Systems. All rights reserved.
        Licensed under the MIT License; see the LICENSE file in the repository root.
        Not affiliated with or endorsed by Cloud Software Group or Citrix.
#>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param
    (
        [Parameter(Mandatory)]
        [xml]$Feed,
        [Parameter(Mandatory)]
        [ValidateSet('Incident', 'Maintenance')]
        [string]$Kind
    )
    # Value of a child element or an attribute, matched by local name
    $getText = {
        param($Node, $Name)
        if ($null -eq $Node)
        {
            return $null
        }
        foreach ($child in $Node.ChildNodes)
        {
            if ($child.LocalName -eq $Name)
            {
                return $child.InnerText
            }
        }
        if ($null -ne $Node.Attributes)
        {
            foreach ($attr in $Node.Attributes)
            {
                if ($attr.LocalName -eq $Name)
                {
                    return $attr.Value
                }
            }
        }
        return $null
    }
    $getChildren = {
        param($Node, $Name)
        @($Node.ChildNodes | Where-Object { $_.LocalName -eq $Name })
    }
    # Parses a date string as UTC and returns a UTC [DateTime], or $null
    $toDate = {
        param($Text)
        if ([string]::IsNullOrWhiteSpace($Text))
        {
            return $null
        }
        $parsed = [DateTimeOffset]::MinValue
        if ([DateTimeOffset]::TryParse($Text.Trim(), [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeUniversal, [ref]$parsed))
        {
            return $parsed.UtcDateTime
        }
        return $null
    }
    $nowUtc = [DateTime]::UtcNow
    $root = $Feed.DocumentElement
    if ($null -eq $root)
    {
        return
    }
    foreach ($entry in (& $getChildren $root 'entry'))
    {
        $link = $null
        foreach ($l in (& $getChildren $entry 'link'))
        {
            if ($l.GetAttribute('href'))
            {
                $link = $l.GetAttribute('href')
                break
            }
        }
        $groups = @()
        foreach ($container in (& $getChildren $entry 'groups'))
        {
            foreach ($g in (& $getChildren $container 'group'))
            {
                $groupName = & $getText $g 'name'
                if (-not $groupName)
                {
                    $groupName = $g.InnerText
                }
                if ($groupName)
                {
                    $groups += $groupName.Trim()
                }
            }
        }
        $services = @()
        foreach ($container in (& $getChildren $entry 'services'))
        {
            foreach ($s in (& $getChildren $container 'service'))
            {
                $serviceName = & $getText $s 'name'
                if (-not $serviceName)
                {
                    $serviceName = $s.InnerText
                }
                $services += [pscustomobject]@{
                    Name   = $serviceName
                    Status = (& $getText $s 'status')
                }
            }
        }
        $start = & $toDate (& $getText $entry 'start-time')
        $end = & $toDate (& $getText $entry 'end-time')
        $entryId = & $getText $entry 'id'
        $statusId = $null
        foreach ($c in (& $getChildren $entry 'id'))
        {
            # The StatusHub id element has the status: prefix; the plain Atom id is a URL
            if ($c.Prefix -eq 'status')
            {
                $statusId = $c.InnerText
            }
        }
        $descriptionHtml = & $getText $entry 'content'
        $descriptionText = $null
        if ($descriptionHtml)
        {
            # The feed content is HTML; strip the tags, decode entities and collapse white space
            $descriptionText = [System.Net.WebUtility]::HtmlDecode([regex]::Replace($descriptionHtml, '<[^>]+>', ' '))
            $descriptionText = [regex]::Replace($descriptionText, '\s+', ' ').Trim()
        }
        $updateId = if ($statusId) { $statusId } else { $entryId }
        # Numeric copy of the update id, used to order updates that share a timestamp
        $updateSeq = [double]0
        if ($updateId -match '^\d+$')
        {
            $updateSeq = [double]$updateId
        }
        $props = [ordered]@{
            Id = $updateId
            UpdateSeq = $updateSeq
            Title = (& $getText $entry 'title')
            Groups = $groups
            Services = $services
            Start = $start
            End = $end
            Created = & $toDate (& $getText $entry 'created')
            Updated = & $toDate (& $getText $entry 'updated')
            Description = $descriptionHtml
            DescriptionText = $descriptionText
            Link = $link
        }
        if ($Kind -eq 'Incident')
        {
            $incidentType = & $getText $entry 'incident-type'
            $props['IncidentType'] = $incidentType
            $props['IncidentStarted'] = & $toDate (& $getText $entry 'incident-started')
            $props['Resolved'] = [bool]($incidentType -match '^(resolved|completed|closed)$')
            # All updates of one incident share the /incidents/<number> link; fall back to the update id
            $incidentId = $updateId
            if ($link -match '/incidents/(\d+)')
            {
                $incidentId = $Matches[1]
            }
            $props['IncidentId'] = $incidentId
            $typeName = 'Citrix.Cloud.StatusIncidentUpdate'
        }
        else
        {
            if ($null -ne $start -and $nowUtc -lt $start)
            {
                $state = 'Upcoming'
            }
            elseif ($null -ne $end -and $nowUtc -gt $end)
            {
                $state = 'Completed'
            }
            elseif ($null -ne $start)
            {
                $state = 'Active'
            }
            else
            {
                $state = $null
            }
            $props['State'] = $state
            $typeName = 'Citrix.Cloud.StatusMaintenance'
        }
        $obj = [pscustomobject]$props
        $obj.PSObject.TypeNames.Insert(0, $typeName)
        $obj
    }
}
