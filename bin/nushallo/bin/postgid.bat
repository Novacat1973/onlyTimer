rem echo off
REM !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

REM adjust to your needs 



set SystemRoot=C:\WINDOWS
set NUSHALLOHOME=%1
REM --------------------------------------------------
REM  settings for GID
REM --------------------------------------------------

REM if you are using a license sever enter host name below

set TLMHOST=frey

REM if you are using another version of gid adjust to your needs

set GID904HOME=C:\Programme\GiD\GiD 9.0.4

set GIDEXE=%GID904HOME%\gid.exe


REM finally, start Gid


"%GIDEXE%" 
