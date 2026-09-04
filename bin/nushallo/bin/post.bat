rem echo off
REM !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
REM automatically created during installation 
REM adjust to your needs 
REM make sure that there is no output to stdout! 

REM parameters inherited from the gui are
REM %1 %NUSHALLOHOME%/layouts/nu_shallo.mcr
REM %2 %NUSHALLOHOME%/layouts/*.lay
REM !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

set SystemRoot=C:\WINDOWS
set NUSHALLOHOME=%1
REM --------------------------------------------------
REM  settings for TECPLOT
REM --------------------------------------------------

REM if you are using a license sever enter host name below

set TLMHOST=frey

REM if you are using another version of tecplot adjust to your needs

set TEC360HOME=C:\Programme\Tecplot\Tec360

set PREPLOT=%TEC360HOME%\Bin\preplot.exe

set TECEXE=%TEC360HOME%\Bin\tecplot.exe

REM --------------------------------------------------
REM convert sh2tec.dat to smaller sh2tec.plt
REM --------------------------------------------------

"%PREPLOT%" OUT_TEC/sh2tec.dat > OUT_TEC/hugo.tmp
echo XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
echo "%2 is" %NUSHALLOHOME%/layouts/*.lay
echo %2
copy /Y c:\Programme\nushallo\layouts\*.lay OUT_TEC\

REM finally, start tecplot
REM %1 is %NUSHALLOHOME%/layouts/nu_shallo.mcr

"%TECEXE%" -x -qm c:\Programme\nushallo/layouts/nu_shallo.mcr -showpanel OUT_TEC/2_cp_wav_over.lay > OUT_TEC/hugo.dat
cls
