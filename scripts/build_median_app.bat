@echo off
setlocal
for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "NIOS2EDS=C:\altera\13.0sp1\nios2eds"
set "QUARTUS_CYGWIN=C:\altera\13.0sp1\quartus\bin\cygwin\bin"
set "PATH=%QUARTUS_CYGWIN%;%NIOS2EDS%\bin;%NIOS2EDS%\sdk2\bin;%NIOS2EDS%\bin\gnu\H-i686-mingw32\bin;%NIOS2EDS%\bin\cygpath;%PATH%"
if /I "%~1"=="--regen-bsp" (
  nios2-bsp-generate-files --settings="%ROOT%\software\Median_bsp\settings.bsp" --bsp-dir="%ROOT%\software\Median_bsp"
  if errorlevel 1 goto fail
)
cd /d "%ROOT%\software\Median"
make all DISABLE_STACKREPORT=1 ABS_BSP_ROOT=. SPD=system_tb.spd MSIM_SCRIPT=msim_setup.tcl SOPCINFO_FILE=../../system.sopcinfo SOPC_FILE=../../system.sopcinfo
if errorlevel 1 goto fail
endlocal & exit /b 0

:fail
endlocal & exit /b 1
