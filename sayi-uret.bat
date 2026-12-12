@echo off
chcp 65001 >nul
cd /d "%~dp0pipeline"
if not exist .venv\Scripts\python.exe (
  echo Ilk kurulum yapiliyor...
  python -m venv .venv || goto hata
  .venv\Scripts\python -m pip install -q -r requirements.txt || goto hata
)
.venv\Scripts\python build_issue.py || goto hata
echo.
echo Sayi hazir. Uygulamayi acabilir ya da yenileyebilirsin.
pause
exit /b 0
:hata
echo.
echo Sayi uretilemedi. Yukaridaki satirlara bak.
pause
exit /b 1
