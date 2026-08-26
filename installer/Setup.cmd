@echo off
setlocal
title Business Central MCP Proxy Stable Setup
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Install-BCMCPProxyStable.ps1"
if errorlevel 1 pause

