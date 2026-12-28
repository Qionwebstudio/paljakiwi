-- LÖVE 설정. 화면 방향은 아직 미정(docs/CONCEPT.md)이라 우선 세로 720×1280 기준으로 둔다.
function love.conf(t)
  t.identity = "paljakiwi"          -- 저장 폴더 이름(%APPDATA%/LOVE/paljakiwi)
  t.version = "11.5"
  t.console = false
  t.externalstorage = false

  t.window.title = "팔자키우기"
  t.window.width = 405              -- PC 창은 절반 크기(게임 좌표는 main.lua의 VIEW_W×VIEW_H)
  t.window.height = 720
  t.window.resizable = true
  t.window.vsync = 1
  t.window.highdpi = true

  -- 쓰지 않는 모듈은 꺼서 메모리를 아낀다
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false

  -- 확인용 실행은 창을 보이지 않는다: 시험은 창 없이, 스크린샷은 화면 밖에서
  for _, a in ipairs(arg or {}) do
    if a == "--test" then t.modules.window, t.modules.graphics, t.modules.audio = false, false, false end
    if a == "--shot" then t.window.x, t.window.y, t.window.borderless = -5000, -5000, true end
  end
end
