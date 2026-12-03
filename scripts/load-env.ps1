# Loads the variables from your .env file into the current PowerShell window,
# so that dbt (which does not read .env itself) can connect to the database.
#
# Usage, from the project root:   . .\scripts\load-env.ps1
# The dot and the space at the start matter.

$envFile = Join-Path $PSScriptRoot "..\.env"

if (-not (Test-Path $envFile)) {
    Write-Host "No .env file found at $envFile" -ForegroundColor Red
    return
}

Get-Content $envFile | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
        $name, $value = $line.Split("=", 2)
        Set-Item -Path "env:$($name.Trim())" -Value $value.Trim()
    }
}

Write-Host "Loaded variables from .env" -ForegroundColor Green
