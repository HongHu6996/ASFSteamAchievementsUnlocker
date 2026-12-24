#Requires -Version 5
# ASF Steam Achievements + Play Manager
# GitHub: https://github.com/HongHu6996/ASFSteamAchievementsUnlocker
# Save as UTF-8 (Notepad++ -> Encoding -> UTF-8)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

try {
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
} catch {}

$DefaultSettings = @{
    ASFBaseUrl               = 'http://localhost:1242/Api'
    IpcPassword              = ''
    MinDelaySeconds          = 3.5
    MaxDelaySeconds          = 5.5
    AfterPlayDelaySeconds    = 10
    MaxConcurrentPlay        = 6
    LibraryFarmBatchSize     = 5
    LibraryFarmChunkPause    = 15
    DefaultPlaySeconds       = 8
    MinSafePlaySeconds       = 5
    AutoResumeBot            = $true
    OfflineWaitSeconds       = 60
    FailuresBeforeServerSide = 3
    SteamApiDelaySeconds     = 2.2
    MarketDelaySeconds       = 10
    CacheFreshHoursComplete  = 168
    CacheFreshHoursIncomplete = 48
    ScanCacheSaveEvery       = 40
    AsfCommandDelayMs        = 400
    ConfigFile               = 'asf_manager_config.json'
    CacheFile                = 'achievement_cache.json'
    BlacklistFile            = 'blacklist.txt'
    ServerSideFile           = 'server_side.txt'
    LogFile                  = 'unlock_log.csv'
    FailCountFile            = 'fail_counts.json'
    InventorySnapshotDir     = 'inventory_snapshots'
    HtmlReportFile           = 'asf_manager_stats.html'
    StatsHttpPort            = 6996
    StatsHttpEnabled         = $false
    StatusFile               = 'asf_manager_status.json'
    RemoteCmdDir             = 'remote_cmds'
}



$scriptDir  = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$ConfigPath = Join-Path $scriptDir $DefaultSettings.ConfigFile

$script:Settings         = $null
# ArrayList never auto-unwraps a single element (unlike @() / object[])
$script:Bots             = New-Object System.Collections.ArrayList
$script:ActiveBotIndex   = -1   # index of the bot currently selected for all tasks
$script:Paused           = $false
$script:StopRequested    = $false
$script:CurrentlyPlaying = @()
$script:ResumePlayCommand = $null   # appid list string for resume after pause
$script:ResumePlayBots    = $null   # bots that should resume playing
$script:SessionSuccess   = 0
$script:SessionFailed    = 0
$script:SessionUnlocks   = 0
$script:OperationMode    = ''       # unlock | farm_chunk | farm_single | scan
$script:ActivityState    = 'Idle'
$script:ActivityDetail   = ''
$script:ActivityUpdated  = $null
$script:WentBack         = $false
$script:FarmPlaySeconds  = 0
$script:FarmChunkSize    = 1
$script:FarmChunkPause   = 0
$script:FarmEndTime      = $null
$script:PauseStarted     = $null
$script:TotalTargets     = 0
$script:CurrentIndex     = 0
$script:ProcessStartTime = $null
$script:PausedTime       = [TimeSpan]::Zero
$script:WorkSeconds      = 0.0
$script:ProcessedCount   = 0
$script:TotalEstimateSeconds = 0   # whole-operation ETA baseline (farm modes)
$script:LastEtaShown         = $null
$script:LastHtmlRefresh       = $null
$script:RemoteMenuChoice      = $null
$script:RemoteMenuArgs        = $null
$script:RemoteFarmSeconds     = $null
$script:RemoteAutoConfirm     = $false
$script:RemoteSkipPause       = $false
$script:Cache            = @{ version = 13; games = @{} }
$script:FailCounts       = @{}
$script:LastSteamCall    = [DateTime]::MinValue
$script:CsvWriter        = $null

$CurrencyNames = [ordered]@{
    '1'  = 'USD (United States Dollar)'
    '2'  = 'GBP (British Pound)'
    '3'  = 'EUR (Euro)'
    '4'  = 'CHF (Swiss Franc)'
    '5'  = 'RUB (Russian Ruble)'
    '6'  = 'PLN (Polish Zloty)'
    '7'  = 'BRL (Brazilian Real)'
    '8'  = 'JPY (Japanese Yen)'
    '9'  = 'NOK (Norwegian Krone)'
    '10' = 'IDR (Indonesian Rupiah)'
    '11' = 'MYR (Malaysian Ringgit)'
    '12' = 'PHP (Philippine Peso)'
    '13' = 'SGD (Singapore Dollar)'
    '14' = 'THB (Thai Baht)'
    '15' = 'VND (Vietnamese Dong)'
    '16' = 'KRW (South Korean Won)'
    '17' = 'TRY (Turkish Lira)'
    '18' = 'UAH (Ukrainian Hryvnia)'
    '19' = 'MXN (Mexican Peso)'
    '20' = 'CAD (Canadian Dollar)'
    '21' = 'AUD (Australian Dollar)'
    '22' = 'NZD (New Zealand Dollar)'
    '23' = 'CNY (Chinese Yuan)'
    '24' = 'INR (Indian Rupee)'
    '25' = 'CLP (Chilean Peso)'
    '26' = 'PEN (Peruvian Sol)'
    '27' = 'COP (Colombian Peso)'
    '28' = 'ZAR (South African Rand)'
    '29' = 'HKD (Hong Kong Dollar)'
    '30' = 'TWD (Taiwan Dollar)'
    '31' = 'SAR (Saudi Riyal)'
    '32' = 'AED (UAE Dirham)'
    '34' = 'ARS (Argentine Peso)'
    '35' = 'ILS (Israeli Shekel)'
    '37' = 'KZT (Kazakhstani Tenge)'
    '38' = 'KWD (Kuwaiti Dinar)'
    '39' = 'QAR (Qatari Riyal)'
    '40' = 'CRC (Costa Rican Colon)'
    '41' = 'UYU (Uruguayan Peso)'
    '42' = 'RMB (Chinese Yuan - alternative)'
}

$MinListingPrice = @{
    '1'  = 0.03; '2'  = 0.03; '3'  = 0.03; '4'  = 0.05; '5'  = 2.00
    '6'  = 0.12; '7'  = 0.15; '8'  = 5.00; '9'  = 0.30; '10' = 500
    '11' = 0.15; '12' = 2.00; '13' = 0.05; '14' = 1.00; '15' = 1000
    '16' = 30;   '17' = 1.00; '18' = 3.00; '19' = 0.60; '20' = 0.05
    '21' = 0.05; '22' = 0.05; '23' = 0.30; '24' = 3.00; '25' = 30
    '26' = 0.15; '27' = 150;  '28' = 0.60; '29' = 0.30; '30' = 3.00
    '31' = 0.15; '32' = 0.15; '34' = 30;   '35' = 0.15; '37' = 15
    '38' = 0.03; '39' = 0.15; '40' = 20;   '41' = 3.00; '42' = 0.30
}

function Write-Status([string]$Msg, [string]$Color = 'Gray') {
    Write-Host $Msg -ForegroundColor $Color
}

function Get-Path([string]$name) {
    return (Join-Path $scriptDir $script:Settings.$name)
}

function New-BotObject([string]$Name, [string]$SteamId64, [string]$ApiKey) {
    # PSCustomObject is safe; hashtables are NOT (they get enumerated by @() / foreach)
    return [pscustomobject]@{
        Name      = $Name
        SteamId64 = $SteamId64
        ApiKey    = $ApiKey
    }
}

function Ensure-BotStorage {
    if ($null -eq $script:Bots -or $script:Bots -isnot [System.Collections.ArrayList]) {
        $script:Bots = New-Object System.Collections.ArrayList
    }
}

function Get-BotCount {
    Ensure-BotStorage
    return [int]$script:Bots.Count
}

function Get-BotNames {
    Ensure-BotStorage
    $names = @()
    for ($i = 0; $i -lt $script:Bots.Count; $i++) {
        $n = [string]$script:Bots[$i].Name
        if (-not [string]::IsNullOrWhiteSpace($n)) { $names += $n }
    }
    return $names
}

function Ensure-ActiveBotIndex {
    Ensure-BotStorage
    $count = [int]$script:Bots.Count
    if ($count -eq 0) {
        $script:ActiveBotIndex = -1
        return
    }
    if ($script:ActiveBotIndex -lt 0 -or $script:ActiveBotIndex -ge $count) {
        $script:ActiveBotIndex = 0
    }
}

function Get-ActiveBot {
    Ensure-ActiveBotIndex
    if ($script:ActiveBotIndex -lt 0 -or $script:ActiveBotIndex -ge (Get-BotCount)) {
        return $null
    }
    return $script:Bots[$script:ActiveBotIndex]
}

function Get-ActiveBotName {
    $b = Get-ActiveBot
    if ($null -eq $b) { return '(none)' }
    return [string]$b.Name
}

function Set-ActiveBotByIndex([int]$index) {
    Ensure-BotStorage
    if ($index -lt 0 -or $index -ge $script:Bots.Count) { return $false }
    $script:ActiveBotIndex = $index
    return $true
}

function Switch-ActiveBotInteractive {
    Ensure-BotStorage
    $count = Get-BotCount
    if ($count -eq 0) {
        Write-Status 'No bots configured.' 'Red'
        return
    }
    Write-Status ''
    Write-Status '=== Switch active bot ===' 'Cyan'
    Write-Status ('Current: {0}' -f (Get-ActiveBotName)) 'DarkGray'
    for ($i = 0; $i -lt $count; $i++) {
        $mark = if ($i -eq $script:ActiveBotIndex) { ' <== active' } else { '' }
        $b = $script:Bots[$i]
        Write-Status ('  {0}. {1}  ({2}){3}' -f ($i + 1), [string]$b.Name, [string]$b.SteamId64, $mark)
    }
    Write-Status '  B. Back'
    $c = (Read-Host 'Select bot number').Trim()
    if (Test-IsBack $c) { $script:WentBack = $true; return }
    if ([string]::IsNullOrWhiteSpace($c)) { return }
    if ($c -notmatch '^\d+$') {
        Write-Status 'Invalid number.' 'Red'
        return
    }
    $idx = [int]$c - 1
    if (Set-ActiveBotByIndex $idx) {
        Save-Config
        Write-Status ('Active bot is now: {0}' -f (Get-ActiveBotName)) 'Green'
    } else {
        Write-Status 'Invalid bot number.' 'Red'
    }
}

function Load-Config {
    Ensure-BotStorage
    $script:Bots.Clear()
    if (Test-Path -Path $ConfigPath) {
        try {
            $cfg = Get-Content -Path $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $script:Settings = @{}
            foreach ($k in $DefaultSettings.Keys) {
                if ($cfg.PSObject.Properties.Name -contains $k) {
                    $script:Settings[$k] = $cfg.$k
                } else {
                    $script:Settings[$k] = $DefaultSettings[$k]
                }
            }
            if ($null -ne $cfg.Bots) {
                # Handle both single object and array from JSON
                $items = @()
                if ($cfg.Bots -is [System.Array]) {
                    $items = $cfg.Bots
                } else {
                    $items = @($cfg.Bots)
                }
                foreach ($b in $items) {
                    if ($null -eq $b) { continue }
                    $name = ''
                    $sid  = ''
                    $key  = ''
                    try { $name = [string]$b.Name } catch { continue }
                    try { $sid  = [string]$b.SteamId64 } catch {}
                    try { $key  = [string]$b.ApiKey } catch {}
                    if ([string]::IsNullOrWhiteSpace($name)) { continue }
                    [void]$script:Bots.Add((New-BotObject -Name $name -SteamId64 $sid -ApiKey $key))
                }
            }
            # Restore active bot by name
            $script:ActiveBotIndex = 0
            if ($cfg.ActiveBotName -and $script:Bots.Count -gt 0) {
                $wanted = [string]$cfg.ActiveBotName
                for ($i = 0; $i -lt $script:Bots.Count; $i++) {
                    if ([string]$script:Bots[$i].Name -eq $wanted) {
                        $script:ActiveBotIndex = $i
                        break
                    }
                }
            }
            Ensure-ActiveBotIndex
            # Auto-migrate old long pauses so user does not edit JSON by hand
            $cfgDirty = $false
            try {
                $cp = [int]$script:Settings.LibraryFarmChunkPause
                if ($cp -ge 60) {
                    $script:Settings.LibraryFarmChunkPause = 15
                    $cfgDirty = $true
                }
            } catch {}
            try {
                $apd = [double]$script:Settings.AfterPlayDelaySeconds
                if ($apd -ge 18) {
                    $script:Settings.AfterPlayDelaySeconds = 10
                    $cfgDirty = $true
                }
            } catch {}
            if ($cfgDirty) {
                try { Save-Config } catch {}
            }
            return
        } catch {
            Write-Status ('Config load error: {0}' -f $_.Exception.Message) 'Yellow'
        }
    }
    $script:Settings = $DefaultSettings.Clone()
    Ensure-BotStorage
    $script:ActiveBotIndex = -1
}

function Save-Config {
    try {
        Ensure-BotStorage
        Ensure-ActiveBotIndex
        $botArr = New-Object System.Collections.ArrayList
        for ($i = 0; $i -lt $script:Bots.Count; $i++) {
            $b = $script:Bots[$i]
            [void]$botArr.Add([ordered]@{
                Name      = [string]$b.Name
                SteamId64 = [string]$b.SteamId64
                ApiKey    = [string]$b.ApiKey
            })
        }
        $out = [ordered]@{}
        foreach ($k in $script:Settings.Keys) {
            $out[$k] = $script:Settings[$k]
        }
        $out['Bots'] = $botArr
        $out['ActiveBotName'] = Get-ActiveBotName
        $json = $out | ConvertTo-Json -Depth 6
        [System.IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding $false))
    } catch {
        Write-Status ('Could not save config: {0}' -f $_.Exception.Message) 'Yellow'
    }
}

function Test-SteamApiKey([string]$key) {
    if ([string]::IsNullOrWhiteSpace($key) -or $key.Length -lt 20) { return $false }
    try {
        $url = 'https://api.steampowered.com/ISteamUser/GetPlayerSummaries/v2/?key={0}&steamids=76561197960435530' -f $key
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 12
        $j = $r.Content | ConvertFrom-Json
        return ($null -ne $j.response)
    } catch {
        return $false
    }
}

function Test-SteamId64([string]$id) {
    return ($id -match '^7656119\d{10}$')
}

function Add-BotInteractive {
    Ensure-BotStorage
    Write-Status ''
    Write-Status '=== Add new bot ===' 'Cyan'
    $name = Read-Host 'ASF bot name'
    if ([string]::IsNullOrWhiteSpace($name)) {
        Write-Status 'Cancelled.' 'Yellow'
        return
    }
    for ($i = 0; $i -lt $script:Bots.Count; $i++) {
        if ([string]$script:Bots[$i].Name -eq $name) {
            Write-Status 'Bot with this name already exists.' 'Red'
            return
        }
    }
    $sid = ''
    while (-not (Test-SteamId64 $sid)) {
        Write-Status 'SteamID64 looks like: 7656119********** (17 digits, starts with 7656119)' 'DarkGray'
        Write-Status 'Find it: Steam -> profile -> account details, or steamid.io' 'DarkGray'
        $sid = Read-Host ('SteamID64 for {0}' -f $name)
        if (-not (Test-SteamId64 $sid)) { Write-Status 'Invalid SteamID64' 'Red' }
    }
    $key = ''
    while (-not (Test-SteamApiKey $key)) {
        Write-Status 'Get your Steam Web API key here (free):' 'DarkGray'
        Write-Status 'https://steamcommunity.com/dev/apikey' 'Cyan'
        $key = Read-Host ('Steam API Key for {0}' -f $name)
        if (-not (Test-SteamApiKey $key)) { Write-Status 'Invalid API Key' 'Red' }
    }
    [void]$script:Bots.Add((New-BotObject -Name $name -SteamId64 $sid -ApiKey $key))
    if ($script:Bots.Count -eq 1 -or $script:ActiveBotIndex -lt 0) {
        $script:ActiveBotIndex = 0
    }
    Save-Config
    Write-Status ('Bot ''{0}'' added. Total bots: {1} | Active: {2}' -f $name, $script:Bots.Count, (Get-ActiveBotName)) 'Green'
}

function Ensure-BotsConfigured {
    Ensure-BotStorage
    while ((Get-BotCount) -eq 0) {
        Write-Status ''
        Write-Status 'No bots configured. Add at least one bot.' 'Yellow'
        Add-BotInteractive
    }
    $changed = $false
    for ($i = 0; $i -lt $script:Bots.Count; $i++) {
        $b = $script:Bots[$i]
        while ([string]::IsNullOrWhiteSpace([string]$b.Name)) {
            $b.Name = Read-Host ('Bot #{0} name is empty. Enter ASF bot name' -f ($i + 1))
            $changed = $true
        }
        while (-not (Test-SteamId64 ([string]$b.SteamId64))) {
            Write-Status ('Bot ''{0}'': invalid SteamID64' -f $b.Name) 'Yellow'
            Write-Status 'SteamID64 example: 7656119********** (17 digits)' 'DarkGray'
            $b.SteamId64 = Read-Host ('Enter SteamID64 for {0}' -f $b.Name)
            $changed = $true
        }
        while (-not (Test-SteamApiKey ([string]$b.ApiKey))) {
            Write-Status ('Bot ''{0}'': invalid API Key' -f $b.Name) 'Yellow'
            Write-Status 'Get API key: https://steamcommunity.com/dev/apikey' 'Cyan'
            $b.ApiKey = Read-Host ('Enter Steam API Key for {0}' -f $b.Name)
            $changed = $true
        }
        $script:Bots[$i] = $b
    }
    if ($changed) { Save-Config }
    Ensure-ActiveBotIndex
    Write-Status ('Bots ready ({0}): {1} | Active: {2}' -f (Get-BotCount), ((Get-BotNames) -join ', '), (Get-ActiveBotName)) 'Green'
}

function Select-BotMenu {
    # Used only in Bot Manager (edit/delete) - pick any bot from the list
    Ensure-BotStorage
    $count = Get-BotCount
    if ($count -eq 0) {
        Write-Status 'No bots configured.' 'Red'
        return $null
    }
    Write-Status ''
    Write-Status 'Select bot:' 'Cyan'
    for ($i = 0; $i -lt $count; $i++) {
        $b = $script:Bots[$i]
        $mark = if ($i -eq $script:ActiveBotIndex) { ' <== active' } else { '' }
        Write-Status ('  {0}. {1}  ({2}){3}' -f ($i + 1), [string]$b.Name, [string]$b.SteamId64, $mark)
    }
    Write-Status '  B. Back'
    $c = (Read-Host 'Number').Trim()
    if (Test-IsBack $c) { $script:WentBack = $true; return $null }
    if ([string]::IsNullOrWhiteSpace($c)) { return $null }
    if ($c -notmatch '^\d+$') { return $null }
    $idx = [int]$c
    if ($idx -lt 1 -or $idx -gt $count) { return $null }
    return $script:Bots[$idx - 1]
}

function Manage-Bots {
    while ($true) {
        Ensure-BotStorage
        Ensure-ActiveBotIndex
        Write-Status ''
        Write-Status '=== Bot Manager ===' 'Cyan'
        Write-Status ('Active bot: {0}' -f (Get-ActiveBotName)) 'Green'
        if ($script:Bots.Count -eq 0) {
            Write-Status '  (no bots)' 'DarkGray'
        } else {
            for ($i = 0; $i -lt $script:Bots.Count; $i++) {
                $b = $script:Bots[$i]
                $keyPrev = if ([string]$b.ApiKey.Length -gt 6) { ([string]$b.ApiKey).Substring(0, 6) + '...' } else { '???' }
                $mark = if ($i -eq $script:ActiveBotIndex) { ' <== active' } else { '' }
                Write-Status ('  {0}. {1} | {2} | key={3}{4}' -f ($i + 1), $b.Name, $b.SteamId64, $keyPrev, $mark)
            }
        }
        Write-Status ''
        Write-Status '1. Add bot'
        Write-Status '2. Edit bot'
        Write-Status '3. Delete bot'
        Write-Status '4. Switch active bot  (all tasks use this bot)'
        Write-Status 'B. Back'
        $c = Read-Host 'Choice'
        if (Test-IsBack $c) { $script:WentBack = $true; return }
        switch ($c) {
            '1' {
                Add-BotInteractive
                # If this was the first bot, make it active
                if ((Get-BotCount) -eq 1) { $script:ActiveBotIndex = 0; Save-Config }
            }
            '2' {
                $bot = Select-BotMenu
                if ($null -eq $bot) { continue }
                Write-Status ('Editing bot: {0}' -f $bot.Name) 'Cyan'
                if ((Read-Host 'Change name? (Y/N)') -match '^[Yy]') {
                    $newName = Read-Host 'New ASF bot name'
                    if (-not [string]::IsNullOrWhiteSpace($newName)) { $bot.Name = $newName }
                }
                if ((Read-Host 'Change SteamID64? (Y/N)') -match '^[Yy]') {
                    Write-Status 'SteamID64 example: 7656119********** (17 digits)' 'DarkGray'
                    $sid = Read-Host 'New SteamID64'
                    if (Test-SteamId64 $sid) { $bot.SteamId64 = $sid } else { Write-Status 'Invalid, kept old.' 'Red' }
                }
                if ((Read-Host 'Change API Key? (Y/N)') -match '^[Yy]') {
                    Write-Status 'Get API key: https://steamcommunity.com/dev/apikey' 'Cyan'
                    $key = Read-Host 'New API Key'
                    if (Test-SteamApiKey $key) { $bot.ApiKey = $key } else { Write-Status 'Invalid, kept old.' 'Red' }
                }
                for ($i = 0; $i -lt $script:Bots.Count; $i++) {
                    if ([string]$script:Bots[$i].SteamId64 -eq [string]$bot.SteamId64 -or [string]$script:Bots[$i].Name -eq [string]$bot.Name) {
                        $script:Bots[$i] = $bot
                        break
                    }
                }
                Save-Config
                Write-Status 'Saved.' 'Green'
            }
            '3' {
                $bot = Select-BotMenu
                if ($null -eq $bot) { continue }
                if ((Read-Host ('Delete bot ''{0}''? (Y/N)' -f $bot.Name)) -match '^[Yy]') {
                    $wasActive = ([string]$bot.Name -eq (Get-ActiveBotName))
                    for ($i = $script:Bots.Count - 1; $i -ge 0; $i--) {
                        if ([string]$script:Bots[$i].Name -eq [string]$bot.Name) {
                            $script:Bots.RemoveAt($i)
                        }
                    }
                    Ensure-ActiveBotIndex
                    if ($wasActive -and (Get-BotCount) -gt 0) {
                        Write-Status ('Active bot switched to: {0}' -f (Get-ActiveBotName)) 'Yellow'
                    }
                    Save-Config
                    Write-Status 'Deleted.' 'Green'
                }
            }
            '4' { Switch-ActiveBotInteractive }
        }
    }
}

