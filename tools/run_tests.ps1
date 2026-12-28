# Roda as verificações do projeto em paralelo, cada processo com seu próprio
# user:// (APPDATA isolado), para os saves de teste não se misturarem.
#
# Uso:
#   .\tools\run_tests.ps1                  # tudo
#   .\tools\run_tests.ps1 -Only world,quests
#   .\tools\run_tests.ps1 -Jobs 3          # máquinas mais modestas
[CmdletBinding()]
param(
    [string[]]$Only = @(),
    [int]$Jobs = 6,
    [int]$TimeoutSec = 300,
    [string]$Godot = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if ($Godot -eq "") { $Godot = Join-Path $root "tools\godot\Godot_v4.7.2-stable_win64_console.exe" }
if (-not (Test-Path $Godot)) { Write-Host "Godot não encontrado: $Godot" -ForegroundColor Red; exit 1 }

$sections = "core", "world", "journeys", "quests", "systems", "routines", "scenes", "playtest", "content", "audio", "music", "gameplay", "menu", "view3d"
$tools = @{
    flow     = "--script res://tests/flow_smoke.gd"
    validate = "--script res://tools/validate_content.gd"
    factory  = "--script res://tools/factory.gd -- check"
    sounds   = "--script res://tools/audio/audit_audio.gd"
}
$names = @($sections + ($tools.Keys | Sort-Object))
if ($Only.Count -gt 0) {
    $Only = @($Only | ForEach-Object { $_ -split "," } | Where-Object { $_ })
    $bad = @($Only | Where-Object { $_ -notin $names })
    if ($bad.Count -gt 0) { Write-Host "Desconhecido: $($bad -join ', '). Opções: $($names -join ', ')" -ForegroundColor Red; exit 1 }
    $names = $Only
}

# O processo pode ter acabado e o Windows ainda segurar o arquivo de saída por um
# instante: tenta de novo por até 5 s antes de desistir.
function Read-Output([string]$path) {
    for ($i = 0; ; $i++) {
        try { return [IO.File]::ReadAllLines($path) }
        catch [IO.IOException] { if ($i -ge 25) { throw }; Start-Sleep -Milliseconds 200 }
    }
}

$work = Join-Path $env:TEMP ("cdp-tests-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
$realAppData = $env:APPDATA
$queue = New-Object System.Collections.Queue
$names | ForEach-Object { $queue.Enqueue($_) }
$running = @()
$failed = @()
$started = Get-Date
try {
    while ($queue.Count -gt 0 -or $running.Count -gt 0) {
        while ($queue.Count -gt 0 -and $running.Count -lt $Jobs) {
            $n = $queue.Dequeue()
            $dir = Join-Path $work $n
            New-Item -ItemType Directory -Force $dir | Out-Null
            if ($tools.ContainsKey($n)) { $a = $tools[$n] } else { $a = "res://tests/test_runner.tscn -- --only=$n" }
            $env:APPDATA = $dir
            $p = Start-Process -FilePath $Godot -ArgumentList "--headless --path . $a" -WorkingDirectory $root -NoNewWindow -PassThru `
                -RedirectStandardOutput (Join-Path $dir "out.txt") -RedirectStandardError (Join-Path $dir "err.txt")
            $null = $p.Handle
            $env:APPDATA = $realAppData
            $running += [pscustomobject]@{ Name = $n; Proc = $p; Dir = $dir; Start = Get-Date }
        }
        Start-Sleep -Milliseconds 300
        $still = @()
        foreach ($r in $running) {
            $secs = [int]((Get-Date) - $r.Start).TotalSeconds
            $late = (-not $r.Proc.HasExited) -and $secs -gt $TimeoutSec
            if ($late) { $r.Proc.Kill(); $r.Proc.WaitForExit() }
            if (-not $r.Proc.HasExited) { $still += $r; continue }
            $text = @(Read-Output (Join-Path $r.Dir "out.txt")) + @(Read-Output (Join-Path $r.Dir "err.txt"))
            $sum = @($text | Where-Object { $_ -match "^====" }) | Select-Object -Last 1
            $bad = @($text | Where-Object { $_ -match "^\s+FAIL |SCRIPT ERROR|Parse Error" })
            $ok = $r.Proc.ExitCode -eq 0 -and $bad.Count -eq 0 -and -not $late
            Write-Host ("{0,-10} {1,-6} {2,4} s  {3}" -f $r.Name, $(if ($ok) { "ok" } elseif ($late) { "TEMPO" } else { "FALHOU" }), $secs, $sum) -ForegroundColor $(if ($ok) { "Green" } else { "Red" })
            $bad | Select-Object -Unique -First 12 | ForEach-Object { Write-Host "    $($_.Trim())" }
            if (-not $ok) { $failed += $r.Name }
        }
        $running = $still
    }
}
finally {
    $env:APPDATA = $realAppData
    # Só os processos abertos aqui.
    $running | ForEach-Object { if (-not $_.Proc.HasExited) { $_.Proc.Kill() } }
    if ($failed.Count -eq 0 -and (Test-Path $work)) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
}
Write-Host ""
$took = [int]((Get-Date) - $started).TotalSeconds
if ($failed.Count -eq 0) { Write-Host "Tudo certo em $took s." -ForegroundColor Green; exit 0 }
Write-Host "Falharam: $($failed -join ', ') ($took s). Saídas em $work" -ForegroundColor Red
exit 1
