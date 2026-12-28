# 게임 실행(콘솔 창 포함). 사용: powershell -ExecutionPolicy Bypass -File tools/love/run.ps1 [--test | --shot]
$love = "C:\Program Files\LOVE\lovec.exe"
& $love (Join-Path $PSScriptRoot "..\..\PaljakiwiLove") @args
exit $LASTEXITCODE