function Get-AsfUrl([string]$Path) {
    $base = $script:Settings.ASFBaseUrl.TrimEnd('/')
    $url = '{0}/{1}' -f $base, $Path
    if (-not [string]::IsNullOrWhiteSpace($script:Settings.IpcPassword)) {
        $sep = if ($url.Contains('?')) { '&' } else { '?' }
        $url = '{0}{1}password={2}' -f $url, $sep, [uri]::EscapeDataString($script:Settings.IpcPassword)
    }
    return $url
}

function Invoke-AsfCommand([string]$Command) {
    $url = Get-AsfUrl 'Command'
    $json = (@{ Command = $Command } | ConvertTo-Json -Compress)
    $attempt = 0
    while ($true) {
        try {
            $resp = Invoke-WebRequest -Uri $url -Method Post -Body $json -ContentType 'application/json; charset=utf-8' -UseBasicParsing -TimeoutSec 90
            $success = $true
            try {
                $obj = $resp.Content | ConvertFrom-Json
                if ($null -ne $obj.Success) { $success = [bool]$obj.Success }
            } catch {}
            return [pscustomobject]@{ Success = $success; Status = [int]$resp.StatusCode; Message = $resp.Content }
        } catch {
            $attempt++
            if ($attempt -ge 3) {
                return [pscustomobject]@{ Success = $false; Status = 0; Message = $_.Exception.Message }
            }
            Start-Sleep -Seconds (3 * $attempt)
        }
    }
}

function Reset-BotState([string]$BotName) {
    # reset clears play/Farming status (fixes empty "()" non-Steam game),
    # resume returns the bot to normal automatic ASF operation.
    if ([string]::IsNullOrWhiteSpace($BotName)) { return }
    try { $null = Invoke-AsfCommand ('reset {0}' -f $BotName) } catch {}
    Start-Sleep -Milliseconds 400
    try { $null = Invoke-AsfCommand ('resume {0}' -f $BotName) } catch {}
}

function Start-SleepInterruptible {
    param([int]$Seconds)
    # Sleep that still reacts to [S] Stop / [P] Pause hotkeys
    if ($Seconds -lt 1) { return }
    $end = [DateTime]::UtcNow.AddSeconds($Seconds)
    while ([DateTime]::UtcNow -lt $end) {
        if ($script:StopRequested) { return }
        Process-Hotkeys
        if ($script:StopRequested) { return }
        Start-Sleep -Milliseconds 400
    }
}

function Get-MarketDelaySeconds {
    # Safer delay between Steam market price requests (one item at a time).
    # Base default 10s + random 2-6s => ~12-16s per request to reduce temp bans.
    $base = 10.0
    try { $base = [double]$script:Settings.MarketDelaySeconds } catch {}
    if ($base -lt 8) { $base = 8 }
    $jitter = Get-Random -Minimum 2.0 -Maximum 6.5
    return ($base + $jitter)
}



function Stop-AllPlaying {
    # reset every known bot so Steam status is fully cleared
    Ensure-BotStorage
    for ($i = 0; $i -lt $script:Bots.Count; $i++) {
        $bn = [string]$script:Bots[$i].Name
        if ([string]::IsNullOrWhiteSpace($bn)) { continue }
        Reset-BotState $bn
    }
    $ab = Get-ActiveBot
    if ($null -ne $ab -and -not [string]::IsNullOrWhiteSpace([string]$ab.Name)) {
        Reset-BotState ([string]$ab.Name)
    }
    $script:CurrentlyPlaying = @()
    $script:ResumePlayCommand = $null
    $script:ResumePlayBots = $null
}

function Start-PlayingBots {
    param($bots, $appList)
    $appList = [string]$appList
    $script:ResumePlayCommand = $appList
    $script:ResumePlayBots = New-Object System.Collections.ArrayList
    foreach ($bot in @($bots)) {
        if ($null -eq $bot) { continue }
        $bn = [string]$bot.Name
        if ([string]::IsNullOrWhiteSpace($bn)) { continue }
        [void]$script:ResumePlayBots.Add($bot)
        if (Ensure-BotOnline $bn) {
            $null = Invoke-AsfCommand ('play {0} {1}' -f $bn, $appList)
        }
    }
    $script:CurrentlyPlaying = @($appList -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' })
}

function Resume-PlayingIfNeeded {
    if ([string]::IsNullOrWhiteSpace([string]$script:ResumePlayCommand)) { return }
    if ($null -eq $script:ResumePlayBots -or $script:ResumePlayBots.Count -eq 0) { return }
    foreach ($bot in $script:ResumePlayBots) {
        if ($null -eq $bot) { continue }
        $bn = [string]$bot.Name
        if ([string]::IsNullOrWhiteSpace($bn)) { continue }
        if (Ensure-BotOnline $bn) {
            $null = Invoke-AsfCommand ('play {0} {1}' -f $bn, $script:ResumePlayCommand)
        }
    }
}

function Pause-PlayingKeepResume {
    # Stop games but keep ResumePlayCommand so R can restart play
    Ensure-BotStorage
    for ($i = 0; $i -lt $script:Bots.Count; $i++) {
        $bn = [string]$script:Bots[$i].Name
        if (-not [string]::IsNullOrWhiteSpace($bn)) {
            # play 0 stops current games; reset is only at full stop
            try { $null = Invoke-AsfCommand ('play {0} 0' -f $bn) } catch {}
        }
    }
    $script:CurrentlyPlaying = @()
}

function Ensure-BotOnline([string]$BotName) {
    try {
        $url = Get-AsfUrl ('Bot/' + $BotName)
        $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 10
        $obj = $resp.Content | ConvertFrom-Json
        $connected = $true
        if ($obj.Result) {
            $botData = $obj.Result.($BotName)
            if ($botData -and $null -ne $botData.IsConnected) { $connected = [bool]$botData.IsConnected }
        }
        if ($connected) { return $true }
    } catch {}
    if ($script:Settings.AutoResumeBot) {
        Write-Status ('Bot {0} offline, trying resume...' -f $BotName) 'Yellow'
        $null = Invoke-AsfCommand ('resume {0}' -f $BotName)
        Start-Sleep -Seconds 6
        return $true
    }
    return $false
}

function Wait-SteamApi {
    # Global throttle for Steam Web API (GetOwnedGames / achievements / schema).
    # Base delay + small jitter so large libraries (10k-100k apps) stay under rate limits.
    $base = 2.2
    try { $base = [double]$script:Settings.SteamApiDelaySeconds } catch {}
    if ($base -lt 1.5) { $base = 1.5 }
    $jitter = Get-Random -Minimum 0.3 -Maximum 1.2
    $need = [TimeSpan]::FromSeconds($base + $jitter)
    $elapsed = [DateTime]::UtcNow - $script:LastSteamCall
    if ($elapsed -lt $need) {
        $waitSec = ($need - $elapsed).TotalSeconds
        if ($waitSec -gt 0) {
            if (Get-Command Start-SleepInterruptible -ErrorAction SilentlyContinue) {
                Start-SleepInterruptible -Seconds ([Math]::Ceiling($waitSec))
            } else {
                Start-Sleep -Seconds $waitSec
            }
        }
    }
    $script:LastSteamCall = [DateTime]::UtcNow
}

function Wait-AsfCommand {
    # Mild pacing between ASF IPC commands (aset/play/reset) on huge unlock runs
    $ms = 400
    try { $ms = [int]$script:Settings.AsfCommandDelayMs } catch {}
    if ($ms -lt 200) { $ms = 200 }
    Start-Sleep -Milliseconds $ms
}

function Get-OwnedAppIds([string]$ApiKey, [string]$SteamId64) {
    Wait-SteamApi
    $url = 'https://api.steampowered.com/IPlayerService/GetOwnedGames/v0001/?key={0}&steamid={1}&include_appinfo=0&include_played_free_games=1&skip_unvetted_apps=0&format=json' -f $ApiKey, $SteamId64
    $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 60
    $json = $r.Content | ConvertFrom-Json
    $list = @()
    if ($json.response.games) {
        foreach ($g in $json.response.games) { $list += [string]$g.appid }
    }
    return $list
}

function Get-SchemaCount([string]$ApiKey, [string]$AppId) {
    Wait-SteamApi
    try {
        $url = 'https://api.steampowered.com/ISteamUserStats/GetSchemaForGame/v2/?key={0}&appid={1}' -f $ApiKey, $AppId
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20
        $json = $r.Content | ConvertFrom-Json
        if ($json.game.availableGameStats.achievements) {
            return @($json.game.availableGameStats.achievements).Count
        }
        return 0
    } catch {
        return -1
    }
}

function Get-PlayerAchieved([string]$ApiKey, [string]$SteamId64, [string]$AppId) {
    Wait-SteamApi
    try {
        $url = 'https://api.steampowered.com/ISteamUserStats/GetPlayerAchievements/v1/?key={0}&steamid={1}&appid={2}' -f $ApiKey, $SteamId64, $AppId
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20
        $json = $r.Content | ConvertFrom-Json
        if (-not $json.playerstats.success) {
            return @{ Ok = $false; Achieved = 0; Total = 0 }
        }
        $items = @($json.playerstats.achievements)
        $ach = ($items | Where-Object { $_.achieved -eq 1 }).Count
        return @{ Ok = $true; Achieved = $ach; Total = $items.Count }
    } catch {
        return @{ Ok = $false; Achieved = 0; Total = 0 }
    }
}

function Load-IdList([string]$path) {
    if (-not (Test-Path -Path $path)) { return @() }
    # Accept pure AppIDs (blacklist / incomplete) and SteamID64|AppID (server-side)
    return @(Get-Content -Path $path -Encoding UTF8 |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -match '^\d+$' -or $_ -match '^\d+\|\d+$' } |
        Select-Object -Unique)
}

function Save-IdList([string]$path, [string[]]$ids) {
    $ids | Select-Object -Unique | Set-Content -Path $path -Encoding UTF8
}

function Get-CacheKey([string]$SteamId64, [string]$AppId) {
    return ('{0}:{1}' -f $SteamId64, $AppId)
}

function Load-Cache {
    $path = Get-Path 'CacheFile'
    if (-not (Test-Path -Path $path)) { return }
    try {
        $obj = Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
        $ver = 0
        try { $ver = [int]$obj.version } catch { $ver = 0 }
        if ($obj.games) {
            foreach ($p in $obj.games.PSObject.Properties) {
                $st = $p.Value.schemaTotal
                $ach = $p.Value.achieved
                $lc = $p.Value.lastCheck
                $lu = $null
                if ($p.Value.PSObject.Properties.Name -contains 'lastUnlock') { $lu = $p.Value.lastUnlock }
                # v15: older builds stored achieved=0 when Steam player stats failed (schema-only).
                # That inflated incomplete lists. Invalidate those entries so the next scan refetches.
                if ($ver -lt 15) {
                    $stN = $null
                    $achN = $null
                    try { if ($null -ne $st) { $stN = [int]$st } } catch {}
                    try { if ($null -ne $ach) { $achN = [int]$ach } } catch {}
                    if (($null -eq $lu) -and ($null -ne $stN) -and ($stN -gt 0) -and ($null -ne $achN) -and ($achN -eq 0)) {
                        $ach = $null
                        $lc = $null
                    }
                }
                $script:Cache.games[$p.Name] = @{
                    schemaTotal = $st
                    achieved    = $ach
                    lastCheck   = $lc
                    lastUnlock  = $lu
                }
            }
        }
        if ($ver -lt 15) {
            try { Save-Cache } catch {}
        }
    } catch {}
}

function Save-Cache {
    try {
        $path = Get-Path 'CacheFile'
        $out = @{ version = 15; games = $script:Cache.games }
        [System.IO.File]::WriteAllText($path, ($out | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding $false))
    } catch {}
}

function Load-FailCounts {
    $path = Get-Path 'FailCountFile'
    if (-not (Test-Path -Path $path)) { return }
    try {
        $obj = Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) {
            $script:FailCounts[$p.Name] = [int]$p.Value
        }
    } catch {}
}

function Save-FailCounts {
    try {
        $path = Get-Path 'FailCountFile'
        [System.IO.File]::WriteAllText($path, ($script:FailCounts | ConvertTo-Json), (New-Object System.Text.UTF8Encoding $false))
    } catch {}
}

function Register-Result([string]$SteamId64, [string]$AppId, [bool]$ok) {
    $fk = Get-CacheKey $SteamId64 $AppId
    if ($ok) {
        $script:FailCounts[$fk] = 0
        # Mark as complete in achievement cache so scan/unlock skip it next time
        if (-not $script:Cache.games.ContainsKey($fk)) {
            $script:Cache.games[$fk] = @{ schemaTotal = $null; achieved = $null; lastCheck = $null }
        }
        $e = $script:Cache.games[$fk]
        if ($null -ne $e.schemaTotal -and [int]$e.schemaTotal -gt 0) {
            $e.achieved = $e.schemaTotal
        } else {
            # Unknown schema - force refresh on next scan but record unlock time
            $e.achieved = $e.schemaTotal
        }
        $e.lastUnlock = (Get-Date).ToUniversalTime().ToString('o')
        $e.lastCheck = (Get-Date).ToUniversalTime().ToString('o')
        $script:Cache.games[$fk] = $e
        Save-Cache
    } else {
        if (-not $script:FailCounts.ContainsKey($fk)) { $script:FailCounts[$fk] = 0 }
        $script:FailCounts[$fk]++
        if ($script:FailCounts[$fk] -ge $script:Settings.FailuresBeforeServerSide) {
            $ssPath = Get-Path 'ServerSideFile'
            $list = Load-IdList $ssPath
            $tag = '{0}|{1}' -f $SteamId64, $AppId
            if ($tag -notin $list) {
                $list += $tag
                Save-IdList $ssPath $list
                Write-Status '  Moved to server-side list after multiple failures' 'Yellow'
            }
        }
    }
    Save-FailCounts
}

function Get-GameStatus($bot, [string]$AppId, [bool]$Force = $false) {
    # Prefer GetPlayerAchievements (real player progress). Schema alone must NOT invent incomplete.
    $ck = Get-CacheKey $bot.SteamId64 $AppId
    if (-not $script:Cache.games.ContainsKey($ck)) {
        $script:Cache.games[$ck] = @{ schemaTotal = $null; achieved = $null; lastCheck = $null }
    }
    $e = $script:Cache.games[$ck]
    $need = $Force -or ($null -eq $e.schemaTotal) -or ($null -eq $e.lastCheck)
    if (-not $need -and $e.lastCheck) {
        try {
            $ageH = ([DateTime]::UtcNow - [DateTime]::Parse($e.lastCheck)).TotalHours
            $complete = ($null -ne $e.schemaTotal -and $null -ne $e.achieved -and [int]$e.schemaTotal -gt 0 -and [int]$e.achieved -ge [int]$e.schemaTotal)
            $freshH = 48.0
            if ($complete) {
                try { $freshH = [double]$script:Settings.CacheFreshHoursComplete } catch { $freshH = 168.0 }
            } else {
                try { $freshH = [double]$script:Settings.CacheFreshHoursIncomplete } catch { $freshH = 48.0 }
            }
            if ($ageH -gt $freshH) { $need = $true }
        } catch {
            $need = $true
        }
    }
    if ($need) {
        $prog = Get-PlayerAchieved $bot.ApiKey $bot.SteamId64 $AppId
        if ($prog.Ok) {
            # Real player progress from Steam
            $e.achieved = [int]$prog.Achieved
            $e.schemaTotal = [Math]::Max(0, [int]$prog.Total)
        } else {
            # Stats unavailable (private / no stats / blocked). Schema may still list achievements,
            # but we must NOT treat that as "0 of N unlocked" - that massively inflates incomplete lists.
            $schema = Get-SchemaCount $bot.ApiKey $AppId
            if ($schema -ge 0) {
                $e.schemaTotal = [Math]::Max(0, $schema)
            } else {
                if ($null -eq $e.schemaTotal) { $e.schemaTotal = 0 }
            }
            # Keep previous achieved if we had one; otherwise leave $null (progress unknown)
        }
        $e.lastCheck = ([DateTime]::UtcNow).ToString('o')
        $script:Cache.games[$ck] = $e
    }
    $st = $null
    $ach = $null
    try { if ($null -ne $e.schemaTotal) { $st = [int]$e.schemaTotal } } catch {}
    try { if ($null -ne $e.achieved) { $ach = [int]$e.achieved } } catch {}
    $has = ($null -ne $st -and $st -gt 0)
    # Incomplete only when we know real player progress AND it is below total
    $incomplete = $has -and ($null -ne $ach) -and ($ach -lt $st)
    return @{ Has = $has; Incomplete = $incomplete; Schema = $st; Achieved = $ach; ProgressKnown = ($null -ne $ach) }
}

function Format-EtaSeconds([int]$sec) {
    if ($sec -lt 0) { $sec = 0 }
    if ($sec -lt 60) { return "$sec sec" }
    if ($sec -lt 3600) { return ('{0}m {1}s' -f [int]($sec / 60), ($sec % 60)) }
    return ('{0}h {1}m' -f [int]($sec / 3600), [int](($sec % 3600) / 60))
}

function Get-ActiveElapsed {
    if (-not $script:ProcessStartTime) { return [TimeSpan]::Zero }
    $elapsed = [DateTime]::UtcNow - $script:ProcessStartTime - $script:PausedTime
    if ($script:Paused -and $script:PauseStarted) {
        $elapsed = $elapsed - ([DateTime]::UtcNow - $script:PauseStarted)
    }
    if ($elapsed.TotalSeconds -lt 0) { return [TimeSpan]::Zero }
    return $elapsed
}

function Get-ElapsedAndEta {
    if (-not $script:ProcessStartTime) { return @{ Elapsed = '-'; ETA = '-' } }
    $elapsed = Get-ActiveElapsed
    $elapsedStr = '{0:hh\:mm\:ss}' -f $elapsed
    $etaStr = 'calculating...'
    $mode = [string]$script:OperationMode

    # Prefer fixed total-operation estimate when known (farm modes)
    if ($script:TotalEstimateSeconds -gt 0 -and ($mode -eq 'farm_chunk' -or $mode -eq 'farm_single')) {
        if ($script:Paused) {
            $etaStr = 'paused'
        } else {
            $left = [int]([Math]::Max(0, $script:TotalEstimateSeconds - $elapsed.TotalSeconds))
            $etaStr = Format-EtaSeconds $left
        }
    }
    elseif ($mode -eq 'unlock' -and $script:TotalTargets -gt 0) {
        $done = [Math]::Max(0, [int]$script:ProcessedCount)
        $leftItems = [Math]::Max(0, $script:TotalTargets - $done)
        if ($done -ge 1 -and $script:WorkSeconds -gt 0) {
            $avg = $script:WorkSeconds / $done
            $etaStr = Format-EtaSeconds ([int]($avg * $leftItems))
        } else {
            $etaStr = 'calculating...'
        }
    }
    elseif ($script:ProcessedCount -ge 1 -and $script:TotalTargets -gt 0 -and $script:WorkSeconds -gt 0) {
        $avg = $script:WorkSeconds / $script:ProcessedCount
        $leftItems = [Math]::Max(0, $script:TotalTargets - $script:ProcessedCount)
        $etaStr = Format-EtaSeconds ([int]($avg * $leftItems))
    }

    return @{ Elapsed = $elapsedStr; ETA = $etaStr }
}

function Show-HotkeyHelp {
    if ([string]$script:OperationMode -eq 'scan') {
        Write-Host 'Hotkeys: [P] Pause   [R] Resume   [S] Stop' -ForegroundColor Red
    } else {
        Write-Host 'Hotkeys: [P] Pause (stops game)   [R] Resume   [S] Stop' -ForegroundColor Red
    }
}

function Show-EtaLine {
    # Separate ETA line for the WHOLE operation (not per-game)
    $t = Get-ElapsedAndEta
    Write-Host ('>>> ETA (whole operation): {0}  |  Elapsed: {1}' -f $t.ETA, $t.Elapsed) -ForegroundColor Cyan
    $script:LastEtaShown = [DateTime]::UtcNow
}

