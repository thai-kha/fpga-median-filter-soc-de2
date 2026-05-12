@echo off
setlocal
set "ROOT=%~dp0.."
set "QUARTUS_BIN=C:\altera\13.0sp1\quartus\bin64"
"%QUARTUS_BIN%\quartus_pgm.exe" -m jtag -o "p;%ROOT%\output_files\Median.sof"
endlocal
