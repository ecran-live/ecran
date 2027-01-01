# Windows' own word on a program that was signed: that its signature holds
# to an authority Windows knows, and carries a time from a clock of its own.
#
#   powershell -ExecutionPolicy Bypass -File tools/signed.ps1 <a program>
#
# Run by the release's workflow over each file Microsoft signed
# (.github/workflows/release.yml, docs/spec/on-windows.md). A signature
# without a time ends with the certificate it was made with, which lives
# days. Whose the signature is, is not said here: it is read in the file's
# own properties.
param([Parameter(Mandatory = $true)][string]$File)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $File -PathType Leaf)) { Write-Host "signed: $File is no file"; exit 1 }
$signature = Get-AuthenticodeSignature -LiteralPath $File
if ($signature.Status -ne 'Valid') { Write-Host "signed: Windows says of $File`: $($signature.Status)"; exit 1 }
if ($null -eq $signature.TimeStamperCertificate) { Write-Host "signed: the signature on $File carries no time"; exit 1 }
Write-Host "signed: Windows takes the signature on $(Split-Path -Leaf $File), and it carries a time"