function Show-EtaAndHotkeys {
    # ETA first, hotkeys on the next line
    Show-EtaLine
    Show-HotkeyHelp
}

function Show-EtaIfDue {
    # Repeat ETA + hotkeys every 5 minutes (and on first call)
    if (-not $script:LastEtaShown) {
        Show-EtaAndHotkeys
        Maybe-RefreshHtmlReport
        return
    }
    $mins = ([DateTime]::UtcNow - $script:LastEtaShown).TotalMinutes
    if ($mins -ge 5) {
        Show-EtaAndHotkeys
        Maybe-RefreshHtmlReport
    }
}

function Maybe-RefreshHtmlReport {
    # Soft live report for LAN viewers: rewrite HTML at most every 5 minutes during tasks
    try {
        if ([string]::IsNullOrWhiteSpace([string]$script:OperationMode)) { return }
        $now = [DateTime]::UtcNow
        if ($null -ne $script:LastHtmlRefresh) {
            if (($now - $script:LastHtmlRefresh).TotalMinutes -lt 5) { return }
        }
        $script:LastHtmlRefresh = $now
        Save-StatusJson
        $null = Generate-HtmlReport -Quiet
    } catch {}
}

function Test-IsBack([string]$InputText) {
    if ([string]::IsNullOrWhiteSpace($InputText)) { return $false }
    return ($InputText.Trim() -match '^(?i)b$')
}


function Get-ConfiguredHttpPort {
    $port = 6996
    try { $port = [int]$script:Settings.StatsHttpPort } catch {}
    if ($port -lt 1 -or $port -gt 65535) { $port = 6996 }
    return $port
}

function Get-StatusFilePath {
    try {
        $n = [string]$script:Settings.StatusFile
        if ([string]::IsNullOrWhiteSpace($n)) { $n = 'asf_manager_status.json' }
        return (Join-Path $scriptDir $n)
    } catch {
        return (Join-Path $scriptDir 'asf_manager_status.json')
    }
}

function Set-ActivityStatus {
    param(
        [string]$State = 'Idle',
        [string]$Detail = ''
    )
    if ([string]::IsNullOrWhiteSpace($State)) { $State = 'Idle' }
    $script:ActivityState = $State
    $script:ActivityDetail = [string]$Detail
    $script:ActivityUpdated = (Get-Date).ToUniversalTime().ToString('o')
    Save-StatusJson
}

function Save-StatusJson {
    try {
        $botName = ''
        try { $botName = [string](Get-ActiveBotName) } catch { $botName = '' }
        $state = [string]$script:ActivityState
        if ([string]::IsNullOrWhiteSpace($state)) { $state = 'Idle' }
        $detail = [string]$script:ActivityDetail
        $mode = [string]$script:OperationMode
        $text = $state
        if ($state -eq 'Idle' -and [string]::IsNullOrWhiteSpace($detail)) {
            $text = 'Idle - no active task'
        } else {
            $text = $state
            if (-not [string]::IsNullOrWhiteSpace($detail)) { $text = '{0}: {1}' -f $state, $detail }
            elseif (-not [string]::IsNullOrWhiteSpace($botName)) { $text = '{0} ({1})' -f $state, $botName }
        }
        $obj = [ordered]@{
            state   = $state
            detail  = $detail
            bot     = $botName
            mode    = $mode
            text    = $text
            updated = [string]$script:ActivityUpdated
        }
        $path = Get-StatusFilePath
        [System.IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding $false))
    } catch {}
}

function Read-HostAllowBack([string]$Prompt) {
    # Single Read-Host; returns $null if user typed B (back)
    $v = Read-Host $Prompt
    if (Test-IsBack $v) {
        $script:WentBack = $true
        return $null
    }
    return $v
}

function Pause-AfterAction {
    if ($script:WentBack) {
        $script:WentBack = $false
        return
    }
    if ($script:RemoteSkipPause) {
        $script:RemoteSkipPause = $false
        return
    }
    Read-Host 'Press Enter to return to menu'
}


function Get-RemoteCmdDir {
    $n = 'remote_cmds'
    try {
        if ($script:Settings.RemoteCmdDir) { $n = [string]$script:Settings.RemoteCmdDir }
    } catch {}
    $dir = Join-Path $scriptDir $n
    if (-not (Test-Path -LiteralPath $dir)) {
        try { New-Item -ItemType Directory -Path $dir -Force | Out-Null } catch {}
    }
    return $dir
}

function Clear-RemoteCmdDir {
    # Drop stale commands from previous runs so an old Farm cannot fire instead of Scan
    try {
        $dir = Get-RemoteCmdDir
        Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | ForEach-Object {
            try { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue } catch {}
        }
    } catch {}
}

function Write-RemoteCmdResult([string]$CmdPath, [string]$Status, [string]$Message) {
    try {
        $obj = @{
            status  = $Status
            message = $Message
            doneAt  = (Get-Date).ToUniversalTime().ToString('o')
        }
        $resultPath = $CmdPath + '.result.json'
        [System.IO.File]::WriteAllText($resultPath, ($obj | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding $false))
    } catch {}
    try { Remove-Item -LiteralPath $CmdPath -Force -ErrorAction SilentlyContinue } catch {}
}


function Limit-RemoteString([string]$Text, [int]$MaxLen = 500) {
    if ($null -eq $Text) { return '' }
    $s = [string]$Text
    if ($s.Length -gt $MaxLen) { $s = $s.Substring(0, $MaxLen) }
    return $s
}

function Get-SafeRemoteSeconds([string]$Raw) {
    # Returns $null if empty/invalid (caller uses config default). Never throws.
    if ([string]::IsNullOrWhiteSpace($Raw)) { return $null }
    $s = ($Raw.Trim())
    if ($s -notmatch '^\d{1,7}$') { return $null }
    $n = 0
    if (-not [int]::TryParse($s, [ref]$n)) { return $null }
    $min = 1
    try { $min = [int]$script:Settings.MinSafePlaySeconds } catch { $min = 5 }
    if ($min -lt 1) { $min = 1 }
    $max = 604800  # 7 days hard cap
    if ($n -lt $min) { $n = $min }
    if ($n -gt $max) { $n = $max }
    return $n
}

