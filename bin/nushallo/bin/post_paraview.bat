rem echo off
REM !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

REM adjust to your needs 



set SystemRoot=C:\WINDOWS
set NUSHALLOHOME=c:\Programme\nushallo

REM --------------------------------------------------
REM  settings for ParaView
REM --------------------------------------------------

REM if you are using a license sever enter host name below

set TLMHOST=frey

REM if you are using another version of gid adjust to your needs

set POSTEXE=%NUSHALLOHOME%\bin\preplot_paraview.exe

set PARAVIEWHOME=C:\Program Files (x86)\ParaView 3.98.1

set PARAVIEWEXE=%PARAVIEWHOME%\bin\paraview.exe

copy /Y c:\Programme\nushallo\layouts\Layout_2_cp_wav.pvsm .
copy /Y c:\Programme\nushallo\layouts\Layout_3_cp.pvsm .


REM create ParaView state file

"%POSTEXE%"

del Layout_2_cp_wav.pvsm
del Layout_3_cp.pvsm
move /Y 2_cp_wav.pvsm OUT_VTK/
move /Y 3_cp.pvsm OUT_VTK/

REM finally, start ParaView


"%PARAVIEWEXE%" --data-directory=OUT_VTK/ --state=OUT_VTK/2_cp_wav.pvsm


