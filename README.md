# Citrix.Cloud.Status

A cross-platform PowerShell module that reads the public [Citrix Cloud service health dashboard](https://status.cloud.com) and returns the current status, the incident history and the scheduled maintenance calendar as PowerShell objects.

No sign-in is needed. The module reads the dashboard's public Atom feeds, so it needs no API key and no `Citrix.Cloud.Authentication` session.

> Not affiliated with or endorsed by Cloud Software Group or Citrix.

## Features

- One command for the overall state: `Operational`, `Incident` or `Maintenance`
- Incident history grouped by incident, with the full update timeline on each one
- Maintenance calendar with a calculated state (`Upcoming`, `Active` or `Completed`)
- Server-side filters for number of results, days back, days ahead, service and group
- Plain-text descriptions as well as the original HTML
- Anonymous and read-only: no credentials, no tokens, nothing stored
- Runs on Windows PowerShell 5.1 and on PowerShell 7 (Windows, macOS and Linux)

## Requirements

- Windows PowerShell 5.1, or PowerShell 7.0 or later
- Outbound HTTPS access to `status.cloud.com`

## Installation

Clone the repository and import the module:

```powershell
git clone https://github.com/bb8-a/Citrix.Cloud.Status.git
Import-Module .\Citrix.Cloud.Status\Citrix.Cloud.Status.psd1
```

To make it available in every session, copy the folder into one of the paths listed in `$env:PSModulePath`.

### Execution policy and downloaded files

If you downloaded the module as a zip file, Windows marks every file as coming from the internet. With the `RemoteSigned` or `AllSigned` execution policy, importing it then fails with `The file ... is not digitally signed`. Unblock the files first:

```powershell
Get-ChildItem .\Citrix.Cloud.Status -Recurse -File | Unblock-File
Import-Module .\Citrix.Cloud.Status\Citrix.Cloud.Status.psd1 -Force
```

If `Get-ExecutionPolicy -List` shows a `MachinePolicy` or `UserPolicy` value, Group Policy is enforcing it and `Set-ExecutionPolicy` cannot override it. Ask your administrators to allow the module path, or sign the module files. Cloning with `git clone` does not add the internet mark.

## Quick start

```powershell
Import-Module Citrix.Cloud.Status

# Overall state with any open incidents and current or upcoming maintenance
Get-CitrixCloudStatus

# Incidents of the last 90 days
Get-CitrixCloudStatusHistory -Days 90 |
    Format-Table IncidentId, Start, End, Active, UpdateCount, Title -AutoSize

# Maintenance for the next 30 days
Get-CitrixCloudMaintenance -State Upcoming |
    Format-Table Start, End, Title -AutoSize
```

## Cmdlets

| Cmdlet | Description |
| --- | --- |
| `Get-CitrixCloudStatus` | Returns one summary object: `Status`, counts, `ActiveIncidents`, `ActiveMaintenances` and `UpcomingMaintenances`. |
| `Get-CitrixCloudStatusHistory` | Returns incidents, newest first, grouped from the feed's status updates. Use `-Updates` for the raw updates instead. |
| `Get-CitrixCloudMaintenance` | Returns maintenance windows, soonest first, with a calculated `State`. |

Use `Get-Help Get-CitrixCloudStatusHistory -Full` for parameters and examples.

### Parameters

| Parameter | Cmdlets | Description |
| --- | --- | --- |
| `-Days` | History | How far back to look, 1 to 180. Default 30. |
| `-DaysBack`, `-DaysAhead` | Maintenance | Window around today, 1 to 180 back and 0 to 90 ahead. Defaults 7 and 30. |
| `-UpcomingDays` | Status | How far ahead to look for upcoming maintenance. Default 7. |
| `-Limit` | History, Maintenance | Maximum entries, 1 to 200. Default 100. |
| `-Service`, `-Group` | All | Filter by the exact service or group name shown on the dashboard. |
| `-ActiveOnly` | History | Only incidents that are not resolved. |
| `-Updates` | History | Return each status update as its own object. |
| `-State` | Maintenance | Filter by `Upcoming`, `Active` or `Completed`. |
| `-BaseUri`, `-TimeoutSec` | All | Override the host (default `https://status.cloud.com`) and the request timeout (default 30 seconds). |

### Incident properties

`IncidentId`, `Title`, `Groups`, `Services` (name and status), `IncidentType` (latest update, for example `investigating`, `monitoring` or `resolved`), `Active`, `Start`, `End`, `LastUpdated`, `UpdateCount`, `Description` (HTML), `DescriptionText`, `Link` and `Updates`.

### Maintenance properties

`Id`, `Title`, `Groups`, `Services`, `Start`, `End`, `State`, `Created`, `Updated`, `Description`, `DescriptionText` and `Link`.

All times are UTC.

## How it works

The dashboard at status.cloud.com is a StatusHub site that publishes two public Atom feeds, which Citrix documents for subscriptions:

- `https://status.cloud.com/atom/incidents`
- `https://status.cloud.com/atom/maintenances`

The cmdlets request those feeds with the filters the feed supports (`limit`, `days_before`, `days_after`, `service` and `group`) and convert the entries to objects.

Things to know:

- **Each feed entry is an update, not an incident.** The history cmdlet groups updates by incident and treats the latest update as the incident's state. An incident is `Active` until its latest update is `resolved`.
- **There is no per-service up/down table.** The feeds publish events only. A service that is not named in an open incident is treated as healthy.
- **`-Limit` counts feed entries (updates), not incidents.** On a busy period, lower `-Days` or raise `-Limit` if the history looks short.
- **The feed format is not an official API.** If Citrix changes the dashboard platform, the parser may need an update.

## Repository layout

```text
Citrix.Cloud.Status/
  Citrix.Cloud.Status.psd1
  Citrix.Cloud.Status.psm1
  LICENSE
  README.md
  public/
    func_Get-CitrixCloudMaintenance.ps1
    func_Get-CitrixCloudStatus.ps1
    func_Get-CitrixCloudStatusHistory.ps1
  private/
    priv_ConvertFrom-CitrixStatusFeed.ps1
```

Files in `public/` are exported. Files in `private/` are internal helpers. The module loads both folders on import and exports each `func_<Name>.ps1` as `<Name>`.

## Verbose logging

Every cmdlet writes timestamped messages to the verbose stream, keyed by an operation ID:

```text
2026-12-07 06:38:25 PM -05:00,CitrixCloudStatus_Incidents,Information,Start Get-CitrixCloudStatusHistory (ParameterSet: __AllParameterSets).
2026-12-07 06:38:25 PM -05:00,CitrixCloudStatus_Incidents,Success,Process block completed in 223 ms (2 result(s) returned from 7 feed entries).
```

Add `-Verbose` to see them. Levels are `Information`, `Success` and `Error`. On an HTTP error the message includes the status code, and the `Retry-After` value when the server rate limits the request.

## Security notes

- Requests are anonymous HTTPS GET requests. Nothing is stored and no credentials are used.
- Feed text is data. Descriptions contain HTML, so encode them before showing them in a web page, or use `DescriptionText`.
- Be considerate: do not poll more often than you need. Every cmdlet call makes a request, and `Get-CitrixCloudStatus` makes two.

## License

MIT. See [LICENSE](LICENSE).