function Get-SafeRemoteAppIdList([string]$Raw) {
    # Only pure numeric AppIDs. Drops letters, paths, script junk.
    $out = New-Object System.Collections.Generic.List[string]
    if ([string]::IsNullOrWhiteSpace($Raw)) { return @() }
    $s = Limit-RemoteString $Raw 2000
    foreach ($part in $s.Split(@(',', ';', ' ', '|', "`t"), [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $p = $part.Trim()
        if ($p -match '^\d{1,10}$') {
            if ($out -notcontains $p) { [void]$out.Add($p) }
        }
        if ($out.Count -ge 500) { break }
    }
    return @($out)
}

function Test-SafeBotName([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    $n = $Name.Trim()
    if ($n.Length -gt 64) { return $false }
    # ASF bot names are plain tokens - reject path/shell metacharacters
    return ($n -match '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$')
}

function Process-RemoteCommands {
    param([switch]$AllowStartTasks)
    $dir = Get-RemoteCmdDir
    if (-not (Test-Path -LiteralPath $dir)) { return }
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.cmd.json' -File -ErrorAction SilentlyContinue | Sort-Object Name)
    foreach ($f in $files) {
        $cmd = $null
        try {
            $cmd = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
        } catch {
            try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue } catch {}
            continue
        }
        $action = ''
        try { $action = ([string]$cmd.action).Trim().ToLowerInvariant() } catch {}
        $arg = ''
        try { $arg = [string]$cmd.arg } catch {}
        if ([string]::IsNullOrWhiteSpace($action)) {
            Write-RemoteCmdResult $f.FullName 'error' 'Empty action'
            continue
        }

        # Always-allowed control while a task runs
        if ($action -eq 'pause') {
            if (-not $script:Paused) {
                $script:Paused = $true
                $script:PauseStarted = [DateTime]::UtcNow
                Write-Host '>>> REMOTE PAUSE' -ForegroundColor Red
                try { Pause-PlayingKeepResume } catch {}
                Set-ActivityStatus -State 'Paused' -Detail 'remote'
            }
            Write-RemoteCmdResult $f.FullName 'ok' 'Paused'
            continue
        }
        if ($action -eq 'resume') {
            if ($script:Paused) {
                if ($script:PauseStarted) {
                    $pauseDur = [DateTime]::UtcNow - $script:PauseStarted
                    $script:PausedTime += $pauseDur
                    if ($script:FarmEndTime) { $script:FarmEndTime = $script:FarmEndTime.Add($pauseDur) }
                    $script:PauseStarted = $null
                }
                $script:Paused = $false
                Write-Host '>>> REMOTE RESUME' -ForegroundColor Green
                try {
                    if ($script:ResumePlayCommand -and $script:ResumePlayBots) {
                        Start-PlayingBots -bots $script:ResumePlayBots -appList $script:ResumePlayCommand
                    }
                } catch {}
            }
            Write-RemoteCmdResult $f.FullName 'ok' 'Resumed'
            continue
        }
        if ($action -eq 'stop') {
            $script:StopRequested = $true
            $script:Paused = $false
            Write-Host '>>> REMOTE STOP' -ForegroundColor Red
            try { Stop-AllPlaying } catch {}
            try { Reset-BotState (Get-ActiveBotName) } catch {}
            Write-RemoteCmdResult $f.FullName 'ok' 'Stop requested'
            continue
        }
        if ($action -eq 'refresh') {
            try {
                Save-StatusJson
                $null = Generate-HtmlReport -Quiet
                Write-RemoteCmdResult $f.FullName 'ok' 'Report refreshed'
            } catch {
                Write-RemoteCmdResult $f.FullName 'error' $_.Exception.Message
            }
            continue
        }
        if ($action -eq 'set_bot') {
            $name = (Limit-RemoteString $arg 64).Trim()
            if (-not (Test-SafeBotName $name)) {
                Write-RemoteCmdResult $f.FullName 'error' 'Invalid bot name'
                continue
            }
            $found = $false
            Ensure-BotStorage
            for ($i = 0; $i -lt $script:Bots.Count; $i++) {
                if ([string]$script:Bots[$i].Name -eq $name) {
                    $script:ActiveBotIndex = $i
                    Save-Config
                    Save-StatusJson
                    Write-Host ('>>> REMOTE active bot: {0}' -f $name) -ForegroundColor Cyan
                    $found = $true
                    break
                }
            }
            if ($found) { Write-RemoteCmdResult $f.FullName 'ok' ('Active bot: {0}' -f $name) }
            else { Write-RemoteCmdResult $f.FullName 'error' ('Bot not found: {0}' -f $name) }
            continue
        }

        # Start tasks only when idle (no active OperationMode) and allowed
        $startActions = @('scan','unlock_incomplete','unlock_all','farm_library','unlock_appids','farm_appids')
        if ($action -notin $startActions) {
            Write-RemoteCmdResult $f.FullName 'error' ('Unknown action: {0}' -f $action)
            continue
        }
        if (-not $AllowStartTasks) {
            Write-RemoteCmdResult $f.FullName 'busy' 'Script is busy. Use Pause/Resume/Stop or wait for idle.'
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace([string]$script:OperationMode)) {
            Write-RemoteCmdResult $f.FullName 'busy' ('Busy: {0}' -f $script:OperationMode)
            continue
        }
        # Only ONE queued start-task at a time (prevents scan+farm race overwriting each other)
        if (-not [string]::IsNullOrWhiteSpace([string]$script:RemoteMenuChoice)) {
            Write-RemoteCmdResult $f.FullName 'busy' ('Already queued menu {0}. Wait until it starts.' -f $script:RemoteMenuChoice)
            continue
        }

        switch ($action) {
            'scan' {
                $script:RemoteFarmSeconds = $null
                $script:RemoteMenuArgs = $null
                $script:RemoteMenuChoice = '1'
                $script:RemoteAutoConfirm = $true
                $script:RemoteSkipPause = $true
                Set-ActivityStatus -State 'Queued' -Detail 'Scan library (waiting for main menu)'
                Write-Host '>>> REMOTE queued: Scan library (menu 1)' -ForegroundColor Cyan
                Write-RemoteCmdResult $f.FullName 'ok' 'Queued: Scan library'
            }
            'unlock_incomplete' {
                $script:RemoteFarmSeconds = $null
                $script:RemoteMenuArgs = $null
                $script:RemoteMenuChoice = '2'
                $script:RemoteAutoConfirm = $true
                $script:RemoteSkipPause = $true
                Set-ActivityStatus -State 'Queued' -Detail 'Unlock incomplete'
                Write-Host '>>> REMOTE queued: Unlock incomplete (menu 2)' -ForegroundColor Cyan
                Write-RemoteCmdResult $f.FullName 'ok' 'Queued: Unlock incomplete'
            }
            'unlock_all' {
                $script:RemoteFarmSeconds = $null
                $script:RemoteMenuArgs = $null
                $script:RemoteMenuChoice = '4'
                $script:RemoteAutoConfirm = $true
                $script:RemoteSkipPause = $true
                Set-ActivityStatus -State 'Queued' -Detail 'Unlock ALL'
                Write-Host '>>> REMOTE queued: Unlock ALL (menu 4)' -ForegroundColor Cyan
                Write-RemoteCmdResult $f.FullName 'ok' 'Queued: Unlock all'
            }
            'farm_library' {
                $script:RemoteFarmSeconds = Get-SafeRemoteSeconds $arg
                $script:RemoteMenuArgs = $null
                $script:RemoteMenuChoice = '6'
                $script:RemoteAutoConfirm = $true
                $script:RemoteSkipPause = $true
                $det = 'Farm ALL library'
                if ($null -ne $script:RemoteFarmSeconds) { $det = 'Farm ALL library ({0}s/chunk)' -f $script:RemoteFarmSeconds }
                Set-ActivityStatus -State 'Queued' -Detail $det
                Write-Host ('>>> REMOTE queued: {0} (menu 6)' -f $det) -ForegroundColor Cyan
                Write-RemoteCmdResult $f.FullName 'ok' ('Queued: {0}' -f $det)
            }
            'unlock_appids' {
                $ids = Get-SafeRemoteAppIdList $arg
                if ($ids.Count -eq 0) {
                    Write-RemoteCmdResult $f.FullName 'error' 'No valid AppIDs (digits only, comma-separated)'
                    break
                }
                $script:RemoteFarmSeconds = $null
                $script:RemoteMenuArgs = ($ids -join ',')
                $script:RemoteMenuChoice = '3'
                $script:RemoteAutoConfirm = $true
                $script:RemoteSkipPause = $true
                Set-ActivityStatus -State 'Queued' -Detail ('Unlock AppIDs: {0}' -f ($ids -join ','))
                Write-Host ('>>> REMOTE queued: Unlock AppIDs (menu 3): {0}' -f ($ids -join ',')) -ForegroundColor Cyan
                Write-RemoteCmdResult $f.FullName 'ok' ('Queued: Unlock AppIDs {0}' -f ($ids -join ','))
            }
            'farm_appids' {
                $script:RemoteFarmSeconds = $null
                $appPart = [string]$arg
                if ($arg -match '^(.*)\|([^|]+)$') {
                    $appPart = $Matches[1]
                    $script:RemoteFarmSeconds = Get-SafeRemoteSeconds $Matches[2]
                }
                $ids = Get-SafeRemoteAppIdList $appPart
                if ($ids.Count -eq 0) {
                    Write-RemoteCmdResult $f.FullName 'error' 'No valid AppIDs (digits only, comma-separated)'
                    break
                }
                $script:RemoteMenuArgs = ($ids -join ',')
                $script:RemoteMenuChoice = '5'
                $script:RemoteAutoConfirm = $true
                $script:RemoteSkipPause = $true
                Set-ActivityStatus -State 'Queued' -Detail ('Farm AppIDs: {0}' -f ($ids -join ','))
                Write-Host ('>>> REMOTE queued: Farm AppIDs (menu 5): {0}' -f ($ids -join ',')) -ForegroundColor Cyan
                Write-RemoteCmdResult $f.FullName 'ok' ('Queued: Farm AppIDs {0}' -f ($ids -join ','))
            }
            default {
                Write-RemoteCmdResult $f.FullName 'error' ('Unknown action: {0}' -f $action)
            }
        }
        # Do not process more start-tasks in this pass
        break
    }
}




function Process-Hotkeys {
    try { Process-RemoteCommands } catch {}
    while ([Console]::KeyAvailable) {
        $key = [Console]::ReadKey($true)
        switch ($key.Key) {
            'P' {
                if (-not $script:Paused) {
                    $script:Paused = $true
                    $script:PauseStarted = [DateTime]::UtcNow
                    Write-Host '>>> PAUSED - stopping games...' -ForegroundColor Red
                    Pause-PlayingKeepResume
                }
            }
            'R' {
                if ($script:Paused) {
                    if ($script:PauseStarted) {
                        $pauseDur = [DateTime]::UtcNow - $script:PauseStarted
                        $script:PausedTime += $pauseDur
                        if ($script:FarmEndTime) {
                            $script:FarmEndTime = $script:FarmEndTime.Add($pauseDur)
                        }
                        $script:PauseStarted = $null
                    }
                    $script:Paused = $false
                    Write-Host '>>> RESUMED - starting games again...' -ForegroundColor Green
                    Resume-PlayingIfNeeded
                }
            }
            'S' {
                $script:StopRequested = $true
                $script:Paused = $false
                Write-Host '>>> STOP - reset bot state...' -ForegroundColor Red
                Stop-AllPlaying
            }
        }
    }
    while ($script:Paused -and -not $script:StopRequested) {
        Start-Sleep -Milliseconds 350
        while ([Console]::KeyAvailable) {
            $key = [Console]::ReadKey($true)
            if ($key.Key -eq 'R') {
                if ($script:PauseStarted) {
                    $pauseDur = [DateTime]::UtcNow - $script:PauseStarted
                    $script:PausedTime += $pauseDur
                    if ($script:FarmEndTime) {
                        $script:FarmEndTime = $script:FarmEndTime.Add($pauseDur)
                    }
                    $script:PauseStarted = $null
                }
                $script:Paused = $false
                Write-Host '>>> RESUMED - starting games again...' -ForegroundColor Green
                Resume-PlayingIfNeeded
            }
            elseif ($key.Key -eq 'S') {
                $script:StopRequested = $true
                $script:Paused = $false
                Write-Host '>>> STOP - reset bot state...' -ForegroundColor Red
                Stop-AllPlaying
            }
        }
    }
}

function Open-LogWriter {
    $path = Get-Path 'LogFile'
    $utf8 = New-Object System.Text.UTF8Encoding $false
    $needHeader = -not (Test-Path -Path $path)
    $script:CsvWriter = New-Object System.IO.StreamWriter($path, $true, $utf8)
    if ($needHeader) {
        $script:CsvWriter.WriteLine('timestamp,bot,appId,action,success,message')
    }
}

function Write-Log($botName, $appId, $action, $success, $msg) {
    if (-not $script:CsvWriter) { return }
    $m = ($msg -replace '"', '''' -replace "[\r\n]", ' ')
    if ($m.Length -gt 120) { $m = $m.Substring(0, 120) }
    $line = '{0},{1},{2},{3},{4},"{5}"' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $botName, $appId, $action, $success, $m
    $script:CsvWriter.WriteLine($line)
    $script:CsvWriter.Flush()
}

function Scan-LibraryForBot($bot) {
    Write-Status ''
    Write-Status ('Scanning library for bot: {0} ({1})' -f $bot.Name, $bot.SteamId64) 'Cyan'
    $all = Get-OwnedAppIds $bot.ApiKey $bot.SteamId64
    Write-Status ('Owned apps: {0}' -f $all.Count) 'Green'
    $blacklist = Load-IdList (Get-Path 'BlacklistFile')
    $serverside = Load-IdList (Get-Path 'ServerSideFile')
    $incomplete = New-Object System.Collections.Generic.List[string]
    $stats = @{ NoAch = 0; Full = 0; Incomplete = 0; Skipped = 0 }
    if ($all.Count -gt 5000) {
        Write-Status ('  Large library ({0} games). Using cache + ~2.5s Steam API pacing. First full scan can take many hours.' -f $all.Count) 'Yellow'
    }
    $saveEvery = 40
    try { $saveEvery = [int]$script:Settings.ScanCacheSaveEvery } catch {}
    if ($saveEvery -lt 10) { $saveEvery = 10 }

    $script:StopRequested = $false
    $script:Paused = $false
    $script:PausedTime = [TimeSpan]::Zero
    $script:ProcessStartTime = [DateTime]::UtcNow
    $script:LastEtaShown = $null
    $script:OperationMode = 'scan'
    $script:TotalTargets = [Math]::Max(1, $all.Count)
    $script:ProcessedCount = 0
    $script:WorkSeconds = 0
    Set-ActivityStatus -State 'Scan library' -Detail ('bot {0}, {1} apps' -f $bot.Name, $all.Count)
    Show-EtaAndHotkeys

    $i = 0
    try {
        foreach ($appid in $all) {
            if ($script:StopRequested) { break }
            Process-Hotkeys
            Show-EtaIfDue
            $i++
            $script:ProcessedCount = $i
            if ($i % 40 -eq 0) {
                Write-Status ('  Checked {0} / {1}... (incomplete so far: {2})' -f $i, $all.Count, $incomplete.Count) 'DarkGray'
            }
            if (($i % $saveEvery) -eq 0) {
                Save-Cache
                Save-StatusJson
            }
            if ($appid -in $blacklist) { $stats.Skipped++; continue }
            $ssTag = '{0}|{1}' -f $bot.SteamId64, $appid
            if ($ssTag -in $serverside) { $stats.Skipped++; continue }
            $itemStart = [DateTime]::UtcNow
            $st = Get-GameStatus $bot $appid -Force $false
            $script:WorkSeconds += ([DateTime]::UtcNow - $itemStart).TotalSeconds
            if (-not $st.Has) { $stats.NoAch++; continue }
            if ($st.Incomplete) {
                $stats.Incomplete++
                $incomplete.Add($appid)
            } elseif ($st.ProgressKnown) {
                $stats.Full++
            } else {
                # Has schema but no reliable player progress - skip (not incomplete, not 100%)
                $stats.Skipped++
            }
        }
    }
    finally {
        $script:OperationMode = ''
        $script:FarmEndTime = $null
        Set-ActivityStatus -State 'Idle' -Detail ''
    }
    Save-Cache
    $list = $incomplete.ToArray()
    $incPath = Join-Path $scriptDir ('incomplete_{0}.txt' -f $bot.Name)
    Save-IdList $incPath $list
    Write-Status ('Scan finished for {0}:' -f $bot.Name) 'Cyan'
    Write-Status ('  100%: {0} | Incomplete: {1} | NoAch: {2} | Skipped: {3}' -f $stats.Full, $stats.Incomplete, $stats.NoAch, $stats.Skipped)
    $null = Generate-HtmlReport -Quiet
    return $list
}

function Do-UnlockForBot {
    param(
        $bot,
        $targets,
        $withPlay = $false,
        $playSeconds = 8
    )

    # Normalize targets to string list (avoids "Argument types do not match")
    $targetList = New-Object System.Collections.Generic.List[string]
    foreach ($t in @($targets)) {
        $s = [string]$t
        if ($s -match '^\d+$') { [void]$targetList.Add($s) }
    }
    if ($targetList.Count -eq 0) {
        Write-Status ('No games to process for {0}.' -f $bot.Name) 'Yellow'
        return
    }
    $playSeconds = [int]$playSeconds
    if ($playSeconds -lt 1) { $playSeconds = [int]$script:Settings.MinSafePlaySeconds }
    $doPlay = $false
    if ($withPlay -eq $true -or [string]$withPlay -match '^(1|true|yes)$') { $doPlay = $true }

    $script:OperationMode = 'unlock'
    Set-ActivityStatus -State 'Unlock achievements' -Detail ('bot {0}, {1} games' -f $bot.Name, $targetList.Count)
    $script:TotalTargets = $targetList.Count
    $script:CurrentIndex = 0
    $script:ProcessedCount = 0
    $script:WorkSeconds = 0
    $script:TotalEstimateSeconds = 0
    $script:ProcessStartTime = [DateTime]::UtcNow
    $script:PausedTime = [TimeSpan]::Zero
    $script:PauseStarted = $null
    $script:StopRequested = $false
    $script:Paused = $false
    $script:SessionSuccess = 0
    $script:SessionFailed = 0
    $script:SessionUnlocks = 0
    $script:FarmEndTime = $null
    $script:LastEtaShown = $null
    Open-LogWriter
    Write-Status ('Unlock on bot {0} - {1} games' -f $bot.Name, $targetList.Count) 'Cyan'
    Show-EtaAndHotkeys
    try {
        for ($i = 0; $i -lt $targetList.Count; $i++) {
            if ($script:StopRequested) { break }
            Process-Hotkeys
            Show-EtaIfDue
            if ($script:StopRequested) { break }
            $appid = $targetList[$i]
            $script:CurrentIndex = $i + 1
            $itemStart = [DateTime]::UtcNow
            Write-Status ('[{0}/{1}] {2} | AppID {3}' -f ($i + 1), $targetList.Count, $bot.Name, $appid) 'White'
            if ($doPlay) {
                $botArr = New-Object System.Collections.ArrayList
                [void]$botArr.Add($bot)
                Start-PlayingBots -bots $botArr -appList $appid
                $script:FarmEndTime = [DateTime]::UtcNow.AddSeconds($playSeconds)
                while ([DateTime]::UtcNow -lt $script:FarmEndTime -and -not $script:StopRequested) {
                    Process-Hotkeys
                    Show-EtaIfDue
                    if ($script:StopRequested) { break }
                    Start-Sleep -Milliseconds 300
                }
                try { $null = Invoke-AsfCommand ('play {0} 0' -f $bot.Name) } catch {}
                $script:CurrentlyPlaying = @()
                $script:ResumePlayCommand = $null
                $script:FarmEndTime = $null
                Start-Sleep -Seconds 2
            }
            if ($script:StopRequested) { break }
            if (-not (Ensure-BotOnline $bot.Name)) {
                $script:SessionFailed++
                $script:ProcessedCount++
                continue
            }
            Wait-AsfCommand
            $res = Invoke-AsfCommand ('aset {0} {1} *' -f $bot.Name, $appid)
            Write-Log $bot.Name $appid 'aset' $res.Success $res.Message
            if ($res.Success) {
                $script:SessionSuccess++
                $script:SessionUnlocks++
                Register-Result $bot.SteamId64 $appid $true
                Write-Status '  SUCCESS' 'Green'
            } else {
                $script:SessionFailed++
                Register-Result $bot.SteamId64 $appid $false
                Write-Status '  FAILED' 'Red'
            }
            $script:ProcessedCount++
            $script:WorkSeconds += ([DateTime]::UtcNow - $itemStart).TotalSeconds
            if (($script:ProcessedCount % 25) -eq 0) { Save-Cache }
            if ($i -lt $targetList.Count - 1 -and -not $script:StopRequested) {
                $delay = if ($doPlay) {
                    [double]$script:Settings.AfterPlayDelaySeconds
                } else {
                    # Safer pacing on huge unlock batches (min ~3.5s)
                    $minD = [Math]::Max(3.5, [double]$script:Settings.MinDelaySeconds)
                    $maxD = [Math]::Max($minD + 0.5, [double]$script:Settings.MaxDelaySeconds)
                    Get-Random -Minimum $minD -Maximum ($maxD + 0.1)
                }
                $endDelay = [DateTime]::UtcNow.AddSeconds($delay)
                while ([DateTime]::UtcNow -lt $endDelay -and -not $script:StopRequested) {
                    Process-Hotkeys
                    Start-Sleep -Milliseconds 300
                }
            }
        }
    }
    finally {
        Reset-BotState ([string]$bot.Name)
        Stop-AllPlaying
        if ($script:CsvWriter) {
            $script:CsvWriter.Close()
            $script:CsvWriter = $null
        }
        Save-Cache
        $null = Generate-HtmlReport -Quiet
        $script:OperationMode = ''
        $script:FarmEndTime = $null
        $script:TotalEstimateSeconds = 0
        Set-ActivityStatus -State 'Idle' -Detail ''
    }
    Write-Status ('Bot {0} done. Success: {1} | Failed: {2}' -f $bot.Name, $script:SessionSuccess, $script:SessionFailed) 'Cyan'
}

function Do-PlayFarmForBots {
    param(
        $Targets,
        $PlaySeconds = 8,
        $Chunked = $false,
        $Bots
    )

    # --- normalize inputs (no strict types = no "Argument types do not match") ---
    $targetList = New-Object System.Collections.Generic.List[string]
    foreach ($t in @($Targets)) {
        $s = [string]$t
        if ($s -match '^\d+$') { [void]$targetList.Add($s) }
    }
    $botList = New-Object System.Collections.ArrayList
    foreach ($b in @($Bots)) {
        if ($null -eq $b) { continue }
        if (-not [string]::IsNullOrWhiteSpace([string]$b.Name)) {
            [void]$botList.Add($b)
        }
    }
    $PlaySeconds = [int]$PlaySeconds
    if ($PlaySeconds -lt 1) { $PlaySeconds = [int]$script:Settings.MinSafePlaySeconds }
    $isChunked = $false
    if ($Chunked -eq $true -or [string]$Chunked -eq '1' -or [string]$Chunked -match '^(true|yes)$') {
        $isChunked = $true
    }

    if ($targetList.Count -eq 0) {
        Write-Status 'No games to farm.' 'Yellow'
        return
    }
    if ($botList.Count -eq 0) {
        Write-Status 'No valid bots selected for farming.' 'Yellow'
        return
    }

    $script:TotalTargets = $targetList.Count
    $script:CurrentIndex = 0
    $script:ProcessStartTime = [DateTime]::UtcNow
    $script:PausedTime = [TimeSpan]::Zero
    $script:PauseStarted = $null
    $script:StopRequested = $false
    $script:Paused = $false
    $script:ProcessedCount = 0
    $script:WorkSeconds = 0
    $script:FarmPlaySeconds = $PlaySeconds
    $script:FarmChunkSize = [Math]::Max(1, [int]$script:Settings.LibraryFarmBatchSize)
    $script:FarmChunkPause = [int]$script:Settings.LibraryFarmChunkPause
    $script:FarmEndTime = $null
    $script:LastEtaShown = $null

    # Whole-operation ETA estimate
    if ($isChunked) {
        $script:OperationMode = 'farm_chunk'
        Set-ActivityStatus -State 'Farm library' -Detail 'safe chunks'
        $size = $script:FarmChunkSize
        $numChunks = [int][Math]::Ceiling($targetList.Count / [double]$size)
        $script:TotalEstimateSeconds = ($numChunks * $PlaySeconds) + ([Math]::Max(0, $numChunks - 1) * $script:FarmChunkPause)
    } else {
        $script:OperationMode = 'farm_single'
        Set-ActivityStatus -State 'Farm playtime' -Detail 'selected AppIDs'
        $script:TotalEstimateSeconds = $PlaySeconds
    }

    $botNames = ($botList | ForEach-Object { $_.Name }) -join ', '
    Write-Status ('Play/Farm | Duration: {0} sec/chunk | Bots: {1} | Games: {2}' -f `
        $PlaySeconds, $botNames, $targetList.Count) 'Magenta'
    Show-EtaAndHotkeys

    try {
        if ($isChunked) {
            $size = $script:FarmChunkSize
            for ($c = 0; $c -lt $targetList.Count; $c += $size) {
                if ($script:StopRequested) { break }
                Process-Hotkeys
                Show-EtaIfDue
                if ($script:StopRequested) { break }
                $endIdx = [Math]::Min($c + $size - 1, $targetList.Count - 1)
                $chunk = New-Object System.Collections.Generic.List[string]
                for ($j = $c; $j -le $endIdx; $j++) { [void]$chunk.Add($targetList[$j]) }
                $list = ($chunk -join ',')
                $script:CurrentIndex = $c
                Write-Status ('Chunk [{0}-{1}/{2}]: {3}' -f ($c + 1), ($endIdx + 1), $targetList.Count, $list) 'Magenta'
                Start-PlayingBots -bots $botList -appList $list
                $script:FarmEndTime = [DateTime]::UtcNow.AddSeconds($PlaySeconds)
                $w0 = [DateTime]::UtcNow
                while ([DateTime]::UtcNow -lt $script:FarmEndTime -and -not $script:StopRequested) {
                    Process-Hotkeys
                    Show-EtaIfDue
                    if ($script:StopRequested) { break }
                    Start-Sleep -Seconds 1
                }
                $script:WorkSeconds += ([DateTime]::UtcNow - $w0).TotalSeconds
                $script:ProcessedCount = $endIdx + 1
                $script:CurrentIndex = $endIdx + 1
                foreach ($bot in $botList) {
                    try { $null = Invoke-AsfCommand ('play {0} 0' -f $bot.Name) } catch {}
                }
                $script:CurrentlyPlaying = @()
                $script:ResumePlayCommand = $null
                $script:FarmEndTime = $null
                if ($c + $size -lt $targetList.Count -and -not $script:StopRequested) {
                    Write-Status ('Pause between chunks {0}s...' -f $script:FarmChunkPause) 'Yellow'
                    $pe = [DateTime]::UtcNow.AddSeconds($script:FarmChunkPause)
                    while ([DateTime]::UtcNow -lt $pe -and -not $script:StopRequested) {
                        Process-Hotkeys
                        Show-EtaIfDue
                        Start-Sleep -Milliseconds 400
                    }
                }
            }
        } else {
            $maxConc = [Math]::Max(1, [int]$script:Settings.MaxConcurrentPlay)
            $take = [Math]::Min($maxConc, $targetList.Count)
            $parts = New-Object System.Collections.Generic.List[string]
            for ($j = 0; $j -lt $take; $j++) { [void]$parts.Add($targetList[$j]) }
            $list = ($parts -join ',')
            Write-Status ('Playing: {0}' -f $list) 'Magenta'
            Start-PlayingBots -bots $botList -appList $list
            $script:FarmEndTime = [DateTime]::UtcNow.AddSeconds($PlaySeconds)
            $w0 = [DateTime]::UtcNow
            while ([DateTime]::UtcNow -lt $script:FarmEndTime -and -not $script:StopRequested) {
                Process-Hotkeys
                Show-EtaIfDue
                if ($script:StopRequested) { break }
                Start-Sleep -Seconds 1
            }
            $script:ProcessedCount = $targetList.Count
            $script:CurrentIndex = $targetList.Count
        }
    }
    finally {
        # Full reset - clears empty "()" non-Steam status
        foreach ($bot in $botList) {
            Reset-BotState ([string]$bot.Name)
        }
        Stop-AllPlaying
        $script:OperationMode = ''
        $script:FarmEndTime = $null
        $script:TotalEstimateSeconds = 0
        $script:ResumePlayCommand = $null
        $script:ResumePlayBots = $null
        Set-ActivityStatus -State 'Idle' -Detail ''
    }
    Write-Status 'Play/Farm finished. Bot reset done.' 'Green'
}

function Get-SteamInventory([string]$SteamId, [string]$AppId) {
    # Steam community items (cards/backgrounds/emotes) use context 6
    # Full pagination via last_assetid / start_assetid (needed for 2k+ / 10k+ inventories)
    $context = if ($AppId -eq '753') { '6' } else { '2' }

    $headers = @{
        'User-Agent'       = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36'
        'Accept'           = 'application/json, text/javascript, */*; q=0.01'
        'Accept-Language'  = 'en-US,en;q=0.9'
        'Referer'          = ('https://steamcommunity.com/profiles/{0}/inventory' -f $SteamId)
        'Origin'           = 'https://steamcommunity.com'
        'X-Requested-With' = 'XMLHttpRequest'
    }

    $allAssets = New-Object System.Collections.Generic.List[object]
    $descMap = @{}
    $startAssetId = $null
    $page = 0
    $maxPages = 50   # safety: 50 * 2000 = 100k assets

    while ($page -lt $maxPages) {
        $page++
        $url = 'https://steamcommunity.com/inventory/{0}/{1}/{2}?l=english&count=2000' -f $SteamId, $AppId, $context
        if (-not [string]::IsNullOrWhiteSpace($startAssetId)) {
            $url = $url + ('&start_assetid={0}' -f $startAssetId)
        }

        $json = $null
        $ok = $false
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            try {
                $resp = Invoke-WebRequest -Uri $url -Headers $headers -UseBasicParsing -TimeoutSec 40
                $json = $resp.Content | ConvertFrom-Json
                if ($json -and ($json.success -eq $true -or $json.success -eq 1 -or $json.assets -or $json.rgInventory)) {
                    $ok = $true
                    break
                }
            } catch {
                if ($attempt -lt 3) { Start-Sleep -Seconds (2 * $attempt) }
            }
        }

        if (-not $ok -or $null -eq $json) {
            if ($page -eq 1) {
                # Fallback once: smaller count, then legacy endpoint
                try {
                    $url75 = 'https://steamcommunity.com/inventory/{0}/{1}/{2}?l=english&count=75' -f $SteamId, $AppId, $context
                    $resp = Invoke-WebRequest -Uri $url75 -Headers $headers -UseBasicParsing -TimeoutSec 40
                    $json = $resp.Content | ConvertFrom-Json
                    $ok = $true
                } catch {}
            }
            if (-not $ok -or $null -eq $json) {
                if ($page -eq 1) {
                    throw 'Inventory request failed (private inventory or Steam error).'
                }
                break
            }
        }

        # Modern format
        if ($json.descriptions) {
            foreach ($d in @($json.descriptions)) {
                $k = '{0}_{1}' -f $d.classid, $d.instanceid
                $descMap[$k] = $d
            }
        }
        if ($json.assets) {
            foreach ($a in @($json.assets)) {
                [void]$allAssets.Add($a)
            }
        }

        # Legacy format (single page usually)
        if ($json.rgDescriptions -or $json.rgInventory) {
            $converted = Convert-LegacyInventory $json
            if ($converted._descMap) {
                foreach ($k in $converted._descMap.Keys) { $descMap[$k] = $converted._descMap[$k] }
            }
            if ($converted.assets) {
                foreach ($a in @($converted.assets)) { [void]$allAssets.Add($a) }
            }
            break
        }

        $more = $false
        try {
            if ($json.more_items -eq 1 -or $json.more_items -eq $true) { $more = $true }
        } catch {}
        $lastId = $null
        try { if ($json.last_assetid) { $lastId = [string]$json.last_assetid } } catch {}

        if ($more -and -not [string]::IsNullOrWhiteSpace($lastId)) {
            $startAssetId = $lastId
            Write-Status ('  Inventory page {0}: {1} assets so far...' -f $page, $allAssets.Count) 'DarkGray'
            Start-Sleep -Seconds (Get-Random -Minimum 1.2 -Maximum 2.5)
            continue
        }
        break
    }

    return @{
        success        = $true
        assets         = $allAssets.ToArray()
        descriptions   = @($descMap.Values)
        _descMap       = $descMap
        total_inventory_count = $allAssets.Count
    }
}

function Convert-LegacyInventory($legacy) {
    $descriptions = @{}
    $assets = @()
    if ($legacy.rgDescriptions) {
        foreach ($prop in $legacy.rgDescriptions.PSObject.Properties) {
            $d = $prop.Value
            $key = '{0}_{1}' -f $d.classid, $d.instanceid
            $descriptions[$key] = $d
        }
    }
    if ($legacy.rgInventory) {
        foreach ($prop in $legacy.rgInventory.PSObject.Properties) {
            $a = $prop.Value
            $assets += [pscustomobject]@{ classid = $a.classid; instanceid = $a.instanceid; amount = $a.amount }
        }
    }
    return @{ success = $true; descriptions = @($descriptions.Values); assets = $assets; _descMap = $descriptions }
}

function Parse-SteamPriceValue([string]$rawPrice) {
    # Handles ALL Steam market price formats for every currency:
    # example Steam price formats across currencies
    if ([string]::IsNullOrWhiteSpace($rawPrice)) { return $null }

    # Keep digits, separators, apostrophe (sometimes used as thousands sep)
    $s = [string]$rawPrice
    $s = $s -replace '[^\d.,\s'']', ''
    $s = $s.Trim()
    if ([string]::IsNullOrWhiteSpace($s)) { return $null }

    # Normalize spaces/apostrophes as thousands separators -> remove them
    $s = $s -replace '[\s'']', ''

    $hasDot = $s.Contains('.')
    $hasComma = $s.Contains(',')

    if ($hasDot -and $hasComma) {
        # Last separator is the decimal; the other is thousands
        $lastDot = $s.LastIndexOf('.')
        $lastComma = $s.LastIndexOf(',')
        if ($lastComma -gt $lastDot) {
            # European: 1.234,56
            $s = $s.Replace('.', '').Replace(',', '.')
        } else {
            # US with weird comma thousands: 1,234.56
            $s = $s.Replace(',', '')
        }
    }
    elseif ($hasComma -and -not $hasDot) {
        # Only comma: decimal if 1-2 digits after, else thousands
        if ($s -match ',(\d{1,2})$') {
            $s = $s.Replace(',', '.')
        } else {
            $s = $s.Replace(',', '')
        }
    }
    elseif ($hasDot -and -not $hasComma) {
        # Only dot: decimal if 1-2 digits after last dot, else thousands (IDR/VND/CLP style)
        if ($s -match '\.(\d{3})$' -and $s.Split('.').Count -gt 2) {
            # multiple dots -> thousands: 1.000.000
            $s = $s.Replace('.', '')
        }
        elseif ($s -match '\.(\d{3})$' -and $s -notmatch '\.\d{1,2}$') {
            # single group of exactly 3 digits after dot, no shorter decimal -> thousands
            # BUT "0.030" could be decimal; Steam usually uses 2 decimal places for fractional
            # Heuristic: if integer part is short and value looks like price with 3-decimal, keep as decimal
            $parts = $s.Split('.')
            if ($parts.Count -eq 2 -and $parts[1].Length -eq 3 -and $parts[0].Length -ge 2) {
                $s = $s.Replace('.', '')
            }
        }
        # else leave as decimal (0.03, 1.5)
    }

    $val = 0.0
    if (-not [double]::TryParse($s, [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$val)) {
        return $null
    }
    return $val
}

function Format-MarketPrice([string]$rawPrice, [string]$currencyId, [string]$currencyName) {
    if ([string]::IsNullOrWhiteSpace($rawPrice)) { return 'N/A' }
    $val = Parse-SteamPriceValue $rawPrice
    if ($null -eq $val) {
        # Could not parse - still show raw Steam string so user sees something
        return ('{0} ({1})' -f $rawPrice.Trim(), $currencyName)
    }
    $min = $null
    if ($MinListingPrice.ContainsKey([string]$currencyId)) { $min = $MinListingPrice[[string]$currencyId] }
    # Short currency code for display (first word before space/paren)
    $short = $currencyName
    if ($currencyName -match '^([A-Z]{3})\b') { $short = $Matches[1] }
    if ($null -ne $min -and $val -lt $min) {
        return ('{0:N2} {1} (below min ~{2})' -f $val, $short, $min)
    }
    return ('{0:N2} {1}' -f $val, $short)
}

# Session cache: key = "appId|currencyId|hashName" -> price string
$script:MarketPriceCache = @{}

function Invoke-SteamPriceOverview([string]$AppId, [string]$MarketHashName, [int]$CurrencyId) {
    # Real Steam market price for the given wallet currency (no conversion, no long rate-limit waits).
    $headers = @{
        'User-Agent'      = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36'
        'Accept'          = 'application/json, text/javascript, */*; q=0.01'
        'Accept-Language' = 'en-US,en;q=0.9'
        'Referer'         = 'https://steamcommunity.com/market/'
    }
    $q = [uri]::EscapeDataString($MarketHashName)
    $url = 'https://steamcommunity.com/market/priceoverview/?appid={0}&currency={1}&market_hash_name={2}' -f $AppId, $CurrencyId, $q

    for ($attempt = 1; $attempt -le 2; $attempt++) {
        if ($script:StopRequested) { return $null }
        try {
            $resp = Invoke-WebRequest -Uri $url -Headers $headers -UseBasicParsing -TimeoutSec 20
            $j = $resp.Content | ConvertFrom-Json
            if ($null -eq $j) { return $null }
            $median = $null
            $lowest = $null
            try { if ($j.PSObject.Properties.Name -contains 'median_price' -and $j.median_price) { $median = [string]$j.median_price } } catch {}
            try { if ($j.PSObject.Properties.Name -contains 'lowest_price' -and $j.lowest_price) { $lowest = [string]$j.lowest_price } } catch {}
            if (-not [string]::IsNullOrWhiteSpace($median)) { return $median }
            if (-not [string]::IsNullOrWhiteSpace($lowest)) { return $lowest }
            return $null
        } catch {
            $msg = [string]$_.Exception.Message
            if ($msg -match '429|Too Many') {
                # Soft backoff 30-60s then one retry (not multi-minute lock)
                $wait = Get-Random -Minimum 30 -Maximum 61
                Write-Status ('  Steam busy (429). Soft wait {0}s, then retry. [S]=Stop' -f $wait) 'Yellow'
                Start-SleepInterruptible -Seconds $wait
                if ($script:StopRequested) { return $null }
            } elseif ($attempt -eq 1) {
                Start-Sleep -Seconds 3
            }
        }
    }
    return $null
}

function Get-MarketPriceRaw([string]$AppId, [string]$MarketHashName, [int]$CurrencyId) {
    # ONLY real Steam prices for the requested currency - no USD conversion.
    # USD column is fetched separately with CurrencyId=1.
    if ([string]::IsNullOrWhiteSpace($MarketHashName)) { return $null }
    $curKey = [string]$CurrencyId
    $cacheKey = '{0}|{1}|{2}' -f $AppId, $curKey, $MarketHashName
    if ($script:MarketPriceCache.ContainsKey($cacheKey)) {
        return $script:MarketPriceCache[$cacheKey]
    }

    $raw = Invoke-SteamPriceOverview -AppId $AppId -MarketHashName $MarketHashName -CurrencyId $CurrencyId
    if (-not [string]::IsNullOrWhiteSpace($raw)) {
        $script:MarketPriceCache[$cacheKey] = $raw
        return $raw
    }
    return $null
}

function Get-SteamItemCategory($desc) {
    # Returns one of: Card, FoilCard, Booster, Gem, Background, Emoticon, Other
    $type = ''
    if ($desc.type) { $type = [string]$desc.type }
    $name = ''
    if ($desc.market_hash_name) { $name = [string]$desc.market_hash_name }
    elseif ($desc.name) { $name = [string]$desc.name }

    $typeLower = $type.ToLowerInvariant()
    $nameLower = $name.ToLowerInvariant()

    $isFoil = ($typeLower -match 'foil' -or $nameLower -match '\(foil\)')
    $isCard = ($typeLower -match 'trading card' -or $typeLower -match 'foil trading card')
    $isBooster = ($typeLower -match 'booster' -or $nameLower -match 'booster pack')
    $isGem = ($typeLower -match 'gem' -or $nameLower -match '\bgem\b' -or $nameLower -match 'sack of gems')
    $isBg = ($typeLower -match 'profile background' -or $typeLower -eq 'background' -or $typeLower -match 'background')
    $isEmote = ($typeLower -match 'emoticon' -or $typeLower -match 'smiley' -or $typeLower -match 'sticker')

    if ($desc.tags) {
        foreach ($t in $desc.tags) {
            $combined = ''
            try { $combined += [string]$t.category + ' ' } catch {}
            try { $combined += [string]$t.internal_name + ' ' } catch {}
            try { $combined += [string]$t.localized_tag_name + ' ' } catch {}
            $combined = $combined.ToLowerInvariant()
            if ($combined -match 'foil') { $isFoil = $true }
            if ($combined -match 'card') { $isCard = $true }
            if ($combined -match 'booster') { $isBooster = $true }
            if ($combined -match 'gem') { $isGem = $true }
            if ($combined -match 'background') { $isBg = $true }
            if ($combined -match 'emoticon' -or $combined -match 'smiley') { $isEmote = $true }
        }
    }

    if ($isBooster) { return 'Booster' }
    if ($isCard -and $isFoil) { return 'FoilCard' }
    if ($isCard) { return 'Card' }
    if ($isGem) { return 'Gem' }
    if ($isBg) { return 'Background' }
    if ($isEmote) { return 'Emoticon' }
    return 'Other'
}

function Test-SteamFilterMatch([string]$category, [string]$filter) {
    # filter values:
    # All | CardsAll | CardsNoFoil | FoilOnly | Boosters | Gems | Trash | Backgrounds | Emoticons | OtherOnly
    switch ($filter) {
        'All'         { return $true }
        'CardsAll'    { return ($category -eq 'Card' -or $category -eq 'FoilCard' -or $category -eq 'Booster') }
        'CardsNoFoil' { return ($category -eq 'Card') }
        'FoilOnly'    { return ($category -eq 'FoilCard') }
        'Boosters'    { return ($category -eq 'Booster') }
        'Gems'        { return ($category -eq 'Gem') }
        'Trash'       { return ($category -eq 'Background' -or $category -eq 'Emoticon' -or $category -eq 'Other') }
        'Backgrounds' { return ($category -eq 'Background') }
        'Emoticons'   { return ($category -eq 'Emoticon') }
        'OtherOnly'   { return ($category -eq 'Other') }
        default       { return $true }
    }
}

function Do-InventorySnapshot {
    $bot = Get-ActiveBot
    if ($null -eq $bot) {
        Write-Status 'No active bot. Add/switch a bot in menu 7.' 'Yellow'
        return
    }

    $script:MarketPriceCache = @{}

    Write-Status ''
    Write-Status ('=== Inventory Snapshot for {0} ===' -f $bot.Name) 'Cyan'
    Set-ActivityStatus -State 'Inventory snapshot' -Detail ('bot {0}' -f $bot.Name)
    Write-Status 'Only marketable items are priced. Non-marketable items are skipped.' 'DarkGray'
    Write-Status 'If a game has no items (or inventory is private) you will see a notification.' 'DarkGray'
    Write-Status 'Market median can be lower than min listing price - this is normal.' 'DarkGray'
    Write-Status 'Prices: real Steam market price in the currency you select only (1 request per unique item).' 'DarkGray'
    Write-Status ''

    $games = @(
        @{ Id = '753';    Name = 'Steam' }
        @{ Id = '250820';  Name = 'SteamVR' }
        @{ Id = '730';    Name = 'Counter-Strike 2' }
        @{ Id = '570';    Name = 'Dota 2' }
        @{ Id = '440';    Name = 'Team Fortress 2' }
        @{ Id = '583950';  Name = 'Artifact' }
        @{ Id = '252490';  Name = 'Rust' }
        @{ Id = '578080';  Name = 'PUBG: Battlegrounds' }
        @{ Id = '322330';  Name = "Don't Starve Together" }
        @{ Id = '304930';  Name = 'Unturned' }
        @{ Id = '238960';  Name = 'Path of Exile' }
        @{ Id = '274940';  Name = 'Depth' }
        @{ Id = '270880';  Name = 'American Truck Simulator' }
        @{ Id = '227300';  Name = 'Euro Truck Simulator 2' }
        @{ Id = '1203220'; Name = 'Naraka: Bladepoint' }
    )

    Write-Status 'Choose category:' 'White'
    Write-Status '  0. All games below'
    for ($i = 0; $i -lt $games.Count; $i++) {
        Write-Status ('  {0}. {1}' -f ($i + 1), $games[$i].Name)
    }
    Write-Status '  B. Back to main menu' 'DarkGray'
    $sel = Read-Host 'Number (or B to go back)'
    if (Test-IsBack $sel) {
        Write-Status 'Back.' 'Yellow'
        $script:WentBack = $true
        return
    }
    $selected = @()
    if ($sel -eq '0' -or [string]::IsNullOrWhiteSpace($sel)) {
        $selected = $games
    } else {
        $idx = 0
        if ([int]::TryParse($sel, [ref]$idx) -and $idx -ge 1 -and $idx -le $games.Count) {
            $selected = @($games[$idx - 1])
        } else {
            Write-Status 'Invalid. Back.' 'Yellow'
            return
        }
    }

    # Steam (753) filter options
    $steamFilter = 'All'
    $hasSteam = $false
    foreach ($g in $selected) { if ($g.Id -eq '753') { $hasSteam = $true; break } }
    if ($hasSteam) {
        Write-Status ''
        Write-Status 'Steam inventory filter (appid 753):' 'Cyan'
        Write-Status '  0. All items'
        Write-Status '  1. Trading cards (+ foil, booster packs)'
        Write-Status '  2. Trading cards (no foil no booster packs)'
        Write-Status '  3. Foil cards'
        Write-Status '  4. Booster pack'
        Write-Status '  5. Gems'
        Write-Status '  6. Backgrounds, smiles and other trash'
        Write-Status '  7. Profile backgrounds'
        Write-Status '  8. Emoticons'
        Write-Status '  9. Other (not backgrounds and not emoticons)'
        Write-Status '  B. Back to main menu' 'DarkGray'
        $fSel = (Read-Host 'Filter number (or B to go back)').Trim()
        if (Test-IsBack $fSel) {
            Write-Status 'Back.' 'Yellow'
            $script:WentBack = $true
            return
        }
        switch ($fSel) {
            '1' { $steamFilter = 'CardsAll' }
            '2' { $steamFilter = 'CardsNoFoil' }
            '3' { $steamFilter = 'FoilOnly' }
            '4' { $steamFilter = 'Boosters' }
            '5' { $steamFilter = 'Gems' }
            '6' { $steamFilter = 'Trash' }
            '7' { $steamFilter = 'Backgrounds' }
            '8' { $steamFilter = 'Emoticons' }
            '9' { $steamFilter = 'OtherOnly' }
            default { $steamFilter = 'All' }
        }
        Write-Status ('Steam filter set to: {0}' -f $steamFilter) 'Green'
    }

    Write-Status ''
    Write-Status 'Currencies:' 'Cyan'
    $CurrencyNames.GetEnumerator() | ForEach-Object {
        Write-Status ('  {0,2} = {1}' -f $_.Key, $_.Value) 'DarkGray'
    }
    Write-Status '  B. Back to main menu' 'DarkGray'
    $curInput = Read-Host 'Currency ID (default 1 = USD, or B to go back)'
    if (Test-IsBack $curInput) {
        Write-Status 'Back.' 'Yellow'
        $script:WentBack = $true
        return
    }
    $currencyId = 1
    if (-not [string]::IsNullOrWhiteSpace($curInput) -and -not [int]::TryParse($curInput, [ref]$currencyId)) { $currencyId = 1 }
    $currencyKey = [string]$currencyId
    $currencyName = if ($CurrencyNames.Contains($currencyKey)) { $CurrencyNames[$currencyKey] } else { ('Currency{0}' -f $currencyId) }

    $dir = Get-Path 'InventorySnapshotDir'
    if (-not (Test-Path -Path $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }

    # Build filename: category_date  e.g. dota2_20261206, steam_allCards_20261206, steam_20261206
    function Get-SafeFileSlug([string]$s) {
        $s = $s.ToLowerInvariant()
        $s = $s -replace '[^a-z0-9]+', '_'
        $s = $s.Trim('_')
        if ([string]::IsNullOrWhiteSpace($s)) { $s = 'items' }
        if ($s.Length -gt 40) { $s = $s.Substring(0, 40) }
        return $s
    }
    $filterSlugMap = @{
        'All'         = ''
        'CardsAll'    = 'allCards'
        'CardsNoFoil' = 'cards'
        'FoilOnly'    = 'foilCards'
        'Boosters'    = 'boosters'
        'Gems'        = 'gems'
        'Trash'       = 'trash'
        'Backgrounds' = 'backgrounds'
        'Emoticons'   = 'emoticons'
        'OtherOnly'   = 'other'
    }
    $datePart = Get-Date -Format 'yyyyMMdd_HHmmss'
    $nameParts = New-Object System.Collections.Generic.List[string]
    if ($selected.Count -eq 1) {
        [void]$nameParts.Add((Get-SafeFileSlug $selected[0].Name))
        if ($selected[0].Id -eq '753') {
            $fs = $filterSlugMap[$steamFilter]
            if ($fs) { [void]$nameParts.Add($fs) }
        }
    } elseif ($selected.Count -eq $games.Count) {
        [void]$nameParts.Add('all_games')
    } else {
        [void]$nameParts.Add(('games{0}' -f $selected.Count))
    }
    $fileName = ('{0}_{1}.txt' -f ($nameParts -join '_'), $datePart)
    $file = Join-Path $dir $fileName

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add(('Inventory Snapshot - {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
    $lines.Add(('Bot: {0} | SteamID: {1}' -f $bot.Name, $bot.SteamId64))
    $lines.Add(('Currency: {0}' -f $currencyName))
    $lines.Add(('Games: {0}' -f (($selected | ForEach-Object { $_.Name }) -join ', ')))
    if ($hasSteam) {
        $lines.Add(('Steam filter: {0}' -f $steamFilter))
    }
    $lines.Add('Note: only marketable items are shown. One Steam price request per unique item.')
    $lines.Add('')

    $totalUser = 0.0
    $itemCount = 0

    foreach ($g in $selected) {
        if ($script:StopRequested) { break }
        Write-Status ('Loading {0}...' -f $g.Name) 'Cyan'
        try {
            $inv = Get-SteamInventory $bot.SteamId64 $g.Id
            if ($inv.rgInventory -or $inv.rgDescriptions) { $inv = Convert-LegacyInventory $inv }
            if (-not $inv -or -not $inv.success) {
                Write-Status ('  No items or inventory is private for {0}' -f $g.Name) 'Yellow'
                $lines.Add(('--- {0} ---' -f $g.Name))
                $lines.Add('  No items / private inventory')
                $lines.Add('')
                continue
            }

            $descriptions = @{}
            if ($inv._descMap) {
                $descriptions = $inv._descMap
            } else {
                foreach ($d in $inv.descriptions) {
                    $descriptions[('{0}_{1}' -f $d.classid, $d.instanceid)] = $d
                }
            }

            $counted = @{}
            foreach ($a in $inv.assets) {
                $key = '{0}_{1}' -f $a.classid, $a.instanceid
                $amount = 1
                if ($a.amount) { $amount = [int]$a.amount }
                if ($counted.ContainsKey($key)) { $counted[$key] += $amount } else { $counted[$key] = $amount }
            }

            if ($counted.Count -eq 0) {
                Write-Status ('  Inventory empty for {0}' -f $g.Name) 'Yellow'
                $lines.Add(('--- {0} ---' -f $g.Name))
                $lines.Add('  Inventory empty')
                $lines.Add('')
                continue
            }

            # Group by market_hash_name: one price request per unique market item (not per stack instance)
            $byHash = @{}   # name -> @{ Qty = n; Desc = d }
            foreach ($key in $counted.Keys) {
                $d = $descriptions[$key]
                if (-not $d) { continue }
                if ($g.Id -eq '753' -and $steamFilter -ne 'All') {
                    $cat = Get-SteamItemCategory $d
                    if (-not (Test-SteamFilterMatch -category $cat -filter $steamFilter)) { continue }
                }
                if ($d.marketable -eq 0 -or $d.marketable -eq $false) { continue }
                $name = $d.market_hash_name
                if ([string]::IsNullOrWhiteSpace($name)) { $name = $d.name }
                if ([string]::IsNullOrWhiteSpace($name)) { continue }
                $qty = [int]$counted[$key]
                if ($byHash.ContainsKey($name)) {
                    $byHash[$name].Qty += $qty
                } else {
                    $byHash[$name] = @{ Qty = $qty; Name = $name }
                }
            }

            $uniqueNames = @($byHash.Keys)
            $gameMarketableCount = $uniqueNames.Count
            Write-Status ('  Assets: {0} | Unique marketable for pricing: {1}' -f $counted.Count, $gameMarketableCount) 'DarkGray'
            if ($gameMarketableCount -gt 0) {
                $estSec = [int]($gameMarketableCount * 13)
                Write-Status ('  Price: 1 request per unique item (~12-16s). ETA ~{0} min. [S]=Stop' -f [Math]::Max(1, [int]($estSec / 60))) 'Yellow'
            }

            $gameItemCount = 0
            $lines.Add(('--- {0} ---' -f $g.Name))
            $idxPrice = 0

            foreach ($name in ($uniqueNames | Sort-Object)) {
                if ($script:StopRequested) { break }
                Process-Hotkeys
                $idxPrice++
                $qty = [int]$byHash[$name].Qty

                # Exactly ONE Steam market request per unique item (selected currency only)
                Start-SleepInterruptible -Seconds (Get-MarketDelaySeconds)
                if ($script:StopRequested) { break }

                $priceUserRaw = Get-MarketPriceRaw -AppId ([string]$g.Id) -MarketHashName ([string]$name) -CurrencyId ([int]$currencyId)

                $lineUser = Format-MarketPrice $priceUserRaw $currencyKey $currencyName
                $line = '{0}  x{1}  |  {2}' -f $name, $qty, $lineUser
                $lines.Add($line)
                $tag = '[{0}/{1}]' -f $idxPrice, $gameMarketableCount
                if ($lineUser -eq 'N/A') {
                    Write-Status ('  {0} {1}  (no market price)' -f $tag, $line) 'Yellow'
                } else {
                    Write-Status ('  {0} {1}' -f $tag, $line) 'Gray'
                }

                $priceUserVal = Parse-SteamPriceValue $priceUserRaw
                if ($null -ne $priceUserVal) { $totalUser += ([double]$priceUserVal * $qty) }
                $itemCount += $qty
                $gameItemCount += $qty
            }

            if ($gameMarketableCount -eq 0) {
                Write-Status ('  No marketable items found for {0} (or filtered out by Steam filter)' -f $g.Name) 'Yellow'
                $lines.Add('  No marketable items (or filtered out)')
            } else {
                Write-Status ('  Marketable items processed: {0}' -f $gameMarketableCount) 'DarkGray'
            }
            $lines.Add('')
        } catch {
            Write-Status ('  Error {0}: {1}' -f $g.Name, $_.Exception.Message) 'Red'
            $lines.Add(('--- {0} ---' -f $g.Name))
            $lines.Add(('  Error: {0}' -f $_.Exception.Message))
            $lines.Add('')
        }
    }

    $lines.Add('')
    $lines.Add(('TOTAL items: {0}' -f $itemCount))
    $lines.Add(('TOTAL median: {0:N2} {1}' -f $totalUser, $currencyName))
    $lines | Set-Content -Path $file -Encoding UTF8

    Write-Status ''
    Set-ActivityStatus -State 'Idle' -Detail ''
    Write-Status ('Saved: {0}' -f $file) 'Green'
    Write-Status ('TOTAL median: {0:N2} {1}' -f $totalUser, $currencyName) 'Cyan'
}

$script:StatsHttpJob = $null
$script:StatsHttpPort = 6996

function Get-LanIPv4Addresses {
    $ips = New-Object System.Collections.Generic.List[string]
    try {
        $candidates = [System.Net.Dns]::GetHostAddresses([System.Net.Dns]::GetHostName()) |
            Where-Object { $_.AddressFamily -eq 'InterNetwork' } |
            ForEach-Object { $_.IPAddressToString } |
            Where-Object { $_ -notlike '127.*' }
        foreach ($ip in $candidates) { [void]$ips.Add($ip) }
    } catch {}
    try {
        Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object { $_.IPAddress -notlike '127.*' } |
            ForEach-Object {
                if ($ips -notcontains $_.IPAddress) { [void]$ips.Add($_.IPAddress) }
            }
    } catch {}
    return @($ips)
}

function Test-StatsHttpEnabled {
    try {
        $v = $script:Settings.StatsHttpEnabled
        if ($v -is [bool]) { return $v }
        if ($v -eq $true -or [string]$v -eq 'True' -or [string]$v -eq '1') { return $true }
    } catch {}
    return $false
}

function Stop-StatsHttpServer {
    if ($null -ne $script:StatsHttpJob) {
        try { Stop-Job -Job $script:StatsHttpJob -Force -ErrorAction SilentlyContinue } catch {}
        try { Remove-Job -Job $script:StatsHttpJob -Force -ErrorAction SilentlyContinue } catch {}
        $script:StatsHttpJob = $null
    }
    try {
        Get-Job -Name 'ASFStatsHttp' -ErrorAction SilentlyContinue | ForEach-Object {
            try { Stop-Job $_ -Force -ErrorAction SilentlyContinue } catch {}
            try { Remove-Job $_ -Force -ErrorAction SilentlyContinue } catch {}
        }
    } catch {}
}

function Test-StatsHttpServerRunning {
    if ($null -eq $script:StatsHttpJob) { return $false }
    try {
        return ([string]$script:StatsHttpJob.State -eq 'Running')
    } catch {
        return $false
    }
}

function Start-StatsHttpServer {
    # Background job: HTML + status.json + /api/command (remote control queue)
    if (-not (Test-StatsHttpEnabled)) { return $false }

    $port = Get-ConfiguredHttpPort
    $script:StatsHttpPort = $port
    $htmlPath = Get-Path 'HtmlReportFile'
    $statusPath = Get-StatusFilePath
    $cmdDir = Get-RemoteCmdDir

    if (Test-StatsHttpServerRunning) { return $true }
    Stop-StatsHttpServer

    $serverScript = {
        param([string]$HtmlFilePath, [string]$StatusFilePath, [string]$CmdDir, [int]$ListenPort)
        $listener = $null
        try {
            if (-not (Test-Path -LiteralPath $CmdDir)) {
                New-Item -ItemType Directory -Path $CmdDir -Force | Out-Null
            }
            $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Any, $ListenPort)
            $listener.Server.SetSocketOption(
                [System.Net.Sockets.SocketOptionLevel]::Socket,
                [System.Net.Sockets.SocketOptionName]::ReuseAddress,
                $true
            )
            $listener.Start()
            while ($true) {
                try {
                    if (-not $listener.Pending()) {
                        Start-Sleep -Milliseconds 120
                        continue
                    }
                    $client = $listener.AcceptTcpClient()
                    try {
                        $client.ReceiveTimeout = 10000
                        $client.SendTimeout = 15000
                        $stream = $client.GetStream()
                        $ms = New-Object System.IO.MemoryStream
                        $buf = New-Object byte[] 4096
                        Start-Sleep -Milliseconds 30
                        while ($stream.DataAvailable -or $ms.Length -eq 0) {
                            if (-not $stream.DataAvailable -and $ms.Length -gt 0) { break }
                            $read = $stream.Read($buf, 0, $buf.Length)
                            if ($read -le 0) { break }
                            $ms.Write($buf, 0, $read)
                            if ($ms.Length -gt 200000) { break }
                            Start-Sleep -Milliseconds 15
                            if (-not $stream.DataAvailable) { break }
                        }
                        $reqBytes = $ms.ToArray()
                        $reqText = [System.Text.Encoding]::UTF8.GetString($reqBytes)
                        $reqPath = '/'
                        $method = 'GET'
                        if ($reqText -match '^(GET|HEAD|POST)\s+(\S+)') {
                            $method = $Matches[1]
                            $reqPath = $Matches[2]
                        }
                        $pathOnly = $reqPath
                        if ($pathOnly.Contains('?')) { $pathOnly = $pathOnly.Substring(0, $pathOnly.IndexOf('?')) }

                        $status = '200 OK'
                        $contentType = 'text/html; charset=utf-8'
                        $bodyBytes = [byte[]]@()

                        $isStatus = ($pathOnly -match '(?i)/status\.json$|(?i)^/status/?$')
                        $isApi = ($pathOnly -match '(?i)/api/command')
                        $isApiResult = ($pathOnly -match '(?i)/api/result')

                        if ($isApi -and $method -eq 'GET') {
                            $contentType = 'application/json; charset=utf-8'
                            $status = '405 Method Not Allowed'
                            $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes('{"ok":false,"error":"Use POST for commands"}')
                        }
                        elseif ($isApi -and $method -eq 'POST') {

                            $contentType = 'application/json; charset=utf-8'
                            $action = ''
                            $arg = ''
                            # Query string
                            if ($reqPath -match '[?&]action=([^&]+)') {
                                $action = [System.Uri]::UnescapeDataString($Matches[1])
                            }
                            if ($reqPath -match '[?&]arg=([^&]+)') {
                                $arg = [System.Uri]::UnescapeDataString($Matches[1])
                            }
                            # Body JSON
                            $bodyText = ''
                            if ($reqText.Contains("`r`n`r`n")) {
                                $bodyText = $reqText.Substring($reqText.IndexOf("`r`n`r`n") + 4)
                            } elseif ($reqText.Contains("`n`n")) {
                                $bodyText = $reqText.Substring($reqText.IndexOf("`n`n") + 2)
                            }
                            if (-not [string]::IsNullOrWhiteSpace($bodyText)) {
                                try {
                                    $j = $bodyText.Trim() | ConvertFrom-Json
                                    if ($j.action) { $action = [string]$j.action }
                                    if ($j.arg) { $arg = [string]$j.arg }
                                } catch {}
                            }
                            $action = (($action + '').Trim().ToLowerInvariant())
                            # Strip anything that is not a simple action token
                            if ($action -notmatch '^[a-z_]{1,32}$') { $action = '' }
                            if ($null -eq $arg) { $arg = '' }
                            $arg = [string]$arg
                            if ($arg.Length -gt 2000) { $arg = $arg.Substring(0, 2000) }
                            # Allow only safe characters in arg (no quotes, $, `, paths tricks)
                            $argSafe = New-Object System.Text.StringBuilder
                            foreach ($ch in $arg.ToCharArray()) {
                                $o = [int][char]$ch
                                if ( ($ch -ge '0' -and $ch -le '9') -or
                                     ($ch -ge 'A' -and $ch -le 'Z') -or
                                     ($ch -ge 'a' -and $ch -le 'z') -or
                                     $ch -eq ',' -or $ch -eq ';' -or $ch -eq ' ' -or $ch -eq '|' -or
                                     $ch -eq '.' -or $ch -eq '_' -or $ch -eq '-' ) {
                                    [void]$argSafe.Append($ch)
                                }
                            }
                            $arg = $argSafe.ToString()
                            $allowed = @(
                                'pause','resume','stop','refresh','set_bot',
                                'scan','unlock_incomplete','unlock_all','farm_library',
                                'unlock_appids','farm_appids'
                            )
                            if ([string]::IsNullOrWhiteSpace($action) -or ($action -notin $allowed)) {
                                $status = '400 Bad Request'
                                $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes(('{"ok":false,"error":"invalid action"}'))
                            } else {
                                $id = [guid]::NewGuid().ToString('N')
                                $cmdObj = @{
                                    id      = $id
                                    action  = $action
                                    arg     = $arg
                                    created = (Get-Date).ToUniversalTime().ToString('o')
                                }
                                $cmdPath = Join-Path $CmdDir ($id + '.cmd.json')
                                [System.IO.File]::WriteAllText($cmdPath, ($cmdObj | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding $false))
                                $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes(('{"ok":true,"id":"' + $id + '","action":"' + $action + '"}'))
                            }
                        }
                        elseif ($isApiResult) {
                            $contentType = 'application/json; charset=utf-8'
                            $id = ''
                            if ($reqPath -match '[?&]id=([^&]+)') {
                                $id = [System.Uri]::UnescapeDataString($Matches[1])
                            }
                            $resultPath = Join-Path $CmdDir ($id + '.cmd.json.result.json')
                            if ($id -and (Test-Path -LiteralPath $resultPath)) {
                                $bodyBytes = [System.IO.File]::ReadAllBytes($resultPath)
                            } else {
                                $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes('{"status":"pending"}')
                            }
                        }
                        elseif ($isStatus) {
                            $contentType = 'application/json; charset=utf-8'
                            if (Test-Path -LiteralPath $StatusFilePath) {
                                $bodyBytes = [System.IO.File]::ReadAllBytes($StatusFilePath)
                            } else {
                                $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes('{"state":"Idle","text":"Idle - no active task","detail":"","bot":"","mode":"","updated":""}')
                            }
                        }
                        else {
                            if (Test-Path -LiteralPath $HtmlFilePath) {
                                $bodyBytes = [System.IO.File]::ReadAllBytes($HtmlFilePath)
                            } else {
                                $msg = '<!DOCTYPE html><html><body style="font-family:sans-serif;background:#111;color:#eee"><h1>Report not generated yet</h1><p>Open menu <b>H</b> in the script first.</p></body></html>'
                                $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes($msg)
                                $status = '404 Not Found'
                            }
                        }

                        $header = "HTTP/1.1 $status`r`nContent-Type: $contentType`r`nContent-Length: $($bodyBytes.Length)`r`nConnection: close`r`nAccess-Control-Allow-Origin: *`r`nAccess-Control-Allow-Methods: GET, POST, OPTIONS`r`nAccess-Control-Allow-Headers: Content-Type`r`nCache-Control: no-cache`r`n`r`n"
                        $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
                        $stream.Write($headerBytes, 0, $headerBytes.Length)
                        if ($bodyBytes.Length -gt 0) {
                            $stream.Write($bodyBytes, 0, $bodyBytes.Length)
                        }
                        $stream.Flush()
                    } finally {
                        try { $client.Close() } catch {}
                    }
                } catch {
                    Start-Sleep -Milliseconds 40
                }
            }
        } catch {
            # bind failed
        } finally {
            try { if ($null -ne $listener) { $listener.Stop() } } catch {}
        }
    }

    try {
        $script:StatsHttpJob = Start-Job -Name 'ASFStatsHttp' -ScriptBlock $serverScript -ArgumentList $htmlPath, $statusPath, $cmdDir, $port
        Start-Sleep -Milliseconds 700
        if (-not (Test-StatsHttpServerRunning)) {
            Write-Status ('LAN stats server failed to start on port {0}.' -f $port) 'Red'
            Write-Status ('Port may be in use. Close other apps using {0}, then retry.' -f $port) 'Yellow'
            Stop-StatsHttpServer
            return $false
        }
        return $true
    } catch {
        Write-Status ('Could not start stats HTTP server: {0}' -f $_.Exception.Message) 'Yellow'
        Stop-StatsHttpServer
        return $false
    }
}

function Get-StatsHttpUrls {
    $port = 6996
    try { $port = [int]$script:StatsHttpPort } catch {}
    try { if ($script:Settings.StatsHttpPort) { $port = [int]$script:Settings.StatsHttpPort } } catch {}
    $list = New-Object System.Collections.Generic.List[string]
    [void]$list.Add(('http://127.0.0.1:{0}/' -f $port))
    [void]$list.Add(('http://localhost:{0}/' -f $port))
    foreach ($ip in (Get-LanIPv4Addresses)) {
        [void]$list.Add(('http://{0}:{1}/' -f $ip, $port))
    }
    return @($list | Select-Object -Unique)
}

function Show-StatsHttpMenu {
    while ($true) {
        $state = if (Test-StatsHttpEnabled) { 'ON' } else { 'OFF' }
        $running = if (Test-StatsHttpServerRunning) { 'listening' } else { 'not listening' }
        Write-Status ''
        $port = Get-ConfiguredHttpPort
        Write-Status ('=== LAN stats server (port {0}) ===' -f $port) 'Yellow'
        Write-Status ('Setting: {0}  |  Process: {1}' -f $state, $running) 'DarkGray'
        Write-Status '  1. Enable' 'Green'
        Write-Status '  2. Disable' 'Yellow'
        Write-Status '  3. Change port' 'Cyan'
        Write-Status '  B. Back' 'DarkGray'
        $c = (Read-Host 'Choice').Trim()
        if (Test-IsBack $c) { $script:WentBack = $true; return }
        if ($c -eq '1') {
            $script:Settings.StatsHttpEnabled = $true
            Save-Config
            Write-Status 'LAN stats server: ENABLED (saved in config).' 'Green'
            $ok = Start-StatsHttpServer
            if ($ok) {
                Write-Status 'Server is listening:' 'Green'
                foreach ($u in (Get-StatsHttpUrls)) {
                    Write-Status ('  {0}' -f $u) 'Cyan'
                }
                Write-Status '  (same Wi-Fi/LAN devices can open the non-localhost URL while this script runs)' 'DarkGray'
            } else {
                Write-Status 'Could not bind the port now. Try menu H, or change port (option 3).' 'Yellow'
            }
            continue
        }
        if ($c -eq '2') {
            $script:Settings.StatsHttpEnabled = $false
            Save-Config
            Stop-StatsHttpServer
            Write-Status 'LAN stats server: DISABLED. Port closed. HTML file still works locally.' 'Yellow'
            continue
        }
        if ($c -eq '3') {
            $cur = Get-ConfiguredHttpPort
            Write-Status ('Current port: {0}' -f $cur) 'DarkGray'
            Write-Status 'Enter new port (1-65535). Recommended: 1024-65535. Type B to cancel.' 'DarkGray'
            $raw = (Read-Host 'New port').Trim()
            if (Test-IsBack $raw) { continue }
            $newPort = 0
            if (-not [int]::TryParse($raw, [ref]$newPort) -or $newPort -lt 1 -or $newPort -gt 65535) {
                Write-Status 'Invalid port. Must be a number from 1 to 65535.' 'Red'
                continue
            }
            if ($newPort -lt 1024) {
                Write-Status 'Warning: ports below 1024 may need admin rights and often fail.' 'Yellow'
            }
            if ($newPort -eq $cur) {
                Write-Status 'Port unchanged.' 'DarkGray'
                continue
            }
            # Always stop listener before changing port (safe even if disabled)
            $wasEnabled = Test-StatsHttpEnabled
            $wasRunning = Test-StatsHttpServerRunning
            if ($wasRunning) {
                Write-Status 'Stopping server on old port...' 'DarkGray'
                Stop-StatsHttpServer
                Start-Sleep -Milliseconds 400
            }
            $script:Settings.StatsHttpPort = $newPort
            $script:StatsHttpPort = $newPort
            Save-Config
            Write-Status ('Port saved: {0}' -f $newPort) 'Green'
            if ($wasEnabled) {
                Write-Status 'LAN is enabled - starting server on the new port...' 'Cyan'
                $ok = Start-StatsHttpServer
                if ($ok) {
                    Write-Status ('Server listening on port {0}.' -f $newPort) 'Green'
                } else {
                    Write-Status 'Could not bind the new port. Try menu K -> Enable again.' 'Yellow'
                }
            } else {
                Write-Status 'LAN is currently OFF. Enable it (option 1) when you need the server.' 'DarkGray'
            }
            continue
        }
        Write-Status 'Invalid choice.' 'Red'
    }
}

function Generate-HtmlReport {
    param([switch]$Quiet)
    # Builds asf_manager_stats.html from cache, fail counts, logs, incomplete lists
    # -Quiet: no console URL spam (used by background refresh during long tasks)
    $path = Get-Path 'HtmlReportFile'
    $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $httpEnabled = Test-StatsHttpEnabled
    # Do not start LAN server or print URLs from report generation.
    # URLs are shown only when user enables LAN in menu K.
    $httpUrls = @()
    if ($httpEnabled -and -not $Quiet) {
        # Keep server alive if already configured; never dump URL list here
        $null = Start-StatsHttpServer
        $httpUrls = @(Get-StatsHttpUrls)
    } elseif ($httpEnabled -and $Quiet) {
        # Background refresh: rewrite HTML file only (LAN job already serves the path)
        $httpUrls = @()
    }
    $primaryLan = ($httpUrls | Where-Object { $_ -notmatch '127\.0\.0\.1' } | Select-Object -First 1)
    if (-not $primaryLan -and $httpUrls.Count -gt 0) { $primaryLan = $httpUrls[0] }
    if (-not $primaryLan) { $primaryLan = '#' }

    $bots = @()
    Ensure-BotStorage
    for ($i = 0; $i -lt $script:Bots.Count; $i++) {
        $b = $script:Bots[$i]
        if ($null -eq $b -or [string]::IsNullOrWhiteSpace([string]$b.Name)) { continue }
        $bots += $b
    }

    $ssList = Load-IdList (Get-Path 'ServerSideFile')
    $blList = Load-IdList (Get-Path 'BlacklistFile')

    # Aggregate cache by SteamID64
    $perBot = @{}
    foreach ($b in $bots) {
        $perBot[[string]$b.SteamId64] = @{
            Name = [string]$b.Name
            SteamId64 = [string]$b.SteamId64
            Total = 0; Complete = 0; Incomplete = 0; Unknown = 0; Unlocked = 0
            UnlockableLeft = 0
        }
    }

    $unlockedRows = New-Object System.Collections.Generic.List[string]
    $unlockedByBot = @{}
    $incompleteRows = New-Object System.Collections.Generic.List[string]
    $incompleteByBot = @{}
    $failByBot = @{}

    foreach ($key in @($script:Cache.games.Keys)) {
        $parts = $key -split ':', 2
        if ($parts.Count -lt 2) { continue }
        $sid = $parts[0]
        $appid = $parts[1]
        $e = $script:Cache.games[$key]
        if (-not $perBot.ContainsKey($sid)) {
            $perBot[$sid] = @{ Name = $sid; SteamId64 = $sid; Total = 0; Complete = 0; Incomplete = 0; Unknown = 0; Unlocked = 0; UnlockableLeft = 0 }
        }
        $perBot[$sid].Total++
        $st = $null
        $ach = $null
        try { if ($null -ne $e.schemaTotal) { $st = [int]$e.schemaTotal } } catch {}
        try { if ($null -ne $e.achieved) { $ach = [int]$e.achieved } } catch {}
        $status = 'unknown'
        $ssTag = '{0}|{1}' -f $sid, $appid
        $isServerSide = ($ssTag -in $ssList) -or ($appid -in $ssList)
        $isBlack = ($appid -in $blList)
        if ($null -ne $st -and $st -gt 0) {
            if ($null -ne $ach -and $ach -ge $st) { $status = 'complete'; $perBot[$sid].Complete++ }
            elseif ($null -ne $ach -and $ach -lt $st) {
                $status = 'incomplete'
                $perBot[$sid].Incomplete++
            }
            else { $status = 'unknown'; $perBot[$sid].Unknown++ }
        } else {
            $perBot[$sid].Unknown++
        }
        if ($e.lastUnlock) {
            $perBot[$sid].Unlocked++
            $bn = [string]$perBot[$sid].Name
            $row = ('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}/{4}</td></tr>' -f $appid, $e.lastUnlock, $status, $ach, $st)
            $unlockedRows.Add($row)
            if (-not $unlockedByBot.ContainsKey($bn)) {
                $unlockedByBot[$bn] = New-Object System.Collections.Generic.List[string]
            }
            [void]$unlockedByBot[$bn].Add($row)
        }
        if ($status -eq 'incomplete') {
            $row = ('<tr><td>{0}</td><td>{1}/{2}</td><td>{3}</td></tr>' -f $appid, $ach, $st, $e.lastCheck)
            $incompleteRows.Add($row)
            $bn = [string]$perBot[$sid].Name
            if (-not $incompleteByBot.ContainsKey($bn)) {
                $incompleteByBot[$bn] = New-Object System.Collections.Generic.List[string]
            }
            [void]$incompleteByBot[$bn].Add($row)
        }
    }

    # Fail counts
    $failRows = New-Object System.Collections.Generic.List[string]
    foreach ($fk in @($script:FailCounts.Keys)) {
        $cnt = [int]$script:FailCounts[$fk]
        if ($cnt -le 0) { continue }
        $fp = $fk -split ':', 2
        $sidF = $fp[0]
        $appF = $(if ($fp.Count -gt 1) { $fp[1] } else { '' })
        $bnF = $sidF
        if ($perBot.ContainsKey($sidF)) { $bnF = [string]$perBot[$sidF].Name }
        $row = ('<tr><td>{0}</td><td>{1}</td></tr>' -f $appF, $cnt)
        $failRows.Add(('<tr><td>{0}</td><td>{1}</td><td>{2}</td></tr>' -f $bnF, $appF, $cnt))
        if (-not $failByBot.ContainsKey($bnF)) {
            $failByBot[$bnF] = New-Object System.Collections.Generic.List[string]
        }
        [void]$failByBot[$bnF].Add($row)
    }

    # Recent log (group by bot for spoilers)
    $logRows = New-Object System.Collections.Generic.List[string]
    $logByBot = @{}
    $logPath = Get-Path 'LogFile'
    if (Test-Path $logPath) {
        $lines = Get-Content $logPath -Encoding UTF8 -ErrorAction SilentlyContinue
        if ($lines.Count -gt 1) {
            $tail = $lines | Select-Object -Last 200
            foreach ($ln in $tail) {
                if ($ln -match '^timestamp') { continue }
                $cols = $ln -split ',', 6
                if ($cols.Count -ge 5) {
                    $bn = [string]$cols[1]
                    if ([string]::IsNullOrWhiteSpace($bn)) { $bn = 'unknown' }
                    $row = ('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td><td>{4}</td></tr>' -f `
                        $cols[0], $cols[2], $cols[3], $cols[4], ($cols[5] -replace '"', ''))
                    $logRows.Add($row)
                    if (-not $logByBot.ContainsKey($bn)) {
                        $logByBot[$bn] = New-Object System.Collections.Generic.List[string]
                    }
                    [void]$logByBot[$bn].Add($row)
                }
            }
        }
    }

    # Incomplete files (spoiler per bot)
    $incSection = New-Object System.Collections.Generic.List[string]
    foreach ($b in $bots) {
        $incPath = Join-Path $scriptDir ('incomplete_{0}.txt' -f $b.Name)
        $ids = Load-IdList $incPath
        $safeBn = ([string]$b.Name) -replace '[<>&"]', ''
        $preview = (($ids | Select-Object -First 80) -join ', ')
        if ($ids.Count -eq 0) {
            $incSection.Add(('<details class="spoiler"><summary><b>{0}</b> - 0 AppIDs</summary><p class="muted">Empty</p></details>' -f $safeBn))
        } else {
            $incSection.Add(('<details class="spoiler"><summary><b>{0}</b> - {1} AppIDs</summary><p class="muted" style="word-break:break-all">{2}</p></details>' -f $safeBn, $ids.Count, $preview))
        }
    }

    # Can unlock now = remaining achievements for games that Unlock incomplete would process:
    # incomplete_{bot}.txt minus blacklist minus server-side, using cache progress (schemaTotal - achieved).
    foreach ($b in $bots) {
        $sid = [string]$b.SteamId64
        if (-not $perBot.ContainsKey($sid)) { continue }
        $perBot[$sid].UnlockableLeft = 0
        $incPath = Join-Path $scriptDir ('incomplete_{0}.txt' -f $b.Name)
        $ids = Load-IdList $incPath
        foreach ($appid in $ids) {
            if ($appid -in $blList) { continue }
            $ssTag = '{0}|{1}' -f $sid, $appid
            if (($ssTag -in $ssList) -or ($appid -in $ssList)) { continue }
            $ck = Get-CacheKey $sid $appid
            if (-not $script:Cache.games.ContainsKey($ck)) { continue }
            $e = $script:Cache.games[$ck]
            $st = $null
            $ach = $null
            try { if ($null -ne $e.schemaTotal) { $st = [int]$e.schemaTotal } } catch {}
            try { if ($null -ne $e.achieved) { $ach = [int]$e.achieved } } catch {}
            # Only count when player progress is known (achieved not null). Never invent 0/N.
            if ($null -eq $st -or $st -le 0) { continue }
            if ($null -eq $ach) { continue }
            if ($ach -lt 0) { $ach = 0 }
            if ($ach -gt $st) { $ach = $st }
            $left = $st - $ach
            if ($left -gt 0) {
                $perBot[$sid].UnlockableLeft += $left
            }
        }
    }

    $botCards = New-Object System.Collections.Generic.List[string]
    foreach ($sid in $perBot.Keys) {
        $p = $perBot[$sid]
        $safeName = ([string]$p.Name) -replace '[<>&"]', ''
        $card = '<div class="card"><h3>{0}</h3><p class="muted">SteamID64: {1}</p><ul>' -f $safeName, $p.SteamId64
        $card += ('<li>Games in cache: <b>{0}</b></li>' -f $p.Total)
        $card += ('<li>100% complete: <b class="ok">{0}</b></li>' -f $p.Complete)
        $card += ('<li>Incomplete games: <b class="warn">{0}</b></li>' -f $p.Incomplete)
        $ul = 0
        try { $ul = [int]$p.UnlockableLeft } catch { $ul = 0 }
        $card += ('<li>Can unlock now: <b class="warn">{0}</b></li>' -f $ul)
        $card += ('<li>Unknown / no schema: <b>{0}</b></li>' -f $p.Unknown)
        $card += ('<li>Recorded unlocks: <b class="ok">{0}</b></li>' -f $p.Unlocked)
        $card += '</ul></div>'
        [void]$botCards.Add($card)
    }
    if ($botCards.Count -eq 0) {
        [void]$botCards.Add('<p class="muted">No bots / cache empty. Run Scan library first.</p>')
    }

    function Build-BotSpoilers($map, [string]$emptyText, [string]$countLabel, [string]$tableHeader, [int]$maxRows = 500) {
        $list = New-Object System.Collections.Generic.List[string]
        if ($null -eq $map -or $map.Count -eq 0) {
            [void]$list.Add(('<p class="muted">{0}</p>' -f $emptyText))
            return $list
        }
        foreach ($bn in ($map.Keys | Sort-Object)) {
            $rows = $map[$bn]
            $safeBn = ([string]$bn) -replace '[<>&"]', ''
            $cnt = 0
            try { $cnt = @($rows).Count } catch { $cnt = 0 }
            $block = '<details class="spoiler"><summary><b>{0}</b> - {1} {2}</summary>' -f $safeBn, $cnt, $countLabel
            $block += $tableHeader
            $block += (($rows | Select-Object -First $maxRows) -join "`n")
            if ($tableHeader -match '<table') { $block += '</table>' }
            $block += '</details>'
            [void]$list.Add($block)
        }
        return $list
    }

    $incompleteSpoilers = Build-BotSpoilers $incompleteByBot 'None' 'incomplete game(s)' '<table><tr><th>AppID</th><th>Progress</th><th>Last check</th></tr>'
    $unlockedSpoilers = Build-BotSpoilers $unlockedByBot 'No unlocks recorded yet' 'unlock(s)' '<table><tr><th>AppID</th><th>When (UTC)</th><th>Status</th><th>Progress</th></tr>'
    $failSpoilers = Build-BotSpoilers $failByBot 'None' 'fail entr(y/ies)' '<table><tr><th>AppID</th><th>Fails</th></tr>'
    $logSpoilers = Build-BotSpoilers $logByBot 'No log yet' 'log row(s)' '<table><tr><th>Time</th><th>AppID</th><th>Action</th><th>OK</th><th>Message</th></tr>' 120

    # Server-side tags: SteamID64|AppID -> spoiler per bot
    $ssByBot = @{}
    foreach ($tag in @($ssList)) {
        $s = [string]$tag
        if ([string]::IsNullOrWhiteSpace($s)) { continue }
        $parts = $s -split '\|', 2
        $sidSs = $parts[0]
        $appSs = $(if ($parts.Count -gt 1) { $parts[1] } else { $s })
        $bnSs = $sidSs
        if ($perBot.ContainsKey($sidSs)) { $bnSs = [string]$perBot[$sidSs].Name }
        $row = ('<tr><td>{0}</td><td class="muted">{1}</td></tr>' -f $appSs, $s)
        if (-not $ssByBot.ContainsKey($bnSs)) {
            $ssByBot[$bnSs] = New-Object System.Collections.Generic.List[string]
        }
        [void]$ssByBot[$bnSs].Add($row)
    }
    $ssSpoilers = Build-BotSpoilers $ssByBot 'None' 'problem game(s)' '<table><tr><th>AppID</th><th>Tag</th></tr>'

    # Blacklist is global (not per-bot) — still wrap in one spoiler so long lists collapse
    $blSpoiler = ''
    if ($blList.Count -eq 0) {
        $blSpoiler = '<p class="muted">None</p>'
    } else {
        $tags = ($blList | ForEach-Object { "<span class='tag'>$_</span>" }) -join ' '
        $blSpoiler = ('<details class="spoiler"><summary><b>Global blacklist</b> - {0} AppID(s)</summary><p>{1}</p></details>' -f $blList.Count, $tags)
    }

    # Live activity text for offline snapshot
    Save-StatusJson
    $activityText = 'Idle - no active task'
    try {
        if (-not [string]::IsNullOrWhiteSpace([string]$script:ActivityState) -and [string]$script:ActivityState -ne 'Idle') {
            $activityText = [string]$script:ActivityState
            if (-not [string]::IsNullOrWhiteSpace([string]$script:ActivityDetail)) {
                $activityText = '{0}: {1}' -f $script:ActivityState, $script:ActivityDetail
            }
        } elseif (Test-Path (Get-StatusFilePath)) {
            $sj = Get-Content -Path (Get-StatusFilePath) -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($sj.text) { $activityText = [string]$sj.text }
        }
    } catch {}
    $activityTextSafe = ($activityText -replace '[<>&"]', '')
    $activeBotName = ''
    try { $activeBotName = [string](Get-ActiveBotName) } catch { $activeBotName = '-' }
    if ([string]::IsNullOrWhiteSpace($activeBotName)) { $activeBotName = '-' }
    $activeBotSafe = ($activeBotName -replace '[<>&"]', '')
    $botOptions = New-Object System.Collections.Generic.List[string]
    foreach ($b in $bots) {
        $bn = ([string]$b.Name) -replace '[<>&"]', ''
        $sel = ''
        if ($bn -eq $activeBotSafe) { $sel = ' selected' }
        [void]$botOptions.Add(('<option value="{0}"{1}>{0}</option>' -f $bn, $sel))
    }
    $botOptionsHtml = ($botOptions -join '')
    $remoteEnabled = $httpEnabled

    $html = @"

<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1"/>
<meta http-equiv="refresh" content="120"/>
<title>ASF Manager Stats</title>
<style>
  :root { --bg:#0f1419; --card:#1a2332; --text:#e7ecf3; --muted:#8b9bb4; --ok:#3dd68c; --warn:#f5a524; --bad:#f76c6c; --line:#2a3548; }
  body { margin:0; font-family:Segoe UI,system-ui,sans-serif; background:var(--bg); color:var(--text); }
  header { padding:24px 28px; border-bottom:1px solid var(--line); position:relative; }
  .header-row { display:flex; align-items:flex-start; justify-content:space-between; gap:16px; }
  h1 { margin:0 0 6px; font-size:22px; }
  .gh-box { text-align:right; }
  .gh { color:var(--muted); text-decoration:none; font-size:12px; white-space:nowrap; opacity:0.75; display:block; }
  .gh:hover { opacity:1; text-decoration:underline; }
  .gh-lan { margin-top:4px; }
  .muted { color:var(--muted); }
  main { padding:20px 28px 48px; max-width:1100px; margin:0 auto; }
  h2 { margin:28px 0 12px; font-size:18px; border-bottom:1px solid var(--line); padding-bottom:6px; }
  .grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(240px,1fr)); gap:14px; }
  .card { background:var(--card); border:1px solid var(--line); border-radius:12px; padding:14px 16px; }
  .card h3 { margin:0 0 8px; font-size:16px; }
  .card ul { margin:0; padding-left:18px; line-height:1.6; }
  .ok { color:var(--ok); } .warn { color:var(--warn); } .bad { color:var(--bad); }
  table { width:100%; border-collapse:collapse; font-size:13px; }
  th,td { text-align:left; padding:8px 10px; border-bottom:1px solid var(--line); }
  th { color:var(--muted); font-weight:600; }
  .tag { display:inline-block; background:var(--card); border:1px solid var(--line); border-radius:999px; padding:4px 10px; margin:4px 6px 0 0; font-size:12px; }
  .spoiler { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:10px 12px; margin:10px 0; }
  .active-bot-line { margin-top:10px; color:var(--ok); font-size:13px; }
  .active-bot-line b { color:var(--ok); }
  .spoiler summary { cursor:pointer; user-select:none; }
  .spoiler table { margin-top:10px; }
  footer { padding:16px 28px 32px; color:var(--muted); font-size:12px; }
  .ctrl { background:var(--card); border:1px solid var(--line); border-radius:12px; padding:16px 18px; margin:18px 0 8px; }
  .ctrl h2 { margin:0 0 8px; border:none; padding:0; font-size:16px; }
  .ctrl-section { margin-top:14px; padding-top:12px; border-top:1px solid var(--line); }
  .ctrl-section:first-of-type { border-top:none; padding-top:0; }
  .ctrl-title { font-size:13px; font-weight:600; color:#c5d0e0; margin-bottom:8px; }
  .ctrl .row { display:flex; flex-wrap:wrap; gap:8px; margin:6px 0; align-items:center; }
  .ctrl .field { margin:8px 0; max-width:520px; }
  .ctrl .field label { display:block; font-size:12px; color:var(--muted); margin-bottom:4px; }
  .ctrl .hint { font-size:11px; color:var(--muted); margin-top:4px; }
  .ctrl-input {
    width:100%; max-width:520px; box-sizing:border-box;
    background:#121a24; color:var(--text); border:1px solid var(--line);
    border-radius:8px; padding:9px 12px; font-size:13px;
  }
  select.ctrl-input { width:auto; min-width:180px; max-width:280px; cursor:pointer; }
  .ctrl button {
    background:#121a24; color:var(--text); border:1px solid var(--line);
    border-radius:8px; padding:8px 12px; font-size:13px; cursor:pointer;
  }
  .ctrl button:hover { border-color:#3d8bfd; }
  .ctrl button.danger { border-color:var(--bad); color:#ffb4b4; }
  .ctrl button.ok { border-color:var(--ok); color:#b6f5d0; }
  .ctrl .note { color:var(--muted); font-size:12px; line-height:1.45; margin:4px 0; }
  .cmd-out {
    margin-top:12px; padding:10px 12px; border-radius:8px;
    background:#121a24; border:1px solid var(--line);
    font-size:12px; color:#b8c4d6; min-height:1.2em;
  }
</style>
</head>
<body>
<header>
  <div class="header-row">
    <div>
      <h1>ASF Achievements + Play Manager - Stats</h1>
      <div class="muted">Generated: $now</div>
    </div>
    <div class="gh-box">
      <a class="gh" href="https://github.com/HongHu6996/ASFSteamAchievementsUnlocker" target="_blank" rel="noopener noreferrer">GitHub</a>
$(if ($httpEnabled -and $primaryLan -ne '#') { "      <a class=`"gh gh-lan`" href=`"$primaryLan`" target=`"_blank`" rel=`"noopener noreferrer`">LAN stats :{0}</a>`n" -f (Get-ConfiguredHttpPort) } else { "      <span class=`"gh gh-lan`">LAN server off</span>`n" })    </div>
  </div>
  <div style="margin-top:10px">
    <span class="tag">Bots: $($bots.Count)</span>
    <span class="tag">Cache games: $($script:Cache.games.Count)</span>
    <span class="tag">Blacklist: $($blList.Count)</span>
    <span class="tag">Server-side: $($ssList.Count)</span>
    <span class="tag">Fail keys: $($script:FailCounts.Count)</span>
    <span id="activityTag" class="tag">Active: $activityTextSafe</span>
  </div>
  <div class="active-bot-line">Active bot: <b id="activeBotName">$activeBotSafe</b></div>
</header>
<script>
(function(){
  var tag = document.getElementById('activityTag');
  var botEl = document.getElementById('activeBotName');
  if (!tag) return;
  function apply(text, idle, bot) {
    tag.textContent = 'Active: ' + (text || 'Idle - no active task');
    tag.className = 'tag';
    if (botEl && bot) botEl.textContent = bot;
  }
  window.pollActivity = function() {
    fetch('status.json?ts=' + Date.now(), { cache: 'no-store' })
      .then(function(r){ return r.ok ? r.json() : null; })
      .then(function(j){
        if (!j) return;
        var text = j.text || j.state || 'Idle - no active task';
        var idle = !j.state || j.state === 'Idle' || (!j.mode && j.state === 'Idle');
        if (j.state && j.state !== 'Idle') idle = false;
        apply(text, idle, j.bot || '');
      })
      .catch(function(){});
  };
  window.pollActivity();
  setInterval(window.pollActivity, 2000);
})();
</script>
<main>
  <div class="ctrl" id="remotePanel">
    <h2>Remote control</h2>
    <p class="note">Requires LAN stats server ON and this page opened via http://IP:port (not as a file). Trusted networks only.</p>

    <div class="ctrl-section">
      <div class="ctrl-title">During any task</div>
      <div class="row">
        <button type="button" class="danger" data-cmd="pause">Pause</button>
        <button type="button" class="ok" data-cmd="resume">Resume</button>
        <button type="button" class="danger" data-cmd="stop">Stop</button>
        <button type="button" data-cmd="refresh">Refresh report</button>
      </div>
    </div>

    <div class="ctrl-section">
      <div class="ctrl-title">Active bot</div>
      <div class="row">
        <select id="botSelect" class="ctrl-input">$botOptionsHtml</select>
        <button type="button" id="btnSetBot">Set active bot</button>
      </div>
    </div>

    <div class="ctrl-section">
      <div class="ctrl-title">Library and achievements (idle only)</div>
      <div class="row">
        <button type="button" data-cmd="scan">Scan library</button>
        <button type="button" data-cmd="unlock_incomplete">Unlock incomplete</button>
        <button type="button" data-cmd="unlock_all">Unlock ALL</button>
      </div>
      <div class="field">
        <label for="appIds">AppIDs (comma-separated)</label>
        <input id="appIds" class="ctrl-input" type="text" placeholder="730, 570, 440" autocomplete="off" spellcheck="false"/>
      </div>
      <div class="row">
        <button type="button" data-cmd="unlock_appids">Unlock these AppIDs</button>
      </div>
    </div>

    <div class="ctrl-section">
      <div class="ctrl-title">Playtime farm (idle only)</div>
      <div class="field">
        <label for="farmSeconds">Duration (seconds per session/chunk)</label>
        <input id="farmSeconds" class="ctrl-input" type="text" inputmode="numeric" placeholder="300" autocomplete="off" spellcheck="false"/>
        <div class="hint">Empty = default from script settings. Used only by Farm buttons below.</div>
      </div>
      <div class="row">
        <button type="button" data-cmd="farm_library">Farm ALL library</button>
        <button type="button" data-cmd="farm_appids">Farm AppIDs above</button>
      </div>
    </div>

    <div id="cmdOut" class="cmd-out">Ready.</div>
  </div>
  <script>
  (function(){
    var out = document.getElementById('cmdOut');
    function setOut(msg) { if (out) out.textContent = msg; }

    function sendCmd(action, arg) {
      var allowed = {
        pause:1, resume:1, stop:1, refresh:1, set_bot:1,
        scan:1, unlock_incomplete:1, unlock_all:1, farm_library:1,
        unlock_appids:1, farm_appids:1
      };
      if (!allowed[action]) { setOut('Blocked: unknown action'); return; }

      arg = (arg == null ? '' : String(arg)).slice(0, 2000);
      arg = arg.replace(/[^0-9A-Za-z.,;|_ -]/g, '');

      // Per-action validation (wrong fields never leak into other commands)
      if (action === 'farm_library') {
        arg = (document.getElementById('farmSeconds').value || '').trim();
        arg = arg.replace(/[^0-9]/g, '');
        if (arg && !/^\d{1,7}$/.test(arg)) {
          setOut('Farm duration must be a number, or leave empty.');
          return;
        }
      }
      if (action === 'unlock_appids') {
        arg = (document.getElementById('appIds').value || '').trim();
        if (!/\d/.test(arg)) { setOut('Enter at least one numeric AppID.'); return; }
      }
      if (action === 'farm_appids') {
        var ids = (document.getElementById('appIds').value || '').trim();
        var sec = (document.getElementById('farmSeconds').value || '').trim().replace(/[^0-9]/g, '');
        if (!/\d/.test(ids)) { setOut('Enter at least one numeric AppID.'); return; }
        arg = ids.replace(/[^0-9,\s;]/g, '');
        if (sec && /^\d{1,7}$/.test(sec)) arg = arg + '|' + sec;
      }
      if (action === 'scan' || action === 'unlock_incomplete' || action === 'unlock_all' ||
          action === 'pause' || action === 'resume' || action === 'stop' || action === 'refresh') {
        arg = '';
      }
      if (action === 'set_bot') {
        arg = (document.getElementById('botSelect').value || '').trim();
        if (!arg) { setOut('Select a bot first.'); return; }
      }

      setOut('Sending: ' + action + (arg ? (' (' + arg + ')') : '') + ' ...');

      fetch('api/command', {
        method: 'POST',
        cache: 'no-store',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: action, arg: arg || '' })
      })
      .then(function(r){ return r.json().then(function(j){ return { okHttp: r.ok, j: j }; }); })
      .then(function(x){
        var j = x.j;
        if (!j || !j.ok) {
          setOut('Error: ' + (j && j.error ? j.error : 'request failed'));
          return;
        }
        setOut('OK: queued "' + j.action + '". Idle menu required for start tasks; Pause/Resume/Stop work anytime.');
        try { if (window.pollActivity) window.pollActivity(); } catch(e) {}
        var n = 0;
        var timer = setInterval(function(){
          n++;
          fetch('api/result?id=' + encodeURIComponent(j.id), { cache: 'no-store' })
            .then(function(r){ return r.json(); })
            .then(function(res){
              if (res && res.status && res.status !== 'pending') {
                setOut((res.status + '').toUpperCase() + ': ' + (res.message || ''));
                clearInterval(timer);
                try { if (window.pollActivity) window.pollActivity(); } catch(e) {}
              }
            }).catch(function(){});
          if (n > 30) clearInterval(timer);
        }, 400);
      })
      .catch(function(){
        setOut('Remote control needs LAN HTTP (open http://IP:port — not a local file).');
      });
    }

    // Bind buttons by data-cmd (no inline handlers — avoids wrong-arg mistakes)
    document.querySelectorAll('#remotePanel [data-cmd]').forEach(function(btn){
      btn.addEventListener('click', function(ev){
        ev.preventDefault();
        ev.stopPropagation();
        sendCmd(btn.getAttribute('data-cmd'));
      });
    });
    var btnBot = document.getElementById('btnSetBot');
    if (btnBot) btnBot.addEventListener('click', function(ev){
      ev.preventDefault();
      sendCmd('set_bot');
    });
  })();
  </script>

  <h2>Bots overview</h2>
  <div class="grid">
    $($botCards -join "`n")
  </div>

  <h2>Incomplete (from cache)</h2>
  <p class="muted">Expand a bot to view its incomplete list.</p>
  $($incompleteSpoilers -join "`n")

  <h2>Incomplete lists (files)</h2>
  $($incSection -join "`n")

  <h2>Recent unlocks (cache lastUnlock)</h2>
  <p class="muted">Expand a bot to view its recent unlocks.</p>
  $($unlockedSpoilers -join "`n")

  <h2>Fail counts</h2>
  <p class="muted">Expand a bot to view fail counts.</p>
  $($failSpoilers -join "`n")

  <h2>Server-side / problem list</h2>
  <p class="muted">Expand a bot to view problem AppIDs.</p>
  $($ssSpoilers -join "`n")

  <h2>Blacklist</h2>
  $blSpoiler

  <h2>CSV log (last rows)</h2>
  <p class="muted">Expand a bot to view recent log rows.</p>
  $($logSpoilers -join "`n")
</main>
<footer>Local report from achievement_cache.json, fail_counts.json, unlock_log.csv, incomplete_*.txt</footer>
</body>
</html>
"@

        try {
        [System.IO.File]::WriteAllText($path, $html, (New-Object System.Text.UTF8Encoding $false))
        if (-not $Quiet) {
            Write-Status ('HTML stats saved: {0}' -f $path) 'Green'
        }
        return $path
    } catch {
        Write-Status ('Failed to write HTML report: {0}' -f $_.Exception.Message) 'Red'
        return $null
    }
}

function Manage-Blacklist {
    $path = Get-Path 'BlacklistFile'
    while ($true) {
        $list = Load-IdList $path
        Write-Status ''
        Write-Status '=== Blacklist (global AppIDs) ===' 'Cyan'
        if ($list.Count -eq 0) {
            Write-Status '  (empty)' 'DarkGray'
        } else {
            for ($i = 0; $i -lt $list.Count; $i++) {
                Write-Status ('  {0}. {1}' -f ($i + 1), $list[$i])
            }
        }
        Write-Status '1. Add   2. Remove   B. Back'
        $c = Read-Host 'Choice'
        if (Test-IsBack $c) { $script:WentBack = $true; return }
        if ($c -eq '1') {
            $id = Read-Host 'AppID to add (B to go back)'
            if (Test-IsBack $id) { $script:WentBack = $true; return }
            if ($id -match '^\d+$') {
                $list += $id
                Save-IdList $path $list
                Write-Status 'Added' 'Green'
            }
        } elseif ($c -eq '2') {
            $id = Read-Host 'AppID to remove (B to go back)'
            if (Test-IsBack $id) { return }
            if ($id -match '^\d+$') {
                Save-IdList $path @($list | Where-Object { $_ -ne $id })
                Write-Status 'Removed' 'Green'
            }
        }
    }
}

function Show-ServerSide {
    $path = Get-Path 'ServerSideFile'
    $list = Load-IdList $path
    Write-Status ''
    Write-Status '=== Server-side / problem list ===' 'Cyan'
    Write-Status 'Format: SteamID64|AppID' 'DarkGray'
    if ($list.Count -eq 0) {
        Write-Status '  (empty)' 'Yellow'
    } else {
        $list | ForEach-Object { Write-Status ('  {0}' -f $_) }
    }
}

# ===================== MAIN =====================
Load-Config
Ensure-BotsConfigured
Load-Cache
Load-FailCounts
Clear-RemoteCmdDir
Set-ActivityStatus -State 'Idle' -Detail ''
if (Test-StatsHttpEnabled) {
    Write-Status ('LAN stats server is ON - starting port {0}...' -f (Get-ConfiguredHttpPort)) 'DarkYellow'
    $null = Start-StatsHttpServer
    if (Test-StatsHttpServerRunning) {
        Write-Status ('  Listening on port {0}.' -f (Get-ConfiguredHttpPort)) 'DarkGray'
    } else {
        Write-Status ('  Could not bind port {0}. Use menu K to retry or change port.' -f (Get-ConfiguredHttpPort)) 'Yellow'
    }
}

try {
    $null = Invoke-WebRequest -Uri (Get-AsfUrl 'ASF') -UseBasicParsing -TimeoutSec 10
    Write-Status 'ASF connection OK' 'Green'
} catch {
    Write-Status 'WARNING: Cannot reach ASF. Start ASF + enable IPC.' 'Red'
}

while ($true) {
    $script:StopRequested = $false
    $script:Paused = $false
    $script:WentBack = $false

    Clear-Host
    Write-Status '========================================================' 'Cyan'
    Write-Status '     ASF Achievements + Play Manager v1.4' 'Cyan'
    Write-Status '     github.com/HongHu6996/ASFSteamAchievementsUnlocker' 'DarkGray'
    Write-Status '========================================================' 'Cyan'
    Write-Status ('Active bot: {0}' -f (Get-ActiveBotName)) 'Green'
    Write-Status ('All bots ({0}): {1}' -f (Get-BotCount), ((Get-BotNames) -join ', ')) 'DarkGray'
    Write-Status ''
    Write-Status '  1. Scan library' 'White'
    Write-Status '  2. Unlock incomplete achievements' 'Green'
    Write-Status '  3. Unlock by AppIDs (one or many)' 'Green'
    Write-Status '  4. Unlock ALL games with achievements' 'Green'
    Write-Status ''
    Write-Status '  5. Play / farm selected AppIDs' 'Magenta'
    Write-Host '  6. Farm ' -NoNewline -ForegroundColor Magenta
    Write-Host 'ALL' -NoNewline -ForegroundColor Yellow
    Write-Host ' library in safe chunks' -ForegroundColor Magenta
    Write-Status ''
    Write-Status '  7. Inventory snapshot' 'Yellow'
    Write-Status ''
    Write-Status '  8. Manage bots (add / delete / edit / switch active)' 'Cyan'
    Write-Status '  9. Manage blacklist' 'Cyan'
    Write-Status '  S. Show server-side problem list' 'Cyan'
    Write-Status '  H. Generate / refresh HTML stats report' 'Yellow'
    $lanState = if (Test-StatsHttpEnabled) { 'ON' } else { 'OFF' }
    Write-Status ('  K. LAN stats server  [{0}]' -f $lanState) 'DarkYellow'
    Write-Status ''
    Write-Status '  0. Exit' 'DarkGray'
    Write-Status ''
    Write-Host 'Hotkeys during tasks: [P] Pause  [R] Resume  [S] Stop' -ForegroundColor Red
    Write-Status 'Tip: type B to return to previous menu.' 'DarkGray'
    Write-Status ''

    try { Process-RemoteCommands -AllowStartTasks } catch {}
    $choice = $null
    if ($script:RemoteMenuChoice) {
        $choice = [string]$script:RemoteMenuChoice
        $script:RemoteMenuChoice = $null
        $names = @{ '1'='Scan library'; '2'='Unlock incomplete'; '3'='Unlock by AppIDs'; '4'='Unlock ALL'; '5'='Farm AppIDs'; '6'='Farm ALL library' }
        $nm = $names[$choice]
        if (-not $nm) { $nm = 'unknown' }
        Write-Status ('Remote command -> menu {0} ({1})' -f $choice, $nm) 'Cyan'
    } else {
        # Non-blocking-ish wait: poll remote every 0.4s while waiting for keyboard line
        Write-Host 'Select function: ' -NoNewline
        $buf = ''
        while ($true) {
            try { Process-RemoteCommands -AllowStartTasks } catch {}
            if ($script:RemoteMenuChoice) {
                $choice = [string]$script:RemoteMenuChoice
                $script:RemoteMenuChoice = $null
                Write-Host ''
                $names = @{ '1'='Scan library'; '2'='Unlock incomplete'; '3'='Unlock by AppIDs'; '4'='Unlock ALL'; '5'='Farm AppIDs'; '6'='Farm ALL library' }
                $nm = $names[$choice]
                if (-not $nm) { $nm = 'unknown' }
                Write-Status ('Remote command -> menu {0} ({1})' -f $choice, $nm) 'Cyan'
                break
            }
            while ([Console]::KeyAvailable) {
                $k = [Console]::ReadKey($true)
                if ($k.Key -eq 'Enter') {
                    Write-Host ''
                    $choice = $buf
                    break
                }
                if ($k.Key -eq 'Backspace') {
                    if ($buf.Length -gt 0) {
                        $buf = $buf.Substring(0, $buf.Length - 1)
                        Write-Host "`b `b" -NoNewline
                    }
                    continue
                }
                $ch = $k.KeyChar
                if ($null -ne $ch -and [int][char]$ch -ge 32) {
                    $buf += $ch
                    Write-Host $ch -NoNewline
                }
            }
            if ($null -ne $choice) { break }
            Start-Sleep -Milliseconds 400
        }
        if ($null -eq $choice) { $choice = $buf }
    }

    try {
        switch ($choice) {
            '1' {
                $bot = Get-ActiveBot
                if ($null -eq $bot) { Write-Status 'No active bot. Use menu 8.' 'Red'; Start-Sleep -Seconds 1; continue }
                $null = Scan-LibraryForBot $bot
                Pause-AfterAction
            }
            '2' {
                $bot = Get-ActiveBot
                if ($null -eq $bot) { Write-Status 'No active bot. Use menu 8.' 'Red'; Start-Sleep -Seconds 1; continue }
                $incPath = Join-Path $scriptDir ('incomplete_{0}.txt' -f $bot.Name)
                $targets = Load-IdList $incPath
                if ($targets.Count -eq 0) {
                    Write-Status 'No incomplete list. Scanning first...' 'Yellow'
                    $targets = Scan-LibraryForBot $bot
                }
                $withPlay = $false
                $sec = $script:Settings.DefaultPlaySeconds
                if ($script:RemoteAutoConfirm) {
                    $script:RemoteAutoConfirm = $false
                    $withPlay = $false
                } else {
                    $play = Read-Host 'Short-launch before unlock? (Y/N, default N, B=back)'
                    if (Test-IsBack $play) { $script:WentBack = $true; continue }
                    $withPlay = $play -match '^[Yy]'
                    if ($withPlay) {
                        $in = Read-Host ('Play seconds (default {0}, B=back)' -f $sec)
                        if (Test-IsBack $in) { $script:WentBack = $true; continue }
                        if ($in -match '^\d+$') { $sec = [int]$in }
                    }
                }
                Do-UnlockForBot -bot $bot -targets $targets -withPlay $withPlay -playSeconds $sec
                Pause-AfterAction
            }
            '3' {
                # Unlock by AppIDs via ASFAchievementManager: aset <bot> <appid> *
                # One appid per aset call; multiple IDs = loop (single & multi)
                $bot = Get-ActiveBot
                if ($null -eq $bot) { Write-Status 'No active bot. Use menu 8.' 'Red'; Start-Sleep -Seconds 1; continue }
                Write-Status 'Enter AppID(s) to unlock achievements for (comma-separated for several):' 'Cyan'
                Write-Status 'Uses ASFAchievementManager: aset <bot> <appid> *' 'DarkGray'
                Write-Status 'Type B to go back.' 'DarkGray'
                if ($script:RemoteMenuArgs) {
                    $raw = [string]$script:RemoteMenuArgs
                    $script:RemoteMenuArgs = $null
                    Write-Status ('Remote AppIDs: {0}' -f $raw) 'Cyan'
                } else {
                    $raw = Read-Host 'AppIDs'
                }
                if (Test-IsBack $raw) {
                    $script:WentBack = $true
                    continue
                }
                if ([string]::IsNullOrWhiteSpace($raw)) {
                    Write-Status 'Empty input.' 'Yellow'
                    Start-Sleep -Seconds 1
                    continue
                }
                $targets = @($raw.Split(@(',', ';', ' '), [System.StringSplitOptions]::RemoveEmptyEntries) |
                    ForEach-Object { $_.Trim() } |
                    Where-Object { $_ -match '^\d+$' } |
                    Select-Object -Unique)
                if ($targets.Count -eq 0) {
                    Write-Status 'No valid AppIDs.' 'Red'
                    Pause-AfterAction
                    continue
                }
                Write-Status ('Will unlock achievements for {0} AppID(s) on {1}: {2}' -f $targets.Count, $bot.Name, ($targets -join ', ')) 'Green'
                $withPlay = $false
                $sec = $script:Settings.DefaultPlaySeconds
                if ($script:RemoteAutoConfirm) {
                    $script:RemoteAutoConfirm = $false
                    $withPlay = $false
                } else {
                    $play = Read-Host 'Short-launch before unlock? (Y/N, default N, B=back)'
                    if (Test-IsBack $play) { $script:WentBack = $true; continue }
                    $withPlay = $play -match '^[Yy]'
                    if ($withPlay) {
                        $in = Read-Host ('Play seconds (default {0}, B=back)' -f $sec)
                        if (Test-IsBack $in) { $script:WentBack = $true; continue }
                        if ($in -match '^\d+$') { $sec = [int]$in }
                    }
                }
                Do-UnlockForBot -bot $bot -targets $targets -withPlay $withPlay -playSeconds $sec
                Pause-AfterAction
            }
            '4' {
                $bot = Get-ActiveBot
                if ($null -eq $bot) { Write-Status 'No active bot. Use menu 8.' 'Red'; Start-Sleep -Seconds 1; continue }
                Write-Status ('Building full achievements list for {0}...' -f $bot.Name) 'Cyan'
                try {
                    $all = @(Get-OwnedAppIds $bot.ApiKey $bot.SteamId64)
                } catch {
                    Write-Status ('Failed to load library: {0}' -f $_.Exception.Message) 'Red'
                    Pause-AfterAction
                    continue
                }
                $blacklist = Load-IdList (Get-Path 'BlacklistFile')
                $serverside = Load-IdList (Get-Path 'ServerSideFile')
                $targets = @()
                $i = 0
                foreach ($a in $all) {
                    $i++
                    if ($i % 50 -eq 0) { Write-Status ('  {0} / {1}' -f $i, $all.Count) 'DarkGray' }
                    if ($a -in $blacklist) { continue }
                    $ssTag = '{0}|{1}' -f $bot.SteamId64, $a
                    if ($ssTag -in $serverside) { continue }
                    $st = Get-GameStatus $bot $a
                    if ($st.Has) { $targets += $a }
                }
                Write-Status ('Found {0} games with achievements' -f $targets.Count) 'Green'
                if ($targets.Count -eq 0) {
                    Write-Status 'Nothing to unlock.' 'Yellow'
                    Pause-AfterAction
                    continue
                }
                $withPlay = $false
                $sec = $script:Settings.DefaultPlaySeconds
                if ($script:RemoteAutoConfirm) {
                    $script:RemoteAutoConfirm = $false
                    $withPlay = $false
                } else {
                    $play = Read-Host 'Short-launch before unlock? (Y/N, default N, B=back)'
                    if (Test-IsBack $play) { $script:WentBack = $true; continue }
                    $withPlay = $play -match '^[Yy]'
                    if ($withPlay) {
                        $in = Read-Host ('Play seconds (default {0}, B=back)' -f $sec)
                        if (Test-IsBack $in) { $script:WentBack = $true; continue }
                        if ($in -match '^\d+$') { $sec = [int]$in }
                    }
                }
                Do-UnlockForBot -bot $bot -targets $targets -withPlay $withPlay -playSeconds $sec
                Pause-AfterAction
            }
            '5' {
                Write-Status 'Enter AppIDs separated by comma (example: 730,570,440):' 'Cyan'
                Write-Status 'Type B to go back.' 'DarkGray'
                if ($script:RemoteMenuArgs) {
                    $raw = [string]$script:RemoteMenuArgs
                    $script:RemoteMenuArgs = $null
                    Write-Status ('Remote AppIDs: {0}' -f $raw) 'Cyan'
                } else {
                    $raw = Read-Host 'AppIDs'
                }
                if (Test-IsBack $raw) {
                    $script:WentBack = $true
                    continue
                }
                if ([string]::IsNullOrWhiteSpace($raw)) {
                    Write-Status 'Empty input.' 'Yellow'
                    Start-Sleep -Seconds 1
                    continue
                }
                $targets = @($raw.Split(@(',', ';', ' '), [System.StringSplitOptions]::RemoveEmptyEntries) |
                    ForEach-Object { $_.Trim() } |
                    Where-Object { $_ -match '^\d+$' } |
                    Select-Object -Unique)
                if ($targets.Count -eq 0) {
                    Write-Status 'No valid AppIDs found.' 'Red'
                    Pause-AfterAction
                    continue
                }
                Write-Status ('Parsed {0} AppID(s): {1}' -f $targets.Count, ($targets -join ', ')) 'Green'

                $bot = Get-ActiveBot
                if ($null -eq $bot) { Write-Status 'No active bot. Use menu 8.' 'Red'; Start-Sleep -Seconds 1; continue }
                Write-Status ('Using active bot: {0}' -f $bot.Name) 'Green'

                $sec = [int]$script:Settings.DefaultPlaySeconds
                if ($script:RemoteAutoConfirm) {
                    $script:RemoteAutoConfirm = $false
                    if ($null -ne $script:RemoteFarmSeconds -and [int]$script:RemoteFarmSeconds -gt 0) {
                        $sec = [Math]::Max([int]$script:Settings.MinSafePlaySeconds, [int]$script:RemoteFarmSeconds)
                        $script:RemoteFarmSeconds = $null
                    }
                    Write-Status ('Remote: farm duration {0}s' -f $sec) 'Cyan'
                } else {
                    Write-Status 'Duration seconds (60=1min, 300=5min, 1800=30min, 7200=2h)' 'DarkGray'
                    $in = Read-Host ('Seconds (default {0}, B=back)' -f $script:Settings.DefaultPlaySeconds)
                    if (Test-IsBack $in) { $script:WentBack = $true; continue }
                    if ($in -match '^\d+$') {
                        $sec = [Math]::Max([int]$script:Settings.MinSafePlaySeconds, [int]$in)
                    }
                }

                $farmBots = New-Object System.Collections.ArrayList
                [void]$farmBots.Add($bot)
                Do-PlayFarmForBots -Targets $targets -PlaySeconds $sec -Chunked 0 -Bots $farmBots
                Pause-AfterAction
            }
            '6' {
                $bot = Get-ActiveBot
                if ($null -eq $bot) { Write-Status 'No active bot. Use menu 8.' 'Red'; Start-Sleep -Seconds 1; continue }
                Write-Status ('Loading library for {0}...' -f $bot.Name) 'Cyan'
                try {
                    $all = @(Get-OwnedAppIds $bot.ApiKey $bot.SteamId64)
                } catch {
                    Write-Status ('Failed to load library: {0}' -f $_.Exception.Message) 'Red'
                    Pause-AfterAction
                    continue
                }
                $blacklist = Load-IdList (Get-Path 'BlacklistFile')
                $targets = @($all | Where-Object { $_ -notin $blacklist })
                if ($targets.Count -eq 0) {
                    Write-Status 'Library is empty (or everything is blacklisted).' 'Yellow'
                    Pause-AfterAction
                    continue
                }
                Write-Status ('Library of {0}: {1} games' -f $bot.Name, $targets.Count) 'Magenta'
                $sec = [int]$script:Settings.DefaultPlaySeconds
                if ($script:RemoteAutoConfirm) {
                    $script:RemoteAutoConfirm = $false
                    if ($null -ne $script:RemoteFarmSeconds -and [int]$script:RemoteFarmSeconds -gt 0) {
                        $sec = [Math]::Max([int]$script:Settings.MinSafePlaySeconds, [int]$script:RemoteFarmSeconds)
                        $script:RemoteFarmSeconds = $null
                    }
                    Write-Status ('Remote: farm duration {0}s per chunk' -f $sec) 'Cyan'
                } else {
                    Write-Status 'Duration seconds per chunk (60=1min, 300=5min, 1800=30min)' 'DarkGray'
                    $in = Read-Host ('Seconds (default {0}, B=back)' -f $script:Settings.DefaultPlaySeconds)
                    if (Test-IsBack $in) { $script:WentBack = $true; continue }
                    if ($in -match '^\d+$') {
                        $sec = [Math]::Max([int]$script:Settings.MinSafePlaySeconds, [int]$in)
                    }
                }

                $farmBots = New-Object System.Collections.ArrayList
                [void]$farmBots.Add($bot)
                Do-PlayFarmForBots -Targets $targets -PlaySeconds $sec -Chunked 1 -Bots $farmBots
                Pause-AfterAction
            }
            '7' {
                Do-InventorySnapshot
                Pause-AfterAction
            }
            '8' {
                Manage-Bots
                Ensure-BotsConfigured
            }
            '9' { Manage-Blacklist }
            'S' {
                Show-ServerSide
                Pause-AfterAction
            }
            's' {
                Show-ServerSide
                Pause-AfterAction
            }
            'H' {
                $p = Generate-HtmlReport
                if ($p) {
                    Write-Status ('Local file: {0}' -f $p) 'Cyan'
                }
                Pause-AfterAction
            }
            'h' {
                $p = Generate-HtmlReport
                if ($p) {
                    Write-Status ('Local file: {0}' -f $p) 'Cyan'
                }
                Pause-AfterAction
            }
            'K' {
                Show-StatsHttpMenu
                Pause-AfterAction
            }
            'k' {
                Show-StatsHttpMenu
                Pause-AfterAction
            }
            '0' {
                Stop-AllPlaying
                Stop-StatsHttpServer
                Write-Status 'Bye!' 'Cyan'
                exit 0
            }
            default {
                Write-Status 'Unknown choice.' 'Red'
                Start-Sleep -Seconds 1
            }
        }
    } catch {
        Write-Status ('Error: {0}' -f $_.Exception.Message) 'Red'
        Stop-AllPlaying
        Pause-AfterAction
    }
}
