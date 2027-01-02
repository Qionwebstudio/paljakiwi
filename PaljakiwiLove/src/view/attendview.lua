-- 7일 출석 창(2027-01-02 사용자 결정): 어두운 바탕에 큰 용 영수, 아래에 여섯 날 카드와 길쭉한 일곱째 날 카드. 아무 데나 누르면 받고(도장), 다시 누르면 닫힌다.
-- 규칙은 src/game/attend.lua, 여기는 그리기만 한다. 용 그림(ui/attend-dragon.png)은 tools/art/portraits.py "출석"이 만든다.
local R = require("src.game.rules")
local P = require("src.view.paper")
local A = R.Attend
local lg = love.graphics
local sin, cos, min, max, pi = math.sin, math.cos, math.min, math.max, math.pi
local V = {}
local K, dragon
local DARK, GOLD, CREAM = { .2, .1, .05 }, { 1, .82, .34 }, { 1, .965, .89 }
local X, Y, CW, CH, GAP = 24, 742, 150, 176, 10     -- 카드 첫 자리·크기·사이
local LAST = { X + 3 * (CW + GAP), Y, 720 - X * 2 - 3 * (CW + GAP), CH * 2 + GAP }
local stampT, opened = -9, 0                        -- 도장 찍은 때 · 창이 뜬 때
local from = 0                                     -- 이번에 찍은 첫 날

function V.init(kit)
  K = kit
  dragon = lg.newImage("assets/art/ui/attend-dragon.png", { mipmaps = true }); dragon:setFilter("linear", "linear")
end
function V.show() require("src.view.view").attend = true; opened, stampT, from = K.time(), -9, 99 end
function V.stamp(day) stampT = K.time(); from = V.last + 1; return day end

local function outlined(s, y, size, c)
  for k = 0, 11 do local t = k * pi / 6; P.text(s, cos(t) * 5, y + sin(t) * 5 + 2, 720, "center", size, DARK) end
  P.text(s, 0, y, 720, "center", size, c)
end
local function check(cx, cy, s, t)                 -- 도장: 크게 나타나 쿵 찍힌다
  local k = t < .18 and 2.2 - t / .18 * 1.2 or 1
  s = s * k
  lg.setLineJoin("bevel")
  lg.setColor(.05, .25, .08); lg.setLineWidth(s * .46); lg.line(cx - s, cy, cx - s * .3, cy + s * .7, cx + s, cy - s * .7)
  lg.setColor(.35, .88, .35); lg.setLineWidth(s * .28); lg.line(cx - s * .93, cy + s * .05, cx - s * .3, cy + s * .66, cx + s * .94, cy - s * .64)
end
local function card(g, i, x, y, w, h)
  local got, can = i <= g.attendGot, i > g.attendGot and i <= g.attendN
  local big = i == A.DAYS
  if can then lg.setColor(1, .85, .3, .45 + .25 * sin(K.time() * 5)); lg.rectangle("fill", x - 7, y - 7, w + 14, h + 14, 22) end
  P.box(x, y, w, h, big and { .5, .25, .78 } or CREAM, 16, big and { 1, .82, .34 } or nil)
  if big then                                      -- 영수의 보라 바탕에 빛살
    lg.setColor(1, 1, 1, .08)
    for k = 0, 11 do local a, b = k * pi / 6, k * pi / 6 + pi / 12; lg.polygon("fill", x + w / 2, y + h * .5, x + w / 2 + cos(a) * 90, y + h * .5 + sin(a) * 90, x + w / 2 + cos(b) * 90, y + h * .5 + sin(b) * 90) end
  end
  lg.setColor(can and .85 or .55, can and .3 or .32, can and .16 or .2); lg.rectangle("fill", x + 4, y + 4, w - 8, 40, 12)
  P.text(V.day[i], x, y + 8, w, "center", 27, CREAM)
  local gift = A.GIFT[i]
  if big then
    K.portrait.draw(A.ANIMAL, A.TIER, x + w / 2, y + h * .5 + 62, 1.3)
    P.text("용 영수", x, y + h - 92, w, "center", 34, GOLD); P.text("내 동물로!", x, y + h - 48, w, "center", 24, CREAM)
  else
    lg.setColor(.93, .84, .68); lg.rectangle("fill", x + 34, y + 54, w - 68, w - 68, 12)
    K.gift(gift[1], x + w / 2, y + 54 + (w - 68) / 2, 62)
    P.text(V.count[i], x, y + h - 37, w, "center", 26, P.BROWN)
  end
  if got then
    local t = i >= from and K.time() - stampT or 9
    lg.setColor(.1, .06, .03, .42); lg.rectangle("fill", x, y, w, h, 16)
    check(x + w / 2, y + h * (big and .5 or .54), big and 50 or 34, t)
  elseif can then
    lg.setColor(1, 1, 1); lg.circle("fill", x + w - 8, y + 6, 13, 24); lg.setColor(.87, .2, .14); lg.circle("fill", x + w - 8, y + 6, 10, 24)
  end
end
V.day, V.count, V.last = {}, {}, 0
local NAME = { luck = "다이아", scrolls = "주문서", stones = "승급석", swift = "축지부", incense = "행운 향", gold = "금화" }
for i = 1, A.DAYS do V.day[i] = i .. "일"; local e = A.GIFT[i]; V.count[i] = (NAME[e[1]] or "") .. " " .. e[2] end

function V.draw(g)
  if R.Attend.can(g) then V.last = g.attendGot end
  K.button("attend", nil, 0, 0, 720, 1280)
  lg.setColor(.07, .04, .08, .8); lg.rectangle("fill", 0, 0, 720, 1280)
  local t, cx, cy = K.time(), 360, 330
  for k = 0, 11 do                                  -- 천천히 도는 열두 갈래 빛
    local a = k * pi / 6 + t * .12
    lg.setColor(1, .8, .35, .1); lg.polygon("fill", cx, cy, cx + cos(a) * 520, cy + sin(a) * 520, cx + cos(a + pi / 12) * 520, cy + sin(a + pi / 12) * 520)
  end
  lg.setColor(.62, .35, .95, .22); lg.circle("fill", cx, cy, 235, 64); lg.setColor(.8, .55, 1, .2); lg.circle("fill", cx, cy, 185, 64)
  local w, h = dragon:getDimensions()
  local k = 1.18 * min(1, .7 + (t - opened) * 1.6)
  lg.setColor(1, 1, 1); lg.draw(dragon, cx, cy + sin(t * 1.6) * 8, 0, k, k, w / 2, h / 2)
  outlined("7일 출석하면", 560, 48, CREAM)
  outlined("용 영수 선물!", 618, 84, GOLD)
  for i = 1, A.DAYS - 1 do card(g, i, X + (i - 1) % 3 * (CW + GAP), Y + math.floor((i - 1) / 3) * (CH + GAP), CW, CH) end
  card(g, A.DAYS, LAST[1], LAST[2], LAST[3], LAST[4])
  P.text(R.Attend.can(g) and "화면을 누르면 받아요" or "화면을 누르면 닫혀요", 0, 1136, 720, "center", 30, CREAM, .75 + .25 * sin(t * 4))
end
return V
