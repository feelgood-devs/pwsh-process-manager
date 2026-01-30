<#
.SYNOPSIS
    Power Task Manager by feelgood-IT
    
    (c) 2024 feelgood-IT | https://github.com/feelgood-devs
    Licensed under MIT License.
#>

param(
    [Parameter(ValueFromRemainingArguments=$true)]
    [string]$Filter,
    [string]$Mode = "main",
    [string]$SortBy = "CPU",
    [int]$TargetId = 0
)

$currentSI = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
$scriptPath = $MyInvocation.MyCommand.Definition

# --- STATISTIK FUNKTION ---
function Get-ResourceStats {
    $allProcs = Get-Process
    $stats = @{ 
        SysMem = 0; UserMem = 0; OtherMem = 0;
        SysCPU = 0; UserCPU = 0; OtherCPU = 0 
    }

    foreach ($p in $allProcs) {
        $m = [math]::Round($p.WorkingSet / 1MB, 0)
        $c = if ($p.CPU) { $p.CPU } else { 0 }

        if ($p.SessionId -eq 0) { 
            $stats.SysMem += $m; $stats.SysCPU += $c 
        }
        elseif ($p.SessionId -eq $currentSI) { 
            $stats.UserMem += $m; $stats.UserCPU += $c 
        }
        else { 
            $stats.OtherMem += $m; $stats.OtherCPU += $c 
        }
    }

    $fmt = " `e[1m{0,-10} | {1,10} | {2,12}`e[0m"
    $res =  " RESOURCE  |    RAM     |   CPU (Sek) `n"
    $res += " ──────────┼────────────┼─────────────`n"
    $res += ($fmt -f "System", "$($stats.SysMem) MB", "$([math]::Round($stats.SysCPU,0)) s") + "`n"
    $res += ($fmt -f "Ich", "$($stats.UserMem) MB", "$([math]::Round($stats.UserCPU,0)) s") + "`n"
    $res += ($fmt -f "Fremde", "$($stats.OtherMem) MB", "$([math]::Round($stats.OtherCPU,0)) s")
    return $res
}

if ($Mode -eq "list") {
    Get-Process | Where-Object { $_.Id -gt 10 } | Sort-Object $SortBy -Descending | ForEach-Object {
        try {
            $m = [math]::Round($_.WorkingSet / 1MB, 0)
            $c = if ($_.CPU) { [math]::Round($_.CPU, 1) } else { 0 }
            
            $col = if ($_.ProcessName -eq "Tamer") { "`e[1;35m" } 
                   elseif ($_.SessionId -eq 0) { "`e[31m" } 
                   elseif ($_.SessionId -eq $currentSI) { "`e[32m" } 
                   else { "`e[33m" }

            "{0,7} | {1,7}s | {2,7}MB | {3}{4}{5}" -f $_.Id, $c, $m, $col, $_.ProcessName, "`e[0m"
        } catch {}
    }
    exit
}

if ($Mode -eq "preview") {
    $p = Get-Process -Id $TargetId -ErrorAction SilentlyContinue
    if ($p) {
        try { $p.Refresh() } catch {}
        $path = try { $p.MainModule.FileName } catch { "Zugriff verweigert" }
        $cmd = try { (Get-CimInstance Win32_Process -Filter "ProcessId = $TargetId").CommandLine } catch { "N/A" }
        $displayCompany = if ($p.ProcessName -eq "Tamer") { "Tamer Tools Inc." } else { $p.Company }

        Write-Host "`e[1;36m[ DETAILS ZU ID $TargetId ]`e[0m"
        Write-Host "`e[1mName:      `e[32m$($p.ProcessName)`e[0m"
        Write-Host "`e[1mFirma:     `e[1;35m$displayCompany`e[0m"
        Write-Host "`e[1mThreads:   $($p.Threads.Count)"
        Write-Host "`e[1mPfad:      `e[33m$path`e[0m"
        Write-Host "`e[1mBefehl:    `e[37m$cmd`e[0m"
    }
    exit
}

# --- HAUPTPROGRAMM ---
$headerText = "`e[1;35m[ feelgood-IT Power-Taskmanager ]`e[0m`n" +
              "$(Get-ResourceStats)`n`n" +
              "    ID    |    CPU    |    RAM    | PROZESSNAME`n" +
              " ────────┴───────────┴───────────┴──────────────────────────────`n" +
              " [STRG+R] Refresh  [STRG+S] Sort CPU  [STRG+M] Sort RAM"

$selection = pwsh -NoProfile -File "$scriptPath" -Mode list -SortBy $SortBy | fzf -m -q "$Filter" --ansi --no-sort `
    --header $headerText --layout=reverse --prompt="⚡ Suche: " `
    --bind "ctrl-r:reload(pwsh -NoProfile -File ""$scriptPath"" -Mode list -SortBy $SortBy)" `
    --bind "ctrl-s:reload(pwsh -NoProfile -File ""$scriptPath"" -Mode list -SortBy CPU)" `
    --bind "ctrl-m:reload(pwsh -NoProfile -File ""$scriptPath"" -Mode list -SortBy WorkingSet)" `
    --preview "pwsh -NoProfile -File ""$scriptPath"" -Mode preview -TargetId {1}" `
    --preview-window "right:50%:wrap:border-left"

if ($selection) {
    $ids = foreach ($line in $selection) { if ($line.Trim() -match '^(\d+)') { $matches[1] } }
    if ($ids) { Stop-Process -Id $ids -Confirm:$false -ErrorAction SilentlyContinue }
}
