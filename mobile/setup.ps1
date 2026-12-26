$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Install Flutter and add its bin directory to PATH first. See README.md.' }
function Invoke-ApexCheck {
    param([string]$CommandName, [string[]]$Arguments)
    & $CommandName @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$CommandName $Arguments failed. Review the output above." }
}
Invoke-ApexCheck 'flutter' @('doctor','-v')
Invoke-ApexCheck 'flutter' @('pub','get')
Invoke-ApexCheck 'dart' @('tool/check.dart')
Invoke-ApexCheck 'flutter' @('analyze')
Invoke-ApexCheck 'flutter' @('test')
Invoke-ApexCheck 'flutter' @('devices')
Write-Host 'When your phone appears, run flutter run in the mobile directory.'
