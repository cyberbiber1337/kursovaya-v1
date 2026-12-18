#Requires -Version 5.1
<#
.SYNOPSIS
    Starts SPA Salon and opens its local web interface.
.EXAMPLE
    .\Start-SpaSalon.ps1 -Database spa_salon_test
.EXAMPLE
    .\Start-SpaSalon.ps1 -Rebuild -Port 8081
.NOTES
    Requires Java 21 or newer and a running PostgreSQL server with an existing
    database. Maven is needed to build from a fresh clone. Existing SPA_DB_URL,
    SPA_DB_USER, SPA_DB_PASSWORD, SPA_DEMO and SPA_PORT values are respected
    unless overridden by a script argument.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^[a-zA-Z0-9_]+$')]
    [string]$Database,

    [ValidateRange(1, 65535)]
    [int]$Port = 8080,

    [switch]$Rebuild,
    [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'
if (-not $PSBoundParameters.ContainsKey('Port') -and $env:SPA_PORT) {
    if (-not [int]::TryParse($env:SPA_PORT, [ref]$Port) -or $Port -lt 1 -or $Port -gt 65535) {
        throw 'SPA_PORT must be a number from 1 to 65535.'
    }
}

$java = Get-Command java -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $java) {
    throw 'Java was not found. Add the bin folder of JDK 21 to PATH.'
}

$zipJar = Join-Path $PSScriptRoot 'spa-manager.jar'
$builtJar = Join-Path $PSScriptRoot 'target/spa-manager-1.0.0.jar'
if ((Test-Path -LiteralPath $zipJar -PathType Leaf) -and -not $Rebuild -and
    -not (Test-Path -LiteralPath $builtJar -PathType Leaf)) {
    $jar = $zipJar
} else {
    $jar = $builtJar
}
if ($Rebuild -or -not (Test-Path -LiteralPath $jar -PathType Leaf)) {
    $maven = Get-Command mvn -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $maven) {
        throw 'Maven was not found. Add Maven to PATH or place the archive JAR (spa-manager.jar) next to this script.'
    }
    Push-Location -LiteralPath $PSScriptRoot
    try {
        & $maven.Source package
        if ($LASTEXITCODE -ne 0) {
            throw "Maven build failed (exit code $LASTEXITCODE)."
        }
    } finally {
        Pop-Location
    }
    if (-not (Test-Path -LiteralPath $jar -PathType Leaf)) {
        throw "The build did not produce $jar."
    }
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
try {
    $listener.Start()
} catch [System.Net.Sockets.SocketException] {
    throw "Port $Port is unavailable. Stop the running server (including an IntelliJ run) or use -Port 8081."
} finally {
    $listener.Stop()
}

$startInfo = [System.Diagnostics.ProcessStartInfo]::new()
$startInfo.FileName = $java.Source
$startInfo.Arguments = '-jar "' + $jar + '"'
$startInfo.WorkingDirectory = $PSScriptRoot
$startInfo.UseShellExecute = $false
$startInfo.EnvironmentVariables['SPA_PORT'] = [string]$Port
$startInfo.EnvironmentVariables['SPA_BIND_ADDRESS'] = '127.0.0.1'
if ($Database) {
    $startInfo.EnvironmentVariables['SPA_DB_URL'] = "jdbc:postgresql://localhost:5432/$Database"
}
if (-not $env:SPA_DEMO) {
    $startInfo.EnvironmentVariables['SPA_DEMO'] = 'true'
}
if (-not (Test-Path Env:SPA_DB_PASSWORD)) {
    $password = Read-Host 'PostgreSQL password' -AsSecureString
    try {
        $startInfo.EnvironmentVariables['SPA_DB_PASSWORD'] = [System.Net.NetworkCredential]::new('', $password).Password
    } finally {
        $password.Dispose()
    }
}

$url = "http://127.0.0.1:$Port"
Write-Host "Starting SPA Salon at $url"
$server = [System.Diagnostics.Process]::Start($startInfo)
$startInfo.EnvironmentVariables.Remove('SPA_DB_PASSWORD')
try {
    $ready = $false
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    while ($timer.Elapsed.TotalSeconds -lt 90 -and -not $server.HasExited) {
        try {
            $csrf = Invoke-RestMethod -Uri "$url/api/csrf" -TimeoutSec 2
            if ($csrf.headerName -and $csrf.token) {
                $ready = $true
                break
            }
        } catch {
            # Spring Boot may still be starting.
        }
        Start-Sleep -Milliseconds 500
    }

    if ($server.HasExited) {
        throw "SPA Salon exited before startup (exit code $($server.ExitCode)). See the Java log above."
    }
    if (-not $ready) {
        throw 'SPA Salon did not respond within 90 seconds. See the Java log above.'
    }

    Write-Host "SPA Salon is ready at $url. Press Ctrl+C to stop."
    if (-not $NoBrowser) {
        try {
            Start-Process $url
        } catch {
            Write-Warning "Open $url in your browser."
        }
    }
    while (-not $server.WaitForExit(500)) {
        # Keep the PowerShell session responsive to Ctrl+C.
    }
    if ($server.ExitCode -ne 0) {
        throw "SPA Salon exited with code $($server.ExitCode). See the Java log above."
    }
} finally {
    if (-not $server.HasExited) {
        Stop-Process -Id $server.Id -ErrorAction SilentlyContinue
    }
    $server.Dispose()
}
