-- 밝은 창(2027-01-01 사용자 결정 "사주 자세히 창 느낌으로 다른 창도"): 두루마리 + 한지 카드 + 둥근 단추 + 주아 글꼴, 모두 부드럽게(paper.lua와 같은 그림·색).
-- 창을 그리는 동안만 켠다(Skin.begin·finish). 전장 위 표시와 들판은 켜지 않아 픽셀 그대로다. 창 안의 동물·아이콘은 픽셀 그림 그대로 쓴다.
-- 창 코드는 그대로 INK·PANEL·CARD·LINE·CREAM·DIM·GOLD와 font[24] 같은 이름을 쓰고, 여기서 칠하는 색(fill)·글자 색(pen)·글꼴(setFont·printf)로 바꿔 준다.
local P = require("src.view.paper")
local lg = love.graphics
local min, max = math.min, math.max
local Skin = { on = false, dy = 0 }                -- dy: 창 안에서 통째로 올려 그리는 만큼(단추 자리도 함께, V.shift)
local fill, pen = {}, {}                          -- [원래 색 표] = 밝은 창 색
Skin.OUT = { .25, .12, .05 }                      -- 그림 위 글자·화살표의 짙은 테두리
local BOX = {}                                    -- box()의 색 → 부품
local WOOD, RIM, TITLE = { .5, .24, .16 }, { .32, .14, .08 }, { 1, .88, .55 }

function Skin.load(c)                              -- c: view.lua의 색 표
  P.load()
  fill[c.INK], fill[c.PANEL], fill[c.CARD], fill[c.LINE] = { .93, .8, .62 }, { .97, .86, .73 }, P.CARD, { .87, .72, .53 }
  fill[c.EDGE], fill[c.CREAM], fill[c.DIM], fill[c.GOLD] = P.EDGE, { .45, .28, .16 }, { .72, .59, .45 }, { 1, .78, .27 }
  pen[c.INK], pen[c.CREAM], pen[c.DIM], pen[c.GOLD], pen[c.RED] = P.BROWN, P.BROWN, P.SOFT, P.GOLD, P.RED
  for e = 1, 5 do pen[c.ELEMENT[e]] = P.PEN[e] end
  BOX[c.GOLD], BOX[c.LINE], BOX[c.CARD] = "gold", "beige", "card"
end
function Skin.begin() Skin.on = true; lg.setLineStyle("smooth") end
function Skin.finish() Skin.on = false; lg.setLineStyle("rough") end
function Skin.ink(from, to) pen[from] = to end     -- 창마다 따로 쓰는 글자 색
function Skin.fill(c) return Skin.on and fill[c] or c end
function Skin.pen(c) return Skin.on and pen[c] or c end

-- ── 글자: 켜져 있으면 픽셀 글꼴 자리에 주아를 같은 키로 그린다 ──
local jua = {}                                    -- [픽셀 글꼴] = { 글꼴, 배율, 내려 그리는 만큼 }
local now, soft
function Skin.face(f, size, line)                  -- f를 대신할 주아 크기, 줄 간격(화면 px)
  jua[f] = { P.face(size, line), size / P.FACE, (line - size) / 2 }
end
function Skin.setFont(f) now, soft = f, Skin.on and jua[f]; lg.setFont(soft and soft[1] or f) end
function Skin.printf(s, x, y, w, align)
  if soft then lg.printf(s, x, y + soft[3], w / soft[2], align, 0, soft[2], soft[2]) else lg.printf(s, x, y, w, align) end
end
function Skin.print(s, x, y) if soft then lg.print(s, x, y + soft[3], 0, soft[2], soft[2]) else lg.print(s, x, y) end end
function Skin.width(f, s) local j = Skin.on and jua[f]; return j and j[1]:getWidth(s) * j[2] or f:getWidth(s) end
function Skin.lines(f, s, w) local j = Skin.on and jua[f]; local _, l = (j and j[1] or f):getWrap(s, j and w / j[2] or w); return #l end      -- 폭 w에 쓰면 몇 줄인가

-- ── 도형 ──
local function round(w, h, r) return max(0, min(r or 0, w / 2, h / 2)) end
function Skin.rect(x, y, w, h, r) lg.rectangle("fill", x, y, w, h, round(w, h, r)) end
function Skin.frame(x, y, w, h, r, t) t = t or 2; lg.setLineWidth(t); lg.rectangle("line", x + t / 2, y + t / 2, w - t, h - t, round(w, h, r)) end
-- box()가 부른다: 카드·단추로 그렸으면 true
function Skin.box(x, y, w, h, c, a, r)
  local name = BOX[c]
  if not name or (a or 1) < .85 or h < 34 or w < 34 then return false end
  if name == "card" then P.box(x, y, w, h, P.CARD, min(16, h / 3))
  else P.button(x, y, w, h - 2, nil, name == "gold", nil, min(22, h / 2.8)) end
  return true
end
function Skin.panel(x, y, w, h) P.window(x, y, w, h) end
function Skin.plaque(x, y, w)                      -- 이름 현판: 나무 바탕 + 금빛 글자(사주 자세히 창의 띠와 같은 색)
  P.box(x, y + 4, w, 56, RIM, 20, RIM); P.box(x, y, w, 56, WOOD, 20, RIM)
  lg.setColor(1, .8, .5, .35); lg.setLineWidth(2); lg.rectangle("line", x + 6, y + 6, w - 12, 44, 15)
end
function Skin.title(s, x, y, w) P.text(s, x, y + 5, w, "center", 40, TITLE) end
function Skin.close(x, y)                          -- 닫기(×): 둥근 붉은 단추
  P.box(x, y + 4, 62, 60, { .5, .12, .08 }, 20, { .4, .1, .06 }); P.box(x, y, 62, 60, { .87, .3, .22 }, 20, { .4, .1, .06 })
  lg.setColor(1, .95, .88); lg.setLineWidth(8); lg.line(x + 20, y + 19, x + 42, y + 41); lg.line(x + 42, y + 19, x + 20, y + 41)
end
return Skin
