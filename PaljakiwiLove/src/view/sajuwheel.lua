-- 12동물 원(2027-01-01 사용자 요청: 예전 삼합·방합 설명서의 원처럼): 쥐가 12시, 시계 방향. 사주 자세히 창이 합·충·형을 그림으로 보일 때 쓴다.
-- 지지 관계는 모두 전통 명리(ganji.lua의 표), 차례로 환해지는 것은 읽기 쉬우라고 넣은 연출이다.
local G = require("src.saju.ganji")
local P = require("src.view.paper")
local lg = love.graphics
local floor, cos, sin, pi = math.floor, math.cos, math.sin, math.pi
local Wh = {}
local GOLD, CLASH, PUNISH = { .87, .6, .12 }, { .82, .24, .16 }, { .52, .3, .7 }
local SPIN = {}
for v = 0, 11 do SPIN[v] = { cos(v * pi / 6 - pi / 2), sin(v * pi / 6 - pi / 2) } end
-- 묶음마다: set 지지들, e 이루는 오행(없으면 종류 색), name 아래 글
local function groups(list, name, e) for i = 1, #list do list[i] = { set = list[i], e = e and e[i], name = name(list[i]) } end return list end
local function hanja(s) local t = ""; for i = 1, #s do t = t .. G.branches[s[i] + 1] end return t end
local function both(s) local t = ""; for i = 1, #s do t = t .. G.branchNames[s[i] + 1] end return hanja(s) .. " " .. t end
local EL = G.elementNames
local function copy(list) local t = {}; for i = 1, #list do t[i] = list[i] end return t end
local function made(e) return function(s) return both(s) end end
Wh.KINDS = {
  pair = { shape = "line", groups({ { 0, 1 }, { 2, 11 }, { 3, 10 }, { 4, 9 }, { 5, 8 }, { 6, 7 } }, made(), { 2, 0, 1, 3, 4, 1 }) },      -- 육합: 子丑 토 · 寅亥 목 · 卯戌 화 · 辰酉 금 · 巳申 수 · 午未 화
  trio = { shape = "poly", groups(copy(G.trios), made(), { 0, 1, 3, 4 }) },
  season = { shape = "band", groups(copy(G.seasons), made(), { 0, 1, 3, 4 }) },
  clash = { shape = "line", color = CLASH, groups({ { 0, 6 }, { 1, 7 }, { 2, 8 }, { 3, 9 }, { 4, 10 }, { 5, 11 } }, made()) },
  punish = { shape = "poly", color = PUNISH, groups({ { 2, 5, 8 }, { 1, 10, 7 }, { 0, 3 } }, made()) },
  self = { shape = "dot", color = PUNISH, groups({ { 4 }, { 6 }, { 9 }, { 11 } }, function(s) return hanja({ s[1], s[1] }) .. " " .. G.branchNames[s[1] + 1]:rep(2) end) },
}
local STEP = 1.5
-- kind 그림을 (cx, cy)에. r = 원 반지름, n = 동물 칸 반지름. 돌려주는 값: 지금 환한 묶음
function Wh.draw(kind, cx, cy, r, n, time)
  local k = Wh.KINDS[kind]
  local list = k[1]
  local pick = floor(time / STEP) % #list + 1
  lg.setColor(.95, .84, .69); lg.circle("fill", cx, cy, r + n + 8, 64); lg.setColor(.8, .58, .36); lg.setLineWidth(2); lg.circle("line", cx, cy, r + n + 8, 64)
  for pass = 1, 2 do for i = 1, #list do if (i == pick) == (pass == 2) then
    local d, on = list[i], i == pick
    local c, a = d.e and P.PEN[d.e + 1] or k.color or GOLD, on and 1 or .32
    local s = d.set
    lg.setColor(c[1], c[2], c[3], a); lg.setLineWidth(on and 6 or 3)
    if k.shape == "band" then
      local mid = s[2] * pi / 6 - pi / 2
      lg.setColor(c[1], c[2], c[3], on and .75 or .25); lg.setLineWidth(n * 2 + 10); lg.arc("line", "open", cx, cy, r, mid - pi / 6, mid + pi / 6, 24)
      for q = 1, 3, 2 do local p = SPIN[s[q]]; local from = q == 1 and mid - pi / 6 - pi or mid + pi / 6; lg.arc("fill", cx + p[1] * r, cy + p[2] * r, n + 5, from, from + pi, 20) end
    elseif k.shape == "dot" then
      local p = SPIN[s[1]]; lg.setLineWidth(on and 7 or 4); lg.circle("line", cx + p[1] * r, cy + p[2] * r, n + 5, 40)
    elseif #s == 2 then lg.line(cx + SPIN[s[1]][1] * r, cy + SPIN[s[1]][2] * r, cx + SPIN[s[2]][1] * r, cy + SPIN[s[2]][2] * r)
    else
      local a1, b, e = SPIN[s[1]], SPIN[s[2]], SPIN[s[3]]
      if on then lg.setColor(c[1], c[2], c[3], .2); lg.polygon("fill", cx + a1[1] * r, cy + a1[2] * r, cx + b[1] * r, cy + b[2] * r, cx + e[1] * r, cy + e[2] * r); lg.setColor(c[1], c[2], c[3]) end
      lg.polygon("line", cx + a1[1] * r, cy + a1[2] * r, cx + b[1] * r, cy + b[2] * r, cx + e[1] * r, cy + e[2] * r)
    end
  end end end
  local now = list[pick]
  for v = 0, 11 do
    local p, on = SPIN[v], false
    for i = 1, #now.set do if now.set[i] == v then on = true end end
    local x, y = cx + p[1] * r, cy + p[2] * r
    P.ball(x, y, on and n + 2 or n, P.EL[G.branchElement(v) + 1], on and P.BROWN or P.EDGE)
    P.animal(v, x, y, n * 1.72, on and 1 or .85)
  end
  return now, now.e and P.PEN[now.e + 1] or k.color or GOLD, now.e and EL[now.e + 1]
end
return Wh
