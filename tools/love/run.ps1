# 게임 실행(콘솔 창 포함). 사용: powershell -ExecutionPolicy Bypass -File tools/love/run.ps1 [--test | --shot [--only 이름,이름] | --practice]
# --practice: 연습 모드(저장 안 함). 화면 아래 단추 또는 Q·E(동물)·1~4(새끼·성체·왕·영수)
# --shot: 장면을 셋으로 나눠 한꺼번에 찍는다(main.lua --part). --only를 붙이면 그 이름으로 시작하는 장면만 10초쯤에 찍는다
$love = "C:\Program Files\LOVE\lovec.exe"
$game = Join-Path $PSScriptRoot "..\..\PaljakiwiLove"
if (($args -contains "--shot") -and -not ($args -contains "--only")) {
  [Console]::OutputEncoding = [Text.Encoding]::UTF8
  $n = 3; $jobs = @()
  for ($i = 1; $i -le $n; $i++) {
    $out = [IO.Path]::GetTempFileName()
    $p = Start-Process $love -ArgumentList "`"$game`" --shot --part $i/$n" -RedirectStandardOutput $out -NoNewWindow -PassThru
    $null = $p.Handle                              # 끝난 뒤 ExitCode를 읽으려면 먼저 잡아 둔다
    $jobs += @{ p = $p; out = $out }
  }
  $bad = 0; $seen = @{}
  foreach ($j in $jobs) {
    $j.p.WaitForExit(); if ($j.p.ExitCode -ne 0) { $bad = 1; "오류: 장면 몫 하나가 끝까지 못 갔다(종료 $($j.p.ExitCode))" }
    foreach ($line in [IO.File]::ReadAllLines($j.out, [Text.Encoding]::UTF8)) { if (-not $seen[$line]) { $seen[$line] = 1; $line } }
    Remove-Item $j.out
  }
  exit $bad
}
& $love $game @args
exit $LASTEXITCODE
