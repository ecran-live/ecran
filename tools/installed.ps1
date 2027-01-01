# What a Windows machine installs the server from, installed: a release's
# setup, out of a release that tools/release.sh built into a folder, opened
# with nobody to ask, started as a sign-in starts it, installed again over
# itself, installed once more by the app itself on the server's word, and
# taken away as Windows' own list of what is installed takes it away, each
# held to what docs/spec/on-windows.md says of it.
#
#   powershell -ExecutionPolicy Bypass -File tools/installed.ps1 <folder> [signed]
#
# With the word `signed`, which the release's run says where Microsoft signed
# the setup, it holds that Windows takes that signature; without it, that
# nobody signed the setup.
#
# IT CHANGES THE MACHINE IT RUNS ON: it installs the server for whoever runs
# it, tells the firewall of it, ends every Ecran Server that runs there, and
# removes it again. It is for a machine that is thrown away afterwards, which
# is the CI's; nobody runs it on a machine they keep a server on.
#
# The server it starts listens as an installed one does. The machine it runs
# on is in a network that is nobody's home, behind the firewall's rule.
param([Parameter(Mandatory = $true)][string]$Folder, [string]$Signature = '')
$ErrorActionPreference = 'Stop'

# What stands, said when a thing is not so: the machine is thrown away, and
# nobody can look at it after. What runs of Ecran Server and since when, what
# is in its folder of programs and when it was written, and what the app kept
# of the server's lines and of its own.
function Stands {
  if (-not $programs) { return }
  try {
    Write-Host "    what runs of it, at $((Get-Date).ToString('HH:mm:ss.fff')):"
    Get-Process | Where-Object { $_.Name -like 'Ecran Server*' -or $_.Name -like 'ecran-server*' } | ForEach-Object {
      $since = '?'
      try { $since = $_.StartTime.ToString('HH:mm:ss.fff') } catch { }
      Write-Host "      $($_.Name), $($_.Id), since $since, from $($_.Path)"
    }
    Write-Host "    what is there of it:"
    foreach ($file in @($app, $server, $fetched)) {
      if (-not $file) { continue }
      if (Test-Path $file) {
        $is = Get-Item $file
        Write-Host "      $file, $($is.Length) bytes, written $($is.LastWriteTime.ToString('HH:mm:ss.fff'))"
      } else { Write-Host "      $file is not there" }
    }
    Write-Host "    what the app kept:"
    if ($written -and (Test-Path $written)) { Get-Content $written -Tail 40 | ForEach-Object { Write-Host "      $_" } }
  } catch { Write-Host "    $_" }
}
function Die($what) { Stands; Write-Host "installed: $what"; exit 1 }
# Held says what is so, or ends everything with what is not.
function Held($what, [scriptblock]$check) {
  $is = $false
  try { $is = [bool](& $check) } catch { Write-Host "    $_" }
  if ($is) { Write-Host "  so: $what" } else { Die "NOT so: $what" }
}
# Until waits for a thing to be so, for so many seconds at the most.
function Until([scriptblock]$check, $seconds = 20) {
  for ($i = 0; $i -lt $seconds * 4; $i++) {
    try { if (& $check) { return $true } } catch { }
    Start-Sleep -Milliseconds 250
  }
  return $false
}
function Sum($file) { (Get-FileHash -Algorithm SHA256 $file).Hash.ToLower() }

if (-not (Test-Path $Folder -PathType Container)) { Die "$Folder is no folder: the one a release was built into" }
$list = Get-ChildItem (Join-Path $Folder 'ecran-*.txt') | Select-Object -First 1
if (-not $list) { Die "no list of a release in $Folder" }
$lines = Get-Content $list.FullName
$version = (($lines | Where-Object { $_ -like 'version *' }) -split ' ')[1]
$processor = $env:PROCESSOR_ARCHITEW6432
if (-not $processor) { $processor = $env:PROCESSOR_ARCHITECTURE }
$arch = @{ AMD64 = 'amd64'; ARM64 = 'arm64' }[$processor]
if (-not $arch) { Die "no release is built for $processor" }
function Listed($name) {
  $line = $lines | Where-Object { ($_ -split '  ')[2] -eq $name }
  if (-not $line) { Die "the list does not name $name" }
  ($line -split '  ')[0]
}
$setup = Join-Path $Folder "ecran-server-$version-windows-$arch-setup.exe"
$listedSetup = Listed "ecran-server-$version-windows-$arch-setup.exe"
$listedServer = Listed "ecran-server-$version-windows-$arch.exe"

