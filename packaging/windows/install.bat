@echo off
rem Installer DZECK Windows (pembungkus install.ps1).
rem Binary native Windows belum terbukti; lihat README-WINDOWS.md.
powershell -ExecutionPolicy Bypass -File "%~dp0install.ps1"
pause
