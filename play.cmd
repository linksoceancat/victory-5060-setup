@echo off
rem VIctory-NVIDIA on an 8 GB NVIDIA card (RTX 5060 Laptop measured).
rem Usage:  play.cmd "D:\path\to\game_scarlett_master.exe"
rem    or set VICTORY_GAME_DIR and run with no argument.
rem Requires victory.exe in this folder (from the VIctory-NVIDIA release) and
rem the NVIDIA DLSS files: run `victory.exe get-dlss` once.

setlocal EnableExtensions DisableDelayedExpansion

if not "%~1"=="" set "VICTORY_GAME_DIR=%~dp1"
if not defined VICTORY_GAME_DIR (
  echo Pass the path to your copy's game_scarlett_master.exe, or set VICTORY_GAME_DIR.
  exit /b 2
)
set "GAME=%~1"
if not defined GAME set "GAME=%VICTORY_GAME_DIR%\game_scarlett_master.exe"
if not exist "%GAME%" (
  echo game_scarlett_master.exe not found: "%GAME%"
  exit /b 2
)
if not exist "%~dp0victory.exe" (
  echo victory.exe is not beside this script.
  exit /b 2
)

rem --- untested next lever (README 6.3) --------------------------------------
rem LEVELS_ON_DEMAND allocates only the mip levels the game actually holds;
rem upstream reports 2.2-3.0 GB saved. Off by default: not yet measured on this
rem card. Remove "rem " below to A/B it against the working configuration.
rem set "EXTRA=--set VICTORY_LEVELS_ON_DEMAND=1"

rem --- the working 8 GB configuration ---------------------------------------
rem THIN=0 is what makes a 3D picture; ASYNC_SUBMIT=1 is what frame generation
rem needs while THIN=0; ALIAS_TARGETS=0 removes the coloured sparkle on
rem reflections (upstream issue #1976); RAYMISS_KEEP=1 gives reflection rays a
rem miss path; INDIRECT_MERGE=1 joins indirect draws (2,400 -> 1,500
rem executions a frame); FRAMEGEN_ROOM_RESERVE + TEXTURE_ROOM_PERCENT=75 +
rem CARD_ROOM_FOR_TARGETS_MB=768 keep frame generation inside an 8 GB card,
rem which otherwise overruns to 10 GB in a lit night scene and drops to 5 fps.
"%~dp0victory.exe" play "%GAME%" ^
  --series-s --dlss performance --framegen 2 --fps 30 ^
  --set VICTORY_THIN=0 ^
  --set VICTORY_JOIN_PARTS=1 ^
  --set VICTORY_ASYNC_SUBMIT=1 ^
  --set VICTORY_RAYMISS_KEEP=1 ^
  --set VICTORY_PROMPTS=gamepad ^
  --set VICTORY_ALIAS_TARGETS=0 ^
  --set VICTORY_FRAMEGEN_ROOM_RESERVE=1 ^
  --set VICTORY_TITLE_FPS=59 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=75 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=768 ^
  --set VICTORY_SAMPLED_EVICT=1 ^
  --set VICTORY_INDIRECT_MERGE=1 ^
  %EXTRA%

exit /b %errorlevel%

