@echo off
REM ========================================
REM Wazuh Agent IDS/IPS Installation
REM Windows Endpoint Security
REM ========================================

echo.
echo ================================================
echo  Wazuh Agent IDS/IPS Installation
echo  Windows Security Endpoint
echo ================================================
echo.

REM Admin-Rechte prüfen
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo [FEHLER] Dieses Script benoetigt Administrator-Rechte!
    echo Rechtsklick auf die .bat Datei -^> "Als Administrator ausfuehren"
    pause
    exit /b 1
)

echo [OK] Administrator-Rechte vorhanden
echo.

REM Konfiguration
set WAZUH_VERSION=4.7.1
set WAZUH_MANAGER=192.168.1.10
set AGENT_NAME=%COMPUTERNAME%
set DOWNLOAD_URL=https://packages.wazuh.com/4.x/windows/wazuh-agent-%WAZUH_VERSION%-1.msi

echo ================================================
echo Konfiguration:
echo ================================================
echo Wazuh Version: %WAZUH_VERSION%
echo Manager IP: %WAZUH_MANAGER%
echo Agent Name: %AGENT_NAME%
echo Download URL: %DOWNLOAD_URL%
echo.
echo WICHTIG: Stelle sicher dass der Wazuh Manager
echo unter %WAZUH_MANAGER% erreichbar ist!
echo.
set /p CONTINUE="Fortfahren? (J/N): "
if /i not "%CONTINUE%"=="J" (
    echo Installation abgebrochen.
    pause
    exit /b 0
)

REM Download-Verzeichnis erstellen
set TEMP_DIR=%TEMP%\wazuh_install
if not exist "%TEMP_DIR%" mkdir "%TEMP_DIR%"
cd /d "%TEMP_DIR%"

echo.
echo ================================================
echo Schritt 1: Wazuh Agent herunterladen
echo ================================================
echo.

REM Download mit PowerShell
powershell -Command "& {[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -Uri '%DOWNLOAD_URL%' -OutFile 'wazuh-agent.msi'}"

if not exist "wazuh-agent.msi" (
    echo [FEHLER] Download fehlgeschlagen!
    echo Bitte manuell herunterladen von:
    echo %DOWNLOAD_URL%
    pause
    exit /b 1
)

echo [OK] Download erfolgreich

echo.
echo ================================================
echo Schritt 2: Wazuh Agent installieren
echo ================================================
echo.

REM Installation mit MSI
msiexec.exe /i wazuh-agent.msi /q WAZUH_MANAGER="%WAZUH_MANAGER%" WAZUH_AGENT_NAME="%AGENT_NAME%" WAZUH_REGISTRATION_SERVER="%WAZUH_MANAGER%"

if %errorLevel% neq 0 (
    echo [FEHLER] Installation fehlgeschlagen!
    pause
    exit /b 1
)

echo [OK] Wazuh Agent installiert

REM Warte kurz damit der Service sich registriert
timeout /t 5 /nobreak >nul

echo.
echo ================================================
echo Schritt 3: Active Response konfigurieren
echo ================================================
echo.

REM Backup der Original-Config
copy "C:\Program Files (x86)\ossec-agent\ossec.conf" "C:\Program Files (x86)\ossec-agent\ossec.conf.backup" >nul 2>&1

REM Active Response Konfiguration hinzufügen
powershell -Command "& {$config = Get-Content 'C:\Program Files (x86)\ossec-agent\ossec.conf' -Raw; if ($config -notmatch 'active-response') {$activeResponse = @'`n  <!-- Active Response Configuration -->`n  <active-response>`n    <disabled>no</disabled>`n    <command>firewall-drop</command>`n    <location>local</location>`n    <level>6</level>`n    <timeout>600</timeout>`n  </active-response>`n'@; $config = $config -replace '(</ossec_config>)', ($activeResponse + '`n$1'); Set-Content 'C:\Program Files (x86)\ossec-agent\ossec.conf' -Value $config}}"

echo [OK] Active Response aktiviert

echo.
echo ================================================
echo Schritt 4: Syscheck (FIM) konfigurieren
echo ================================================
echo.

REM File Integrity Monitoring erweitern
powershell -Command "& {$config = Get-Content 'C:\Program Files (x86)\ossec-agent\ossec.conf' -Raw; if ($config -notmatch 'C:\\Users') {$syscheck = @'`n    <!-- Additional Directories -->`n    <directories check_all=\"yes\" realtime=\"yes\">C:\\Users</directories>`n    <directories check_all=\"yes\" realtime=\"yes\">C:\\Program Files</directories>`n    <directories check_all=\"yes\" realtime=\"yes\">C:\\Windows\\System32\\drivers</directories>`n'@; $config = $config -replace '(</syscheck>)', ($syscheck + '`n  $1'); Set-Content 'C:\Program Files (x86)\ossec-agent\ossec.conf' -Value $config}}"

echo [OK] File Integrity Monitoring erweitert

echo.
echo ================================================
echo Schritt 5: Wazuh Agent starten
echo ================================================
echo.

REM Service starten
net start WazuhSvc

if %errorLevel% neq 0 (
    echo [FEHLER] Service konnte nicht gestartet werden!
    pause
    exit /b 1
)

echo [OK] Wazuh Agent Service gestartet

echo.
echo ================================================
echo Schritt 6: Verbindung prüfen
echo ================================================
echo.

timeout /t 10 /nobreak >nul

REM Agent-Status prüfen
"C:\Program Files (x86)\ossec-agent\agent-auth.exe" -m %WAZUH_MANAGER%

echo.
echo ================================================
echo Installation abgeschlossen!
echo ================================================
echo.
echo Wazuh Agent wurde erfolgreich installiert.
echo.
echo Naechste Schritte:
echo 1. Auf dem Wazuh Manager die Agent-Registrierung pruefen
echo 2. Im Wazuh Dashboard den Agent suchen (%AGENT_NAME%)
echo 3. Alerts in Echtzeit ueberwachen
echo.
echo Konfigurationsdatei:
echo C:\Program Files (x86)\ossec-agent\ossec.conf
echo.
echo Logs:
echo C:\Program Files (x86)\ossec-agent\ossec.log
echo.
echo Service-Verwaltung:
echo net stop WazuhSvc    - Service stoppen
echo net start WazuhSvc   - Service starten
echo net restart WazuhSvc - Service neustarten
echo.
echo Weitere Infos: https://documentation.wazuh.com/
echo.

REM Cleanup
cd /d %USERPROFILE%
rmdir /s /q "%TEMP_DIR%" >nul 2>&1

pause
