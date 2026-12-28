@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
REM =====================================================================
REM Yurt Yonetim Sistemi - SQL kurulum betigi (Windows)
REM Kullanim:  Kurulum.bat                  -> .\SQLEXPRESS, Windows kimligi
REM            Kurulum.bat "SUNUCU\ORNEK"   -> baska sunucu
REM Gereken : sqlcmd (SQL Server ile veya "SQL Server Command Line Utilities" ile gelir)
REM Her dosyanin ciktisi ekranda gorunur VE kurulum_log.txt dosyasina yazilir.
REM Hata olursa pencere KAPANMAZ; hatayi okuyabilirsiniz.
REM =====================================================================
set SUNUCU=%~1
if "%SUNUCU%"=="" set SUNUCU=.\SQLEXPRESS
cd /d "%~dp0"
set LOG=%~dp0kurulum_log.txt
echo Kurulum basladi: %date% %time% > "%LOG%"
echo Sunucu: %SUNUCU%
echo Sunucu: %SUNUCU% >> "%LOG%"

echo DIKKAT: YurtYonetimDB icindeki proje tablolari SILINIP yeniden kurulacak.
echo Saklamak istediginiz kayit varsa H secin.
REM E onaydir. H secildiginde hicbir SQL dosyasi calistirilmaz.
choice /C EH /N /M "Ornek veriyi bastan kurmak istiyor musunuz? [E/H] "
if not "%errorlevel%"=="1" exit /b 1

for %%F in (01_Veritabani.sql 02_Tablolar.sql 03_OrnekVeriler.sql 05_StoredProcedures.sql 06_Triggers.sql 09_Goruntuler.sql) do (
    echo.
    echo --- %%F calistiriliyor ...
    echo --- %%F >> "%LOG%"
    REM -E Windows oturumunu kullanir, -b SQL hatasinda hata kodu dondurur.
    sqlcmd -S "%SUNUCU%" -E -C -I -b -f 65001 -i "%%F" > "%TEMP%\yurt_sqlcmd.txt" 2>&1
    set HATA=!errorlevel!
    type "%TEMP%\yurt_sqlcmd.txt"
    type "%TEMP%\yurt_sqlcmd.txt" >> "%LOG%"
    if not "!HATA!"=="0" (
        echo.
        echo HATA: %%F calisirken sorun olustu. Kurulum DURDURULDU.
        echo Ayrintilar icin kurulum_log.txt dosyasina bakin.
        pause
        exit /b 1
    )
)
echo.
echo KURULUM TAMAM. Simdi SSMS'te Kurulum_Kontrol.sql ve 08_Testler.sql dosyalarini calistirin.
pause
endlocal
