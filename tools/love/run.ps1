# 게임 실행(콘솔 창 포함). 사용: powershell -ExecutionPolicy Bypass -File tools/love/run.ps1 [--test | --shot | --practice]
# --practice: 연습 모드(저장 안 함). 화면 아래 단추 또는 Q·E(동물)·1~4(새끼·성체·왕·영수)
$love = "C:\Program Files\LOVE\lovec.exe"
& $love (Join-Path $PSScriptRoot "..\..\PaljakiwiLove") @args
exit $LASTEXITCODE
