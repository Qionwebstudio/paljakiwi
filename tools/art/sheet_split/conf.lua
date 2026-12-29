-- 창 없이 도는 그림 변환 도구(LÖVE). 사용법은 main.lua 맨 위
function love.conf(t)
  t.modules.window, t.modules.graphics, t.modules.audio, t.modules.sound = false, false, false, false
  t.identity = "paljakiwi-tool"
end
