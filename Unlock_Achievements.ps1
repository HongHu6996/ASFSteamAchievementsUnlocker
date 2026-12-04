#Requires -Version 5
# ASF Steam Achievements + Play Manager
# GitHub: https://github.com/HongHu6996/ASFSteamAchievementsUnlocker
# Save this file as UTF-8

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

try {
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
} catch {}

# ===================== DEFAULT SETTINGS =====================
$DefaultSettings = @{
    BotNames               = ''                    # Example: MyBot   or  Bot1,Bot2,Bot3
    ASFBaseUrl             = 'http://localhost:1242/Api'
    IpcPassword            = ''
    SteamApiKey            = ''
    SteamId64              = ''

    # Delays
    MinDelaySeconds        = 2.8
    MaxDelaySeconds        = 4.2
    AfterPlayDelaySeconds  = 16
    MaxConcurrentPlay      = 6
    LibraryFarmBatchSize   = 6
    LibraryFarmChunkPause  = 90

    DefaultPlaySeconds     = 8
    MinSafePlaySeconds     = 5

    AutoResumeBot          = $true
    OfflineWaitSeconds     = 60
    FailuresBeforeServerSide = 3

    SteamApiDelaySeconds   = 1.3
    MarketDelaySeconds     = 3.5

    # Files
    ConfigFile             = 'asf_manager_config.json'
    CacheFile              = 'achievement_cache.json'
    ProgressFile           = 'progress.json'
    BlacklistFile          = 'blacklist.txt'
    ServerSideFile         = 'server_side.txt'
    IncompleteListFile     = 'incomplete_games.txt'
    LogFile                = 'unlock_log.csv'
    FailCountFile          = 'fail_counts.json'
    StatusHtmlFile         = 'status.html'
    InventorySnapshotDir   = 'inventory_snapshots'
}
# ===========================================================

$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$ConfigPath = Join-Path $scriptDir $DefaultSettings.ConfigFile

$script:Settings          = $null
$script:BotList           = @()
$script:Paused            = $false
$script:StopRequested     = $false
$script:CurrentlyPlaying  = @()
$script:SessionSuccess    = 0
$script:SessionFailed     = 0
$script:SessionUnlocks    = 0
$script:TotalTargets      = 0
$script:CurrentIndex      = 0
$script:ProcessStartTime  = $null
$script:PausedTime        = [TimeSpan]::Zero
$script:PauseStarted      = $null
$script:WorkSeconds       = 0.0
$script:ProcessedCount    = 0
$script:Cache             = @{ version = 9; games = @{} }
$script:FailCounts        = @{}
$script:LastSteamCall     = [DateTime]::MinValue
$script:CsvWriter         = $null

# Full Steam currency list (string keys)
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

function Write-Status([string]$Msg, [string]$Color = 'Gray') {
    Write-Host $Msg -ForegroundColor $Color
}

function Get-Path($name) {
    return (Join-Path $scriptDir $script:Settings.$name)
}

function Load-Config {
    if (Test-Path $ConfigPath) {
        try {
            $cfg = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $script:Settings = @{}
            foreach ($k in $DefaultSettings.Keys) {
                if ($cfg.PSObject.Properties.Name -contains $k) {
                    $script:Settings[$k] = $cfg.$k
                } else {
                    $script:Settings[$k] = $DefaultSettings[$k]
                }
            }
            return
        } catch {}
    }
    $script:Settings = $DefaultSettings.Clone()
}

function Save-Config {
    try {
        $json = $script:Settings | ConvertTo-Json -Depth 5
        [System.IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding $false))
    } catch {
        Write-Status "Could not save config." 'Yellow'
    }
}

function Test-SteamApiKey([string]$key) {
    if ([string]::IsNullOrWhiteSpace($key) -or $key.Length -lt 20) { return $false }
    try {
        $url = "https://api.steampowered.com/ISteamUser/GetPlayerSummaries/v2/?key=$key&steamids=76561197960435530"
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 12
        $j = $r.Content | ConvertFrom-Json
        return ($null -ne $j.response)
    } catch { return $false }
}

function Test-SteamId64([string]$id) {
    return ($id -match '^7656119\d{10}$')
}

function Ensure-Credentials {
    Write-Status ""
    Write-Status "=== Checking required settings ===" 'Cyan'

    $needSave = $false

    while ([string]::IsNullOrWhiteSpace($script:Settings.BotNames)) {
        Write-Status "Bot name(s) required. Example: MyBot   or  Bot1,Bot2,Bot3" 'Yellow'
        Write-Status "All listed bots will receive play/aset commands." 'DarkGray'
        $script:Settings.BotNames = Read-Host "Enter ASF bot name(s)"
        $needSave = $true
    }
    $script:BotList = @($script:Settings.BotNames -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })

    while (-not (Test-SteamId64 $script:Settings.SteamId64)) {
        Write-Status "SteamID64 required (17 digits, starts with 7656119...)" 'Yellow'
        Write-Status "Used for library scan, achievements check and inventory." 'DarkGray'
        $script:Settings.SteamId64 = Read-Host "Enter SteamID64"
        if (-not (Test-SteamId64 $script:Settings.SteamId64)) {
            Write-Status "Invalid SteamID64 format. Try again." 'Red'
        }
        $needSave = $true
    }

    while (-not (Test-SteamApiKey $script:Settings.SteamApiKey)) {
        Write-Status "Steam Web API Key required." 'Yellow'
        Write-Status "Get it here: https://steamcommunity.com/dev/apikey" 'DarkGray'
        $script:Settings.SteamApiKey = Read-Host "Enter Steam API Key"
        if (-not (Test-SteamApiKey $script:Settings.SteamApiKey)) {
            Write-Status "API Key appears invalid or Steam is not responding. Try again." 'Red'
        }
        $needSave = $true
    }

    if ($needSave) {
        Save-Config
        Write-Status "Settings saved to $($DefaultSettings.ConfigFile)" 'Green'
    } else {
        Write-Status "Credentials OK" 'Green'
    }
}

