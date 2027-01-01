-- 낮과 밤 그리기(2026-12-31): 해·달 표시, 남은 시간, 밤에 어두워지는 들판. 규칙은 rules.lua R.isDay·R.skyRate.
-- 땅·장식만 어둡게 하고 동물·체력 막대·숫자는 밝게 둔다. 색을 곱할 뿐이라 픽셀 모양은 그대로다
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local Sky = { dark = nil }
local lg = love.graphics
local NIGHT, GRAY = { .46, .54, .86 }, .55         -- 곱하는 색, 먼저 회색으로 빼는 만큼(금빛 땅이 풀색이 되지 않게)
local tint, sent = { 1, 1, 1 }, -1
local INK = { .09, .08, .12 }
local SUN = { ".....kk.....", "..k..yy..k..", ".kyk.kk.kyk.", "..kkooookk..", "...koyyok...", "kykoyyyyokyk", "kykoyyyyokyk", "...koyyok...", "..kkooookk..", ".kyk.kk.kyk.", "..k..yy..k..", ".....kk....." }
local MOON = { "....kkkk....", "..kkwwwk....", ".kwwwwk.....", ".kwwwk......", "kwwwwk......", "kwwwwk......", "kwwwwwk.....", "kswwwwwkkkk.", ".kswwwwwwwk.", ".kksswwwwk..", "..kkssskkk..", "....kkkk...." }
local sun, moon, sunOff, moonOff, shader
function Sky.load()
  sun = Art.glyph(SUN, { k = INK, y = { 1, .86, .3 }, o = { 1, .62, .2 } })
  moon = Art.glyph(MOON, { k = INK, w = { .93, .92, 1 }, s = { .68, .68, .92 } })
  local a, b = { .36, .35, .42 }, { .5, .49, .56 }          -- 때가 아닐 때: 회색
  sunOff = Art.glyph(SUN, { k = INK, y = b, o = a })
  moonOff = Art.glyph(MOON, { k = INK, w = b, s = a })
  shader = lg.newShader("extern vec3 tint; extern float gray; vec4 effect(vec4 c, Image i, vec2 t, vec2 s) { vec4 p = Texel(i, t) * c; float l = dot(p.rgb, vec3(.3, .59, .11)); return vec4(mix(p.rgb, vec3(l), gray) * tint, p.a); }")
end
function Sky.update(g, dt)
  local to = R.isDay(g) and 0 or 1
  if not Sky.dark then Sky.dark = to end                      -- 처음에는 바로
  Sky.dark = Sky.dark < to and math.min(to, Sky.dark + dt / 3) or math.max(to, Sky.dark - dt / 3)   -- 3초에 걸쳐 바뀐다
  for i = 1, 3 do tint[i] = 1 + (NIGHT[i] - 1) * Sky.dark end
end
-- 단색 하나를 밤 색으로(셰이더와 같은 셈). from → to
function Sky.color(from, to)
  if Sky.cave then for i = 1, 3 do to[i] = from[i] end; return end
  local l, k = from[1] * .3 + from[2] * .59 + from[3] * .11, GRAY * (Sky.dark or 0)
  for i = 1, 3 do to[i] = (from[i] + (l - from[i]) * k) * tint[i] end
end
-- on: 이다음 그리는 것(장식·집)을 밤 색으로
local using = false
function Sky.shade(on)
  on = on and not Sky.cave and Sky.dark ~= nil and Sky.dark > 0
  if on == using then return end
  using = on
  if on then
    if sent ~= Sky.dark then shader:send("tint", tint); shader:send("gray", GRAY * Sky.dark); sent = Sky.dark end
    lg.setShader(shader)
  else lg.setShader() end
end
-- 동물 a의 해·달. 지금 세진 때면 밝고 살짝 깡충, 아니면 회색
function Sky.mark(g, a, x, y, time)
  if a > 11 then return end                       -- 신수는 낮밤을 타지 않는다
  local yang, on = G.isYang(a), R.skyRate(g, a) > 1
  local art = yang and (on and sun or sunOff) or not yang and (on and moon or moonOff)
  lg.setColor(1, 1, 1); Art.center(art, x, on and y - math.floor(math.abs(math.sin(time * 3)) * 2 + .5) * 2 or y, 24, true)
end
function Sky.sun(x, y, size) lg.setColor(1, 1, 1); Art.center(sun, x, y, size, true) end
function Sky.moon(x, y, size) lg.setColor(1, 1, 1); Art.center(moon, x, y, size, true) end
return Sky