$name = 'Ecran Server'
$programs = Join-Path $env:LOCALAPPDATA "Programs\$name"
$app = Join-Path $programs "$name.exe"
$server = Join-Path $programs 'ecran-server.exe'
$kept = Join-Path $env:LOCALAPPDATA $name
$records = Join-Path $kept 'records'
$written = Join-Path $kept 'server.log'
$shortcut = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\$name.lnk"
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$listKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\live.ecran.server'
$aWord = '^\s+[A-Z2-7]{4}(-[A-Z2-7]{4}){7}\s*$'

function Apps { @(Get-Process | Where-Object { $_.Path -eq $app }) }
function Servers { @(Get-Process | Where-Object { $_.Path -eq $server }) }
function Answers { (Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 'http://127.0.0.1:32726/v1/server').Content -match '"product":"ecran"' }
function AtSignIn { (Get-ItemProperty $runKey -ErrorAction SilentlyContinue).$name }
# The firewall's rules that name the server's program, however it is written.
function Rules {
  @(Get-NetFirewallApplicationFilter | Where-Object { $_.Program -eq $server } | ForEach-Object {
      $rule = $_ | Get-NetFirewallRule
      $from = ($rule | Get-NetFirewallAddressFilter).RemoteAddress -join ','
      "$($rule.DisplayName): $($rule.Direction) $($rule.Action), on $($rule.Profile), from $from, enabled $($rule.Enabled)"
    })
}
$theRule = "${name}: Inbound Allow, on Any, from LocalSubnet, enabled True"
# The setup starts the app as it ends, and the app runs on: the setup alone
# is waited for, and not what it started.
function Install {
  $done = Start-Process $setup -ArgumentList 'install' -PassThru
  $done.Handle | Out-Null
  if (-not $done.WaitForExit(180000)) { Die "the setup did not end" }
  if ($done.ExitCode -ne 0) { Die "the setup ended with $($done.ExitCode)" }
}
function Runs { (Until { @(Apps).Count -eq 1 -and @(Servers).Count -eq 1 -and (Answers) } 30) }

if (@(Apps).Count -gt 0 -or (Test-Path $programs)) { Die "an Ecran Server is installed here already: this is for a machine that is thrown away" }

Write-Host "the setup, opened with nobody to ask:"
Held "the setup is the list's own, byte for byte" { (Sum $setup) -eq $listedSetup }
# A release's setup carries Microsoft's signature, and the release's run
# says so with the word `signed`; one built anywhere else carries nobody's.
if ($Signature -eq 'signed') {
  Held "Windows takes the signature on it, as the docs say of a release's" { (Get-AuthenticodeSignature $setup).Status -eq 'Valid' }
} elseif ($Signature -eq '') {
  Held "nobody signed it, as the docs say of a setup that is no release's" { (Get-AuthenticodeSignature $setup).Status -eq 'NotSigned' }
} else { Die "`"$Signature`" is no word of this script's: nothing, or signed" }
Install
Held "the app and the server are in the person's own folder of programs, and nothing else is" {
  (@(Get-ChildItem $programs | ForEach-Object { $_.Name } | Sort-Object) -join ',') -eq "$name.exe,ecran-server.exe"
}
Held "the server installed is the list's own program, byte for byte" { (Sum $server) -eq $listedServer }
Held "the app installed is the setup itself" { (Sum $app) -eq $listedSetup }
# As Windows' own file manager reads them, for a file's "Details".
Held "Windows reads the app's own words from it" {
  $file = (New-Object -ComObject Shell.Application).Namespace($programs).ParseName("$name.exe")
  $says = $file.ExtendedProperty('System.FileDescription'), $file.ExtendedProperty('System.Software.ProductName'), $file.ExtendedProperty('System.Company')
  Write-Host "    it reads: $($says -join ' | ')"
  $says[0] -eq $name -and $says[1] -eq $name -and $says[2] -eq 'Ecran'
}
Held "Windows' list of what is installed names it, with its version, for this person alone" {
  $line = Get-ItemProperty $listKey
  $line.DisplayName -eq $name -and $line.DisplayVersion -eq $version -and $line.UninstallString -eq "`"$app`" uninstall" -and
  -not (Test-Path 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\live.ecran.server')
}
Held "Windows' own tool lists it" { (Get-Package -ProviderName Programs -Name $name).Version -eq $version }
Held "it opens at sign-in" { (AtSignIn) -eq "`"$app`"" }
# An install goes on where the line could not be written, and says nothing of
# it: what is read here is said, so that a line that is absent is told from
# one that names something else.
Held "the Start menu has its line, which names the app" {
  $there = Test-Path $shortcut
  $names = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut).TargetPath
  Write-Host "    it is there: $there; it names: $names"
  $there -and $names -eq $app
}
Held "the firewall has one rule that names the server: let in, on every kind of network, from the local subnet alone" {
  $rules = @(Rules); $rules | ForEach-Object { Write-Host "    $_" }
  $rules.Count -eq 1 -and $rules[0] -eq $theRule
}
Held "the app runs, the server under it, and the server answers" { Runs }
Held "the server is the app's child, and neither has a window" {
  $child = Get-CimInstance Win32_Process -Filter "ProcessId = $(@(Servers)[0].Id)"
  $child.ParentProcessId -eq @(Apps)[0].Id -and @(Apps)[0].MainWindowHandle -eq 0 -and @(Servers)[0].MainWindowHandle -eq 0
}
Held "its page asks for the word" { (Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 'http://127.0.0.1:32726/').Content -match 'Make this server yours' }
Held "the records are in the folder that stays, and the server made none itself" { Test-Path $records -PathType Container }
Held "what the server wrote is kept for its owner, without the word" {
  Until { (Get-Content $written -Raw) -match 'listens on' } 10 | Out-Null
  $said = Get-Content $written
  ($said -match 'This server has no owner yet').Count -eq 1 -and ($said -match 'the word: handed to the browser, and kept nowhere').Count -eq 1 -and
  ($said -match $aWord).Count -eq 0
}
Held "the browser was handed the server's own page on this machine, the word in its address" {
  Until { @(Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'http://localhost:32726/\?word=[A-Z2-7-]{39}(\s|"|$)' }).Count -ge 1 } 15
}
Held "since the rule was there before the server listened, Windows wrote no rule of its own against it" { @(Rules).Count -eq 1 }

Write-Host "the app, while it runs:"
$first = @(Apps)[0].Id
Start-Process $app
Held "a second one opened beside it ends itself" { (Until { @(Apps).Count -eq 1 } 10) -and @(Apps)[0].Id -eq $first -and @(Servers).Count -eq 1 }
Stop-Process -Id $first -Force
Held "ended by force, it leaves no server behind" { Until { @(Apps).Count -eq 0 -and @(Servers).Count -eq 0 } 10 }
cmd /c "start `"`" $(AtSignIn)"
Held "started as a sign-in starts it, it runs again and the server answers" { Runs }

Write-Host "the setup again, over what is installed:"
Set-Content (Join-Path $records 'a file of the test') 'kept'
Remove-ItemProperty $runKey -Name $name
$before = @(Apps)[0].Id
Install
Held "the one that ran was ended, and one runs again" { (Runs) -and @(Apps)[0].Id -ne $before }
Held "whoever switched opening at sign-in off still has it off" { $null -eq (AtSignIn) }
Held "the records are as they were" { (Get-Content (Join-Path $records 'a file of the test')) -eq 'kept' }
Held "the firewall still has its one rule" { $rules = @(Rules); $rules.Count -eq 1 -and $rules[0] -eq $theRule }
Set-ItemProperty $runKey -Name $name -Value "`"$app`""

Write-Host "a newer version the server fetched, installed by the app on the server's word:"
# The server says that a newer version is fetched only of a real release at
# the real update feed. A stand-in says it here, in the server's place beside
# the installed app (apps/server/windows/cmd/server-standin): what is seen is
# what the app does on the server's lines, with this very release's setup
# under the name of a newer one, where the server keeps a setup it fetched.
if (-not (Get-Command go -ErrorAction SilentlyContinue)) { Die "Go is not on this machine: the stand-in for the server is built with it" }
$newer = '99999.0.0'
$fetched = Join-Path $records "updates\ecran-server-$newer-windows-$arch-setup.exe"
$says = Join-Path $records 'a stand-in says.txt'
Stop-Process -Id @(Apps)[0].Id -Force
Held "the app that ran is ended, and its server with it" { Until { @(Apps).Count -eq 0 -and @(Servers).Count -eq 0 } 10 }
Push-Location (Join-Path $PSScriptRoot '..\apps\server\windows')
& go build -o $server ./cmd/server-standin
$built = $LASTEXITCODE
Pop-Location
if ($built -ne 0) { Die "the stand-in for the server was not built" }
New-Item -ItemType Directory -Force (Split-Path $fetched) | Out-Null
Copy-Item $setup $fetched
Set-Content $says @(
  "ecran-server $version listens on 127.0.0.1:32726",
  "version $newer of the server is fetched, and can be installed; this one is $version",
  "version $newer of the server is to be installed now; this one is $version")
Held "the stand-in is in the server's place" { (Sum $server) -ne $listedServer }
Start-Process $app
Held "the app started the setup that was kept for it, which ended the app and installed over it: the server is the list's own again" {
  Until { (Test-Path $server) -and (Sum $server) -eq $listedServer } 90
}
Held "the setup was not ended with the app that started it: one app runs again, its server under it, and the server answers" { Runs }
Held "what is installed is whole, and is this release" { (Sum $app) -eq $listedSetup -and (Get-ItemProperty $listKey).DisplayVersion -eq $version }
Remove-Item $says
Held "the server that runs is that version, has no use for the setup, and took it away" { Until { -not (Test-Path $fetched) } 150 }
Held "the records are as they were" { (Get-Content (Join-Path $records 'a file of the test')) -eq 'kept' }

function Uninstall {
  $gone = (Get-ItemProperty $listKey).UninstallString
  cmd /c "start `"`" /wait $gone"
}
Write-Host "taken away as Windows' list of what is installed does it:"
Uninstall
Held "no app and no server runs" { Until { @(Apps).Count -eq 0 -and @(Servers).Count -eq 0 } 15 }
Held "the folder of programs is gone" { Until { -not (Test-Path $programs) } 20 }
Held "it opens at no sign-in, and is in neither list" { $null -eq (AtSignIn) -and -not (Test-Path $listKey) -and -not (Test-Path $shortcut) }
Held "no rule of the firewall names the server" { @(Rules).Count -eq 0 }
Held "the records stay" { (Get-Content (Join-Path $records 'a file of the test')) -eq 'kept' }

Write-Host "installed where Windows had written its own rules against the server:"
# What Windows writes when a program first listens and nobody answered its
# question: a rule against it, the program named in small letters.
foreach ($protocol in 'TCP', 'UDP') {
  New-NetFirewallRule -DisplayName 'ecran-server.exe' -Direction Inbound -Action Block -Protocol $protocol -Program $server.ToLower() | Out-Null
}
Held "there are two rules against the server" { @(Rules).Count -eq 2 }
Install
Held "they are taken out, and the one rule that lets devices in stands alone" {
  $rules = @(Rules); $rules | ForEach-Object { Write-Host "    $_" }
  $rules.Count -eq 1 -and $rules[0] -eq $theRule
}
Held "the app runs and the server answers" { Runs }
Uninstall
Held "and all of it is taken away again" {
  (Until { @(Apps).Count -eq 0 -and @(Servers).Count -eq 0 -and -not (Test-Path $programs) } 30) -and @(Rules).Count -eq 0 -and -not (Test-Path $listKey)
}

Write-Host "all of it is so."