function Get-AsfUrl([string]$Path) {
    $base = $script:Settings.ASFBaseUrl.TrimEnd('/')
    $url = "$base/$Path"
    if (-not [string]::IsNullOrWhiteSpace($script:Settings.IpcPassword)) {
        $sep = if ($url.Contains('?')) { '&' } else { '?' }
        $url += "${sep}password=" + [uri]::EscapeDataString($script:Settings.IpcPassword)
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

function Stop-AllPlaying {
    if ($script:CurrentlyPlaying.Count -eq 0 -and $script:BotList.Count -eq 0) { return }
    Write-Status "Stopping running games on all bots..." 'Yellow'
    foreach ($bot in $script:BotList) {
        try { $null = Invoke-AsfCommand "play $bot 0" } catch {}
    }
    $script:CurrentlyPlaying = @()
}

function Ensure-BotOnline([string]$BotName) {
    try {
        $url = Get-AsfUrl ("Bot/" + $BotName)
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
        Write-Status "Bot $BotName offline, trying resume..." 'Yellow'
        $null = Invoke-AsfCommand "resume $BotName"
        Start-Sleep -Seconds 6
        return $true
    }
    return $false
}

function Wait-SteamApi {
    $need = [TimeSpan]::FromSeconds($script:Settings.SteamApiDelaySeconds)
    $elapsed = [DateTime]::UtcNow - $script:LastSteamCall
    if ($elapsed -lt $need) { Start-Sleep -Seconds ($need - $elapsed).TotalSeconds }
    $script:LastSteamCall = [DateTime]::UtcNow
}

function Get-OwnedAppIds {
    Wait-SteamApi
    $url = "https://api.steampowered.com/IPlayerService/GetOwnedGames/v0001/?key=$($script:Settings.SteamApiKey)&steamid=$($script:Settings.SteamId64)&include_appinfo=0&include_played_free_games=1&skip_unvetted_apps=0&format=json"
    $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 60
    $json = $r.Content | ConvertFrom-Json
    $list = @()
    if ($json.response.games) {
        foreach ($g in $json.response.games) { $list += [string]$g.appid }
    }
    return $list
}

function Get-SchemaCount([string]$AppId) {
    Wait-SteamApi
    try {
        $url = "https://api.steampowered.com/ISteamUserStats/GetSchemaForGame/v2/?key=$($script:Settings.SteamApiKey)&appid=$AppId"
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20
        $json = $r.Content | ConvertFrom-Json
        if ($json.game.availableGameStats.achievements) {
            return @($json.game.availableGameStats.achievements).Count
        }
        return 0
    } catch { return -1 }
}

function Get-PlayerAchieved([string]$AppId) {
    Wait-SteamApi
    try {
        $url = "https://api.steampowered.com/ISteamUserStats/GetPlayerAchievements/v1/?key=$($script:Settings.SteamApiKey)&steamid=$($script:Settings.SteamId64)&appid=$AppId"
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20
        $json = $r.Content | ConvertFrom-Json
        if (-not $json.playerstats.success) { return @{ Ok = $false; Achieved = 0; Total = 0 } }
        $items = @($json.playerstats.achievements)
        $ach = ($items | Where-Object { $_.achieved -eq 1 }).Count
        return @{ Ok = $true; Achieved = $ach; Total = $items.Count }
    } catch { return @{ Ok = $false; Achieved = 0; Total = 0 } }
}

function Load-IdList([string]$path) {
    if (-not (Test-Path $path)) { return @() }
    return @(Get-Content $path -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' } | Select-Object -Unique)
}

function Save-IdList([string]$path, [string[]]$ids) {
    $ids | Select-Object -Unique | Set-Content $path -Encoding UTF8
}

function Load-Cache {
    $path = Get-Path 'CacheFile'
    if (Test-Path $path) {
        try {
            $obj = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($obj.games) {
                foreach ($p in $obj.games.PSObject.Properties) {
                    $script:Cache.games[$p.Name] = @{
                        schemaTotal = $p.Value.schemaTotal
                        achieved    = $p.Value.achieved
                        lastCheck   = $p.Value.lastCheck
                    }
                }
            }
        } catch {}
    }
}

function Save-Cache {
    try {
        $path = Get-Path 'CacheFile'
        $out = @{ version = 9; games = $script:Cache.games }
        [System.IO.File]::WriteAllText($path, ($out | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding $false))
    } catch {}
}

function Load-FailCounts {
    $path = Get-Path 'FailCountFile'
    if (Test-Path $path) {
        try {
            $obj = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $obj.PSObject.Properties) { $script:FailCounts[$p.Name] = [int]$p.Value }
        } catch {}
    }
}

function Save-FailCounts {
    try {
        $path = Get-Path 'FailCountFile'
        [System.IO.File]::WriteAllText($path, ($script:FailCounts | ConvertTo-Json), (New-Object System.Text.UTF8Encoding $false))
    } catch {}
}

function Register-Result([string]$AppId, [bool]$ok) {
    if ($ok) {
        $script:FailCounts[$AppId] = 0
    } else {
        if (-not $script:FailCounts.ContainsKey($AppId)) { $script:FailCounts[$AppId] = 0 }
        $script:FailCounts[$AppId]++
        if ($script:FailCounts[$AppId] -ge $script:Settings.FailuresBeforeServerSide) {
            $ssPath = Get-Path 'ServerSideFile'
            $list = Load-IdList $ssPath
            if ($AppId -notin $list) {
                $list += $AppId
                Save-IdList $ssPath $list
                Write-Status "  Moved to server-side list after multiple failures" 'Yellow'
            }
        }
    }
    Save-FailCounts
}

function Get-GameStatus([string]$AppId, [bool]$Force = $false) {
    if (-not $script:Cache.games.ContainsKey($AppId)) {
        $script:Cache.games[$AppId] = @{ schemaTotal = $null; achieved = $null; lastCheck = $null }
    }
    $e = $script:Cache.games[$AppId]

    $need = $Force -or ($null -eq $e.schemaTotal) -or ($null -eq $e.lastCheck)
    if (-not $need -and $e.lastCheck) {
        try {
            $age = ([DateTime]::UtcNow - [DateTime]::Parse($e.lastCheck)).TotalHours
            if ($age -gt 36) { $need = $true }
        } catch { $need = $true }
    }

    if ($need) {
        $schema = Get-SchemaCount $AppId
        $prog = Get-PlayerAchieved $AppId
        $e.schemaTotal = [Math]::Max(0, $schema)
        if ($prog.Ok) {
            $e.achieved = $prog.Achieved
            if ($prog.Total -gt $e.schemaTotal) { $e.schemaTotal = $prog.Total }
        }
        $e.lastCheck = ([DateTime]::UtcNow).ToString('o')
    }

    $has = ($e.schemaTotal -gt 0)
    $incomplete = $has -and ($e.achieved -lt $e.schemaTotal)
    return @{ Has = $has; Incomplete = $incomplete; Schema = $e.schemaTotal; Achieved = $e.achieved }
}

function Get-ElapsedAndEta {
    if (-not $script:ProcessStartTime) { return @{ Elapsed = '-'; ETA = '-' } }

    $elapsed = [DateTime]::UtcNow - $script:ProcessStartTime - $script:PausedTime
    if ($script:Paused -and $script:PauseStarted) {
        $elapsed -= ([DateTime]::UtcNow - $script:PauseStarted)
    }

    $elapsedStr = '{0:hh\:mm\:ss}' -f $elapsed
    $etaStr = 'calculating...'

    if ($script:ProcessedCount -ge 2 -and $script:TotalTargets -gt 0) {
        $avg = $script:WorkSeconds / $script:ProcessedCount
        $left = $script:TotalTargets - $script:CurrentIndex
        if ($left -lt 0) { $left = 0 }
        $sec = [int]($avg * $left)
        if ($sec -lt 60) { $etaStr = "$sec sec" }
        elseif ($sec -lt 3600) { $etaStr = "$([int]($sec/60))m $($sec%60)s" }
        else { $etaStr = "$([int]($sec/3600))h $([int](($sec%3600)/60))m" }
    }
    return @{ Elapsed = $elapsedStr; ETA = $etaStr }
}

function Show-StatusLine {
    $t = Get-ElapsedAndEta
    $state = if ($script:StopRequested) { 'STOPPING' } elseif ($script:Paused) { 'PAUSED' } else { 'RUNNING' }
    $color = if ($script:Paused) { 'Yellow' } else { 'Green' }
    Write-Host ("[P] Pause  [R] Resume  [S] Stop | {0} | Elapsed: {1} | ETA: {2} | Unlocks: {3}" -f $state, $t.Elapsed, $t.ETA, $script:SessionUnlocks) -ForegroundColor $color
}

function Process-Hotkeys {
    while ([Console]::KeyAvailable) {
        $key = [Console]::ReadKey($true)
        switch ($key.Key) {
            'P' {
                if (-not $script:Paused) {
                    $script:Paused = $true
                    $script:PauseStarted = [DateTime]::UtcNow
                    Write-Status ">>> PAUSED" 'Yellow'
                }
            }
            'R' {
                if ($script:Paused) {
                    if ($script:PauseStarted) {
                        $script:PausedTime += ([DateTime]::UtcNow - $script:PauseStarted)
                        $script:PauseStarted = $null
                    }
                    $script:Paused = $false
                    Write-Status ">>> RESUMED" 'Green'
                }
            }
            'S' {
                $script:StopRequested = $true
                $script:Paused = $false
                Write-Status ">>> STOP requested - returning to menu..." 'Red'
            }
        }
    }
    while ($script:Paused -and -not $script:StopRequested) {
        Start-Sleep -Milliseconds 350
        Process-Hotkeys
    }
}

function Open-LogWriter {
    $path = Get-Path 'LogFile'
    $utf8 = New-Object System.Text.UTF8Encoding $false
    $needHeader = -not (Test-Path $path)
    $script:CsvWriter = New-Object System.IO.StreamWriter($path, $true, $utf8)
    if ($needHeader) { $script:CsvWriter.WriteLine("timestamp,appId,action,success,message") }
}

function Write-Log($appId, $action, $success, $msg) {
    if (-not $script:CsvWriter) { return }
    $m = ($msg -replace '"','''' -replace "[\r\n]",' ')
    if ($m.Length -gt 120) { $m = $m.Substring(0,120) }
    $line = "{0},{1},{2},{3},""{4}""" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $appId, $action, $success, $m
    $script:CsvWriter.WriteLine($line)
    $script:CsvWriter.Flush()
}

function Scan-Library {
    Write-Status ""
    Write-Status "Scanning library for achievements (uses cache)..." 'Cyan'
    Write-Status "First run can take a while. Next runs are much faster." 'DarkGray'

    $all = Get-OwnedAppIds
    Write-Status "Owned apps: $($all.Count)" 'Green'

    $blacklist = Load-IdList (Get-Path 'BlacklistFile')
    $serverside = Load-IdList (Get-Path 'ServerSideFile')
    $incomplete = New-Object System.Collections.Generic.List[string]
    $stats = @{ NoAch = 0; Full = 0; Incomplete = 0; Skipped = 0 }

    $i = 0
    foreach ($appid in $all) {
        if ($script:StopRequested) { break }
        Process-Hotkeys
        $i++
        if ($i % 40 -eq 0) { Write-Status "  Checked $i / $($all.Count)..." 'DarkGray' }

        if ($appid -in $blacklist -or $appid -in $serverside) { $stats.Skipped++; continue }

        $force = -not $script:Cache.games.ContainsKey($appid)
        $st = Get-GameStatus $appid -Force $force

        if (-not $st.Has) { $stats.NoAch++; continue }
        if ($st.Incomplete) {
            $stats.Incomplete++
            $incomplete.Add($appid)
        } else {
            $stats.Full++
        }
    }

    Save-Cache
    $list = $incomplete.ToArray()
    Save-IdList (Get-Path 'IncompleteListFile') $list

    Write-Status ""
    Write-Status "Scan finished:" 'Cyan'
    Write-Status "  100% completed     : $($stats.Full)" 'Green'
    Write-Status "  Incomplete         : $($stats.Incomplete)" 'Yellow'
    Write-Status "  No achievements    : $($stats.NoAch)" 'DarkGray'
    Write-Status "  Skipped            : $($stats.Skipped)" 'DarkGray'
    Write-Status "Incomplete list saved." 'Green'
    return $list
}

function Do-Unlock([string[]]$targets, [bool]$withPlay, [int]$playSeconds) {
    if ($targets.Count -eq 0) {
        Write-Status "No games to process." 'Yellow'
        return
    }

    $script:TotalTargets = $targets.Count
    $script:CurrentIndex = 0
    $script:ProcessedCount = 0
    $script:WorkSeconds = 0
    $script:ProcessStartTime = [DateTime]::UtcNow
    $script:PausedTime = [TimeSpan]::Zero
    $script:StopRequested = $false
    $script:SessionSuccess = 0
    $script:SessionFailed = 0
    $script:SessionUnlocks = 0

    Open-LogWriter
    Write-Status "Starting unlock on $($targets.Count) games..." 'Cyan'
    Write-Status "Commands will be sent to bots: $($script:BotList -join ', ')" 'DarkGray'
    if ($withPlay) { Write-Status "Play time per game: $playSeconds sec" 'DarkGray' }
    Show-StatusLine

    try {
        for ($i = 0; $i -lt $targets.Count; $i++) {
            if ($script:StopRequested) { break }
            Process-Hotkeys
            if ($script:StopRequested) { break }

            $appid = $targets[$i]
            $script:CurrentIndex = $i + 1
            $itemStart = [DateTime]::UtcNow

            Write-Status "[$($i+1)/$($targets.Count)] AppID $appid" 'White'
            Show-StatusLine

            if ($withPlay) {
                foreach ($bot in $script:BotList) {
                    if (Ensure-BotOnline $bot) {
                        $null = Invoke-AsfCommand "play $bot $appid"
                        $script:CurrentlyPlaying = @($appid)
                    }
                }
                $end = [DateTime]::UtcNow.AddSeconds($playSeconds)
                while ([DateTime]::UtcNow -lt $end -and -not $script:StopRequested) {
                    Process-Hotkeys
                    Start-Sleep -Milliseconds 300
                }
                Stop-AllPlaying
                Start-Sleep -Seconds 2
            }

            if ($script:StopRequested) { break }

            $okAny = $false
            foreach ($bot in $script:BotList) {
                if (-not (Ensure-BotOnline $bot)) { continue }
                $res = Invoke-AsfCommand "aset $bot $appid *"
                Write-Log $appid "aset:$bot" $res.Success $res.Message
                if ($res.Success) {
                    $okAny = $true
                    $script:SessionSuccess++
                    $script:SessionUnlocks++
                } else {
                    $script:SessionFailed++
                }
            }
            Register-Result $appid $okAny
            if ($okAny) { Write-Status "  SUCCESS" 'Green' } else { Write-Status "  FAILED" 'Red' }

            $script:ProcessedCount++
            $script:WorkSeconds += ([DateTime]::UtcNow - $itemStart).TotalSeconds

            if ($i -lt $targets.Count - 1 -and -not $script:StopRequested) {
                $delay = if ($withPlay) { $script:Settings.AfterPlayDelaySeconds } else { Get-Random -Minimum $script:Settings.MinDelaySeconds -Maximum ($script:Settings.MaxDelaySeconds + 0.1) }
                $endDelay = [DateTime]::UtcNow.AddSeconds($delay)
                while ([DateTime]::UtcNow -lt $endDelay -and -not $script:StopRequested) {
                    Process-Hotkeys
                    Start-Sleep -Milliseconds 300
                }
            }
        }
    }
    finally {
        Stop-AllPlaying
        if ($script:CsvWriter) { $script:CsvWriter.Close(); $script:CsvWriter = $null }
        Save-Cache
    }

    Write-Status ""
    Write-Status "=== Finished ===" 'Cyan'
    Write-Status "Success: $($script:SessionSuccess) | Failed: $($script:SessionFailed) | Unlocks: $($script:SessionUnlocks)"
}

function Do-PlayFarm([string[]]$targets, [int]$playSeconds, [bool]$chunked) {
    if ($targets.Count -eq 0) { Write-Status "No games." 'Yellow'; return }

    $script:TotalTargets = $targets.Count
    $script:ProcessStartTime = [DateTime]::UtcNow
    $script:PausedTime = [TimeSpan]::Zero
    $script:StopRequested = $false
    $script:ProcessedCount = 0
    $script:WorkSeconds = 0

    Write-Status "Play/Farm mode. Duration: $playSeconds sec" 'Magenta'
    Write-Status "Bots: $($script:BotList -join ', ')" 'DarkGray'
    Show-StatusLine

    try {
        if ($chunked) {
            $size = $script:Settings.LibraryFarmBatchSize
            for ($c = 0; $c -lt $targets.Count; $c += $size) {
                if ($script:StopRequested) { break }
                Process-Hotkeys
                $chunk = $targets[$c..([Math]::Min($c + $size - 1, $targets.Count - 1))]
                $list = $chunk -join ','
                $script:CurrentIndex = $c + $chunk.Count
                Write-Status "Chunk: $list" 'Magenta'
                Show-StatusLine

                foreach ($bot in $script:BotList) {
                    if (Ensure-BotOnline $bot) {
                        $null = Invoke-AsfCommand "play $bot $list"
                        $script:CurrentlyPlaying = $chunk
                    }
                }

                $end = [DateTime]::UtcNow.AddSeconds($playSeconds)
                $w0 = [DateTime]::UtcNow
                while ([DateTime]::UtcNow -lt $end -and -not $script:StopRequested) {
                    Process-Hotkeys
                    Start-Sleep -Seconds 1
                }
                $script:WorkSeconds += ([DateTime]::UtcNow - $w0).TotalSeconds
                $script:ProcessedCount += $chunk.Count
                Stop-AllPlaying

                if ($c + $size -lt $targets.Count -and -not $script:StopRequested) {
                    Write-Status "Pause between chunks $($script:Settings.LibraryFarmChunkPause)s..." 'Yellow'
                    $pe = [DateTime]::UtcNow.AddSeconds($script:Settings.LibraryFarmChunkPause)
                    while ([DateTime]::UtcNow -lt $pe -and -not $script:StopRequested) {
                        Process-Hotkeys
                        Start-Sleep -Milliseconds 400
                    }
                }
            }
        }
        else {
            $list = ($targets | Select-Object -First $script:Settings.MaxConcurrentPlay) -join ','
            Write-Status "Playing: $list" 'Magenta'
            foreach ($bot in $script:BotList) {
                if (Ensure-BotOnline $bot) {
                    $null = Invoke-AsfCommand "play $bot $list"
                    $script:CurrentlyPlaying = $targets
                }
            }
            $end = [DateTime]::UtcNow.AddSeconds($playSeconds)
            while ([DateTime]::UtcNow -lt $end -and -not $script:StopRequested) {
                Process-Hotkeys
                Start-Sleep -Seconds 1
            }
            Stop-AllPlaying
        }
    }
    finally {
        Stop-AllPlaying
    }
    Write-Status "Play/Farm finished." 'Green'
}

function Get-SteamInventory([string]$SteamId, [string]$AppId) {
    $headers = @{
        'User-Agent'      = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36'
        'Accept'          = 'application/json, text/javascript, */*; q=0.01'
        'Accept-Language' = 'en-US,en;q=0.9'
        'Referer'         = "https://steamcommunity.com/profiles/$SteamId/inventory"
        'Origin'          = 'https://steamcommunity.com'
        'X-Requested-With'= 'XMLHttpRequest'
    }

    # Method 1 - modern endpoint
    $urls = @(
        "https://steamcommunity.com/inventory/$SteamId/$AppId/2?l=english&count=2000",
        "https://steamcommunity.com/inventory/$SteamId/$AppId/2?l=english&count=75",
        "https://steamcommunity.com/profiles/$SteamId/inventory/json/$AppId/2/?l=english"
    )

    $lastError = $null
    foreach ($url in $urls) {
        try {
            $resp = Invoke-WebRequest -Uri $url -Headers $headers -UseBasicParsing -TimeoutSec 25
            $json = $resp.Content | ConvertFrom-Json

            # modern format
            if ($json.success -eq $true -or $json.success -eq 1) {
                return $json
            }
            # legacy format
            if ($json.rgInventory -or $json.rgDescriptions) {
                return $json
            }
        } catch {
            $lastError = $_.Exception.Message
        }
        Start-Sleep -Milliseconds 800
    }

    throw "All inventory endpoints failed. Last error: $lastError"
}

function Convert-LegacyInventory($legacy) {
    # Convert old rgInventory format to modern-like structure
    $descriptions = @{}
    $assets = @()

    if ($legacy.rgDescriptions) {
        foreach ($prop in $legacy.rgDescriptions.PSObject.Properties) {
            $d = $prop.Value
            $key = "$($d.classid)_$($d.instanceid)"
            $descriptions[$key] = $d
        }
    }

    if ($legacy.rgInventory) {
        foreach ($prop in $legacy.rgInventory.PSObject.Properties) {
            $a = $prop.Value
            $assets += [pscustomobject]@{
                classid    = $a.classid
                instanceid = $a.instanceid
                amount     = $a.amount
            }
        }
    }

    return @{
        success      = $true
        descriptions = @($descriptions.Values)
        assets       = $assets
        _isLegacy    = $true
        _descMap     = $descriptions
    }
}

function Do-InventorySnapshot {
    Write-Status ""
    Write-Status "=== Inventory Snapshot (Steam Market) ===" 'Cyan'
    Write-Status "Inventory must be PUBLIC." 'Yellow'
    Write-Status "If you still get 400 - try again later (Steam rate limit) or check profile privacy." 'DarkGray'
    Write-Status ""

    $games = @(
        @{ Id = '730';   Name = 'CS2' }
        @{ Id = '570';   Name = 'Dota 2' }
        @{ Id = '440';   Name = 'TF2' }
        @{ Id = '252490'; Name = 'Rust' }
        @{ Id = '578080'; Name = 'PUBG' }
        @{ Id = '271590'; Name = 'GTA V' }
        @{ Id = '359550'; Name = 'Rainbow Six Siege' }
        @{ Id = '304930'; Name = 'Unturned' }
    )

    Write-Status "Choose category:" 'White'
    Write-Status "  0. All popular games below"
    for ($i = 0; $i -lt $games.Count; $i++) {
        Write-Status ("  {0}. {1} ({2})" -f ($i + 1), $games[$i].Name, $games[$i].Id)
    }
    $sel = Read-Host "Number"
    $selected = @()
    if ($sel -eq '0' -or [string]::IsNullOrWhiteSpace($sel)) {
        $selected = $games
    } else {
        $idx = 0
        if ([int]::TryParse($sel, [ref]$idx) -and $idx -ge 1 -and $idx -le $games.Count) {
            $selected = @($games[$idx - 1])
        } else {
            Write-Status "Invalid choice." 'Red'
            return
        }
    }

    Write-Status ""
    Write-Status "Steam Wallet currencies:" 'Cyan'
    $CurrencyNames.GetEnumerator() | ForEach-Object {
        Write-Status ("  {0,2} = {1}" -f $_.Key, $_.Value) 'DarkGray'
    }

    Write-Status ""
    $curInput = Read-Host "Enter currency ID (default 1 = USD)"
    $currencyId = 1
    if (-not [int]::TryParse($curInput, [ref]$currencyId)) { $currencyId = 1 }

    $currencyKey = [string]$currencyId
    $currencyName = if ($CurrencyNames.Contains($currencyKey)) {
        $CurrencyNames[$currencyKey]
    } else {
        "Currency$currencyId"
    }

    $dir = Get-Path 'InventorySnapshotDir'
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $file = Join-Path $dir ("snapshot_{0:yyyyMMdd_HHmmss}.txt" -f (Get-Date))

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("Inventory Snapshot - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    $lines.Add("SteamID: $($script:Settings.SteamId64)")
    $lines.Add("Currency: $currencyName + USD")
    $lines.Add("")

    $totalUser = 0.0
    $totalUsd  = 0.0
    $itemCount = 0

    foreach ($g in $selected) {
        if ($script:StopRequested) { break }
        Write-Status "Loading inventory for $($g.Name)..." 'Cyan'
        try {
            $inv = Get-SteamInventory -SteamId $script:Settings.SteamId64 -AppId $g.Id

            # Normalize legacy format
            if ($inv.rgInventory -or $inv.rgDescriptions) {
                $inv = Convert-LegacyInventory $inv
            }

            if (-not $inv -or -not $inv.success) {
                Write-Status "  No items or inventory is private for $($g.Name)" 'Yellow'
                continue
            }

            $descriptions = @{}
            if ($inv._descMap) {
                $descriptions = $inv._descMap
            } else {
                foreach ($d in $inv.descriptions) {
                    $key = "$($d.classid)_$($d.instanceid)"
                    $descriptions[$key] = $d
                }
            }

            $assets = $inv.assets
            if (-not $assets -or $assets.Count -eq 0) {
                Write-Status "  Empty inventory for $($g.Name)" 'Yellow'
                continue
            }

            $counted = @{}
            foreach ($a in $assets) {
                $key = "$($a.classid)_$($a.instanceid)"
                $amount = 1
                if ($a.amount) { $amount = [int]$a.amount }
                if ($counted.ContainsKey($key)) { $counted[$key] += $amount } else { $counted[$key] = $amount }
            }

            Write-Status "  Unique items: $($counted.Count). Fetching prices (slow)..." 'DarkGray'

            foreach ($key in $counted.Keys) {
                if ($script:StopRequested) { break }
                Process-Hotkeys

                $d = $descriptions[$key]
                if (-not $d) { continue }
                if ($d.marketable -eq 0 -or $d.marketable -eq $false) { continue }

                $name = $d.market_hash_name
                if ([string]::IsNullOrWhiteSpace($name)) { $name = $d.name }
                if ([string]::IsNullOrWhiteSpace($name)) { continue }

                $priceUser = $null
                $priceUsd  = $null
                try {
                    Start-Sleep -Seconds $script:Settings.MarketDelaySeconds
                    $q = [uri]::EscapeDataString($name)

                    $urlUser = "https://steamcommunity.com/market/priceoverview/?appid=$($g.Id)&currency=$currencyId&market_hash_name=$q"
                    $r1 = Invoke-WebRequest -Uri $urlUser -UseBasicParsing -TimeoutSec 15
                    $j1 = $r1.Content | ConvertFrom-Json
                    if ($j1.success -and $j1.median_price) {
                        $priceUser = ($j1.median_price -replace '[^\d.,]', '') -replace ',', '.'
                    }

                    Start-Sleep -Seconds $script:Settings.MarketDelaySeconds
                    $urlUsd = "https://steamcommunity.com/market/priceoverview/?appid=$($g.Id)&currency=1&market_hash_name=$q"
                    $r2 = Invoke-WebRequest -Uri $urlUsd -UseBasicParsing -TimeoutSec 15
                    $j2 = $r2.Content | ConvertFrom-Json
                    if ($j2.success -and $j2.median_price) {
                        $priceUsd = ($j2.median_price -replace '[^\d.,]', '') -replace ',', '.'
                    }
                } catch {}

                $qty = $counted[$key]
                $linePriceUser = if ($priceUser) { "$priceUser $currencyName" } else { "N/A" }
                $linePriceUsd  = if ($priceUsd)  { "$priceUsd USD" } else { "N/A" }

                $line = "$name  x$qty  |  $linePriceUser  |  $linePriceUsd"
                $lines.Add($line)
                Write-Status "  $line" 'Gray'

                if ($priceUser) {
                    $val = 0.0
                    if ([double]::TryParse($priceUser, [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$val)) {
                        $totalUser += $val * $qty
                    }
                }
                if ($priceUsd) {
                    $val = 0.0
                    if ([double]::TryParse($priceUsd, [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$val)) {
                        $totalUsd += $val * $qty
                    }
                }
                $itemCount += $qty
            }
        } catch {
            Write-Status "  Error loading $($g.Name): $($_.Exception.Message)" 'Red'
            Write-Status "  Tips: inventory must be public, try again in a few minutes, or check Steam status." 'Yellow'
        }
    }

    $lines.Add("")
    $lines.Add("TOTAL items: $itemCount")
    $lines.Add(("TOTAL: {0:N2} {1}  |  {2:N2} USD" -f $totalUser, $currencyName, $totalUsd))
    $lines | Set-Content $file -Encoding UTF8

    Write-Status ""
    Write-Status "Snapshot saved: $file" 'Green'
    Write-Status ("TOTAL: {0:N2} {1}  |  {2:N2} USD" -f $totalUser, $currencyName, $totalUsd) 'Cyan'
}

function Manage-Blacklist {
    $path = Get-Path 'BlacklistFile'
    while ($true) {
        $list = Load-IdList $path
        Write-Status ""
        Write-Status "=== Blacklist ===" 'Cyan'
        if ($list.Count -eq 0) {
            Write-Status "  (empty)" 'DarkGray'
        } else {
            for ($i = 0; $i -lt $list.Count; $i++) {
                Write-Status ("  {0}. {1}" -f ($i + 1), $list[$i])
            }
        }
        Write-Status ""
        Write-Status "1. Add AppID to blacklist"
        Write-Status "2. Remove AppID from blacklist"
        Write-Status "0. Back to main menu"
        $c = Read-Host "Choice"
        if ($c -eq '0') { return }
        if ($c -eq '1') {
            $id = Read-Host "Enter AppID to add"
            if ($id -match '^\d+$') {
                $list += $id
                Save-IdList $path $list
                Write-Status "Added $id" 'Green'
            }
        }
        elseif ($c -eq '2') {
            $id = Read-Host "Enter AppID to remove"
            if ($id -match '^\d+$') {
                $newList = @($list | Where-Object { $_ -ne $id })
                Save-IdList $path $newList
                Write-Status "Removed (if existed)" 'Green'
            }
        }
    }
}

function Show-ServerSide {
    $path = Get-Path 'ServerSideFile'
    $list = Load-IdList $path
    Write-Status ""
    Write-Status "=== Server-side / problematic list ===" 'Cyan'
    Write-Status "Games that failed aset multiple times appear here." 'DarkGray'
    Write-Status ""
    if ($list.Count -eq 0) {
        Write-Status "  List is empty." 'Yellow'
        Write-Status "  (Games are added only after several failed attempts)" 'DarkGray'
    } else {
        foreach ($id in $list) { Write-Status "  $id" }
        Write-Status ""
        Write-Status "Total: $($list.Count)" 'Cyan'
    }
}

# ===================== MAIN =====================
Load-Config
Ensure-Credentials
Load-Cache
Load-FailCounts

try {
    $null = Invoke-WebRequest -Uri (Get-AsfUrl 'ASF') -UseBasicParsing -TimeoutSec 10
    Write-Status "ASF connection OK" 'Green'
} catch {
    Write-Status "WARNING: Cannot reach ASF. Start ASF + enable IPC." 'Red'
}

while ($true) {
    $script:StopRequested = $false
    $script:Paused = $false
    Stop-AllPlaying

    Clear-Host
    Write-Status "========================================================" 'Cyan'
    Write-Status "     ASF Achievements + Play Manager v1.1" 'Cyan'
    Write-Status "     github.com/HongHu6996/ASFSteamAchievementsUnlocker" 'DarkGray'
    Write-Status "========================================================" 'Cyan'
    Write-Status "Bots: $($script:BotList -join ', ')" 'DarkGray'
    Write-Status ""
    Write-Status "  1. Scan library for incomplete achievements" 'White'
    Write-Status "     (recommended first step, uses cache)" 'DarkGray'
    Write-Status ""
    Write-Status "  2. Unlock achievements in incomplete games only" 'Green'
    Write-Status "  3. Unlock achievements in ALL games that have them" 'Green'
    Write-Status ""
    Write-Status "  4. Play / farm time on selected AppIDs" 'Magenta'
    Write-Status "  5. Farm time on WHOLE library (safe chunks)" 'Magenta'
    Write-Status ""
    Write-Status "  6. Inventory price snapshot (Steam Market)" 'Yellow'
    Write-Status ""
    Write-Status "  7. Manage Blacklist" 'Cyan'
    Write-Status "  8. Show server-side problem list" 'Cyan'
    Write-Status ""
    Write-Status "  9. Change settings (bots / API key / SteamID)" 'DarkGray'
    Write-Status "  0. Exit" 'DarkGray'
    Write-Status ""
    Write-Status "During long tasks:  [P] Pause   [R] Resume   [S] Stop" 'DarkGray'
    Write-Status ""

    $choice = Read-Host "Select function"

    try {
        switch ($choice) {
            '1' {
                $null = Scan-Library
                Read-Host "Press Enter to return to menu"
            }
            '2' {
                $listPath = Get-Path 'IncompleteListFile'
                $targets = Load-IdList $listPath
                if ($targets.Count -eq 0) {
                    Write-Status "Incomplete list empty. Running scan first..." 'Yellow'
                    $targets = Scan-Library
                }
                $play = Read-Host "Also short-launch games before unlock? (Y/N, default N)"
                $withPlay = $play -match '^[Yy]'
                $sec = $script:Settings.DefaultPlaySeconds
                if ($withPlay) {
                    $in = Read-Host "Play seconds (default $sec)"
                    if ($in -match '^\d+$') { $sec = [int]$in }
                }
                Do-Unlock $targets $withPlay $sec
                Read-Host "Press Enter to return to menu"
            }
            '3' {
                Write-Status "Building list of all games that have achievements..." 'Cyan'
                $all = Get-OwnedAppIds
                $blacklist = Load-IdList (Get-Path 'BlacklistFile')
                $serverside = Load-IdList (Get-Path 'ServerSideFile')
                $targets = @()
                $i = 0
                foreach ($a in $all) {
                    $i++
                    if ($i % 50 -eq 0) { Write-Status "  $i / $($all.Count)" 'DarkGray' }
                    if ($a -in $blacklist -or $a -in $serverside) { continue }
                    $st = Get-GameStatus $a
                    if ($st.Has) { $targets += $a }
                }
                Write-Status "Found $($targets.Count) games with achievements" 'Green'
                $play = Read-Host "Also short-launch games before unlock? (Y/N, default N)"
                $withPlay = $play -match '^[Yy]'
                $sec = $script:Settings.DefaultPlaySeconds
                if ($withPlay) {
                    $in = Read-Host "Play seconds (default $sec)"
                    if ($in -match '^\d+$') { $sec = [int]$in }
                }
                Do-Unlock $targets $withPlay $sec
                Read-Host "Press Enter to return to menu"
            }
            '4' {
                Write-Status "Enter AppIDs separated by comma (example: 730,570,440)" 'Cyan'
                $raw = Read-Host "AppIDs"
                $targets = @($raw.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' })
                if ($targets.Count -eq 0) { Write-Status "No valid AppIDs" 'Red'; Read-Host "Enter"; continue }
                Write-Status "Duration in seconds (60=1min, 300=5min, 1800=30min, 7200=2h)" 'DarkGray'
                $in = Read-Host "Seconds (default $($script:Settings.DefaultPlaySeconds))"
                $sec = $script:Settings.DefaultPlaySeconds
                if ($in -match '^\d+$') { $sec = [Math]::Max($script:Settings.MinSafePlaySeconds, [int]$in) }
                Do-PlayFarm $targets $sec $false
                Read-Host "Press Enter to return to menu"
            }
            '5' {
                $all = Get-OwnedAppIds
                $blacklist = Load-IdList (Get-Path 'BlacklistFile')
                $targets = @($all | Where-Object { $_ -notin $blacklist })
                Write-Status "Whole library: $($targets.Count) games" 'Magenta'
                Write-Status "Will play in chunks of $($script:Settings.LibraryFarmBatchSize)." 'DarkGray'
                Write-Status "Duration in seconds (60=1min, 300=5min, 1800=30min, 7200=2h)" 'DarkGray'
                $in = Read-Host "Seconds per chunk (default $($script:Settings.DefaultPlaySeconds))"
                $sec = $script:Settings.DefaultPlaySeconds
                if ($in -match '^\d+$') { $sec = [Math]::Max($script:Settings.MinSafePlaySeconds, [int]$in) }
                Do-PlayFarm $targets $sec $true
                Read-Host "Press Enter to return to menu"
            }
            '6' {
                Do-InventorySnapshot
                Read-Host "Press Enter to return to menu"
            }
            '7' {
                Manage-Blacklist
            }
            '8' {
                Show-ServerSide
                Read-Host "Press Enter to return to menu"
            }
            '9' {
                Write-Status "Current BotNames : $($script:Settings.BotNames)"
                Write-Status "Current SteamId64: $($script:Settings.SteamId64)"
                $keyPreview = if ($script:Settings.SteamApiKey.Length -gt 8) { $script:Settings.SteamApiKey.Substring(0,8) + '...' } else { '(empty)' }
                Write-Status "Current API Key  : $keyPreview"
                Write-Status ""
                if ((Read-Host "Change BotNames? (Y/N)") -match '^[Yy]') {
                    $script:Settings.BotNames = Read-Host "New BotNames (comma separated)"
                    $script:BotList = @($script:Settings.BotNames -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
                }
                if ((Read-Host "Change SteamId64? (Y/N)") -match '^[Yy]') {
                    $script:Settings.SteamId64 = Read-Host "New SteamId64"
                }
                if ((Read-Host "Change API Key? (Y/N)") -match '^[Yy]') {
                    $script:Settings.SteamApiKey = Read-Host "New API Key"
                }
                Save-Config
                Ensure-Credentials
                Write-Status "Saved." 'Green'
                Read-Host "Press Enter to return to menu"
            }
            '0' {
                Stop-AllPlaying
                Write-Status "Bye!" 'Cyan'
                exit 0
            }
            default {
                Write-Status "Unknown choice." 'Red'
                Start-Sleep -Seconds 1
            }
        }
    }
    catch {
        Write-Status "Error: $($_.Exception.Message)" 'Red'
        Stop-AllPlaying
        Read-Host "Press Enter to return to menu"
    }
}
