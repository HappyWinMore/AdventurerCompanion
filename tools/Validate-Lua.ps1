# Adventurer Companion
# Copyright (c) 2026 HappyWinMore
# All rights reserved.
#
# Validate all Lua source files using Lua 5.1.

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

$passed = 0
$failed = 0

if (-not (Get-Command luac -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: Lua compiler not found." -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "Adventurer Companion - Lua Validation" -ForegroundColor Cyan
Write-Host "====================================="
luac -v
Write-Host ""

$files = Get-ChildItem -Path $root -Recurse -Filter *.lua -File |
    Sort-Object FullName

foreach ($file in $files) {
    $relative = $file.FullName.Substring($root.Length + 1)

    luac -p $file.FullName

    if ($LASTEXITCODE -eq 0) {
        Write-Host "PASS: $relative" -ForegroundColor Green
        $passed++
    } else {
        Write-Host "FAIL: $relative" -ForegroundColor Red
        $failed++
    }
}

Write-Host ""
Write-Host "====================================="
Write-Host "Total files : $($passed + $failed)"
Write-Host "Passed      : $passed" -ForegroundColor Green
Write-Host "Failed      : $failed" -ForegroundColor Red
Write-Host "====================================="

if ($failed -gt 0 -or $passed -eq 0) {
    exit 1
}

Write-Host "All Lua files validated successfully." -ForegroundColor Green
exit 0