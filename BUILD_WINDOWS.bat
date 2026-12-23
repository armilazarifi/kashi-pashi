@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
pushd "%~dp0" || (echo Cannot open project directory. & pause & exit /b 1)
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "ENGINE=%CD%\Godot_v4.3-stable_win64.exe"
if not exist "%ENGINE%" set "ENGINE=%CD%\Godot\Godot_v4.3-stable_win64.exe"
if not exist "%ENGINE%" set "ENGINE=%GODOT43%"
>build.log echo Kashi - Windows x86-64 release
if not exist "%PS%" goto no_ps
if not defined ENGINE goto no_engine
if not exist "%ENGINE%" goto no_engine
if not exist project.godot goto fail
if not exist build mkdir build
if not exist build\.gdignore type nul >build\.gdignore
if not exist dist\Separate mkdir dist\Separate
if not exist dist\.gdignore type nul >dist\.gdignore
echo Checking official Windows release template...
"%PS%" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $folder=Join-Path $env:APPDATA 'Godot\export_templates\4.3.stable'; $exe=Join-Path $folder 'windows_release_x86_64.exe'; $hash='66b26ad96df7458ea917b632a73ac7c88bb058db24dbd11a457fd50435ab7b13'; if(!(Test-Path -LiteralPath $exe)){ $archive=Join-Path $pwd 'Godot_v4.3-stable_export_templates.tpz'; if(!(Test-Path -LiteralPath $archive)){throw 'Missing Godot_v4.3-stable_export_templates.tpz. Download the official 4.3 stable export templates and place the .tpz file beside this script.'}; Add-Type -AssemblyName System.IO.Compression.FileSystem; $zip=[IO.Compression.ZipFile]::OpenRead($archive); try { $entry=$zip.GetEntry('templates/windows_release_x86_64.exe'); if(!$entry -or $entry.Length -ne 84214784){throw 'Wrong export template archive'}; $tmp=Join-Path $pwd 'build\release.tmp'; [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$tmp,$true); if((Get-FileHash -LiteralPath $tmp).Hash -ne $hash){throw 'Template SHA256 mismatch'}; [IO.Directory]::CreateDirectory($folder) | Out-Null; [IO.File]::Copy($tmp,$exe); [IO.File]::Delete($tmp) } finally {$zip.Dispose()} }; if((Get-FileHash -LiteralPath $exe).Hash -ne $hash){throw 'Existing template is not the official 4.3 stable release. Reinstall the official 4.3 stable export templates.'}; Write-Output 'Release template SHA256 OK'" >>build.log 2>&1
if errorlevel 1 goto fail
set "ARGS=--editor --path . --import"
call :stage import 240 "Godot Engine v4.3.stable.official.77dcf97d8"
if errorlevel 1 goto fail
set "ARGS=--path . --script res://tests/smoke.gd"
call :stage smoke 100 "Kashi smoke OK"
if errorlevel 1 goto fail
set "ARGS=--path . --script res://tests/pipeline.gd"
call :stage pipeline 75 "Kashi pipeline OK 3010"
if errorlevel 1 goto fail
set "ARGS=--path . --script res://tests/metrics.gd"
call :stage metrics 60 "Kashi metrics OK"
if errorlevel 1 goto fail
set "ARGS=--path . --script res://tests/guidance.gd"
call :stage guidance 60 "Kashi guidance OK"
if errorlevel 1 goto fail
for %%F in (build\Kashi.exe build\Separate.exe build\Separate.pck) do if exist "%%F" del /q "%%F"
for %%F in (build\Kashi.exe build\Separate.exe build\Separate.pck) do if exist "%%F" goto fail
set "ARGS=--path . --export-release @Windows Desktop@ build/Kashi.exe"
call :stage embedded 300 "savepack: end"
if errorlevel 1 goto fail
set "ARGS=--path . --export-release @Windows Separate@ build/Separate.exe"
call :stage separate 300 "savepack: end"
if errorlevel 1 goto fail
"%PS%" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; foreach($file in 'build\Kashi.exe','build\Separate.exe'){ $reader=[IO.BinaryReader]::new([IO.File]::OpenRead((Join-Path $pwd $file))); try { if($reader.ReadUInt16() -ne 0x5A4D){throw 'Missing MZ'}; $reader.BaseStream.Position=60; $reader.BaseStream.Position=$reader.ReadUInt32(); if($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne 0x8664){throw 'Invalid x64 PE'}; if($file -like '*Kashi.exe'){$reader.BaseStream.Position=$reader.BaseStream.Length-4; if($reader.ReadUInt32() -ne 0x43504447){throw 'Missing embedded pack'}} } finally {$reader.Close()} }; if((Get-Item -LiteralPath 'build\Separate.pck').Length -lt 1000000){throw 'Missing game data'}; Copy-Item -LiteralPath 'build\Kashi.exe' -Destination 'dist\Kashi.exe' -Force; Copy-Item -LiteralPath 'build\Separate.exe' -Destination 'dist\Separate\Kashi.exe' -Force; Copy-Item -LiteralPath 'build\Separate.pck' -Destination 'dist\Separate\Kashi.pck' -Force; foreach($d in 'dist','dist\Separate'){Copy-Item -LiteralPath 'licenses\Godot-Licenses.txt' -Destination $d -Force; Copy-Item -LiteralPath 'assets\fonts\LICENSE.txt' -Destination (Join-Path $d 'Noto-License.txt') -Force}; Get-FileHash -LiteralPath 'dist\Kashi.exe' | Format-List" >>build.log 2>&1
if errorlevel 1 goto fail
echo SUCCESS: "%CD%\dist\Kashi.exe"
>>build.log echo SUCCESS: "%CD%\dist\Kashi.exe"
popd
pause
exit /b 0

:stage
set "STEP=%~1"
set "LIMIT=%~2"
set "MARKER=%~3"
echo Running %STEP% ...
>>build.log echo === %STEP% ===
"%PS%" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $q=[char]34; $log=Join-Path $pwd ('build\'+$env:STEP+'.log'); if(Test-Path -LiteralPath $log){Remove-Item -LiteralPath $log}; $arg='--headless --log-file '+$q+$log+$q+' '+$env:ARGS.Replace([char]64,$q); $p=Start-Process -FilePath $env:ENGINE -WorkingDirectory $pwd.Path -ArgumentList $arg -NoNewWindow -PassThru -RedirectStandardOutput 'build\stdout.log' -RedirectStandardError 'build\stderr.log'; $handle=$p.Handle; if(!$p.WaitForExit(1000*[int]$env:LIMIT)){$p.Kill(); throw 'Godot timed out'}; $p.WaitForExit(); $text=Get-Content -LiteralPath $log -Raw -Encoding UTF8; $err=Get-Content -LiteralPath 'build\stderr.log' -Raw -Encoding UTF8; Write-Output $text; Write-Output $err; Write-Output ('Exit '+$p.ExitCode); if($p.ExitCode -ne 0 -or !$text.Contains('v4.3.stable.official.77dcf97d8') -or !$text.Contains($env:MARKER) -or ($text+$err) -match 'ERROR:|SCRIPT ERROR|FATAL:'){throw 'Failed stage or wrong Godot version. Use official 4.3 stable.'}" >>build.log 2>&1
exit /b %errorlevel%

:no_engine
>>build.log echo Missing Godot_v4.3-stable_win64.exe. Download Godot 4.3 stable and extract it beside BUILD_WINDOWS.bat.
goto fail
:no_ps
>>build.log echo Windows PowerShell 5.1 is required.
:fail
type build.log
echo Build stopped. See "%CD%\build.log"
popd
pause
exit /b 1
