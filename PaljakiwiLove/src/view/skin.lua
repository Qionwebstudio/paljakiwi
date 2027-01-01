-- 밝은 창(2027-01-01 사용자 요청 "UI가 다 어두워 눈이 아프다"): 꿀색 나무 틀 + 한지 바탕 + 밤색 글자. 창을 그리는 동안만 켠다(Skin.on).
-- 창 코드는 그대로 INK·PANEL·CARD·LINE·CREAM·DIM·GOLD를 쓰고, 여기서 칠하는 색(fill)과 글자 색(pen)으로 바꿔 준다. 전장 화면과 명식판은 켜지 않는다.
-- 부품 그림은 assets/art/ui/window(tools/art/ui_parts.py, 한 칸 = 화면 2px): 모서리는 그대로, 가운데만 늘여 그린다.
local lg = love.graphics
local floor = math.floor
local Skin = { on = false, dy = 0 }                -- dy: 창 안에서 통째로 올려 그리는 만큼(단추 자리도 함께, V.shift)
local fill, pen = {}, {}                          -- [원래 색 표] = 밝은 창 색
local parts = {}
local SIDE = { frame = { 11, 11 }, plaque = { 15, 15 }, card = { 7, 7 }, gold = { 8, 8 }, beige = { 8, 8 } }   -- 늘이지 않는 모서리(칸)
Skin.OUT = { .25, .12, .05 }                      -- 그림 위 글자·화살표의 짙은 테두리
local BOX = {}                                    -- box()의 색 → 부품

function Skin.load(c)                              -- c: view.lua의 색 표
  for _, name in ipairs({ "frame", "plaque", "card", "gold", "beige", "close" }) do
    local im = lg.newImage("assets/art/ui/window/" .. name .. ".png")
    im:setFilter("nearest", "nearest")
    local w, h = im:getDimensions()
    local p = { im = im, w = w, h = h }
    local s = SIDE[name]
    if s then
      p.sx, p.sy = s[1], s[2]
      local xs, ws, ys, hs = { 0, s[1], w - s[1] }, { s[1], w - 2 * s[1], s[1] }, { 0, s[2], h - s[2] }, { s[2], h - 2 * s[2], s[2] }
      for j = 1, 3 do for i = 1, 3 do
        if ws[i] > 0 and hs[j] > 0 then p[(j - 1) * 3 + i] = lg.newQuad(xs[i], ys[j], ws[i], hs[j], w, h) end
      end end
      p.mw, p.mh = ws[2], hs[2]
    end
    parts[name] = p
  end
  fill[c.INK], fill[c.PANEL], fill[c.CARD], fill[c.LINE] = { .91, .83, .68 }, { .97, .92, .81 }, { 1, .98, .945 }, { .84, .73, .56 }
  fill[c.EDGE], fill[c.CREAM], fill[c.DIM], fill[c.GOLD] = { .74, .53, .31 }, { .45, .28, .16 }, { .7, .6, .48 }, { .98, .73, .15 }
  pen[c.INK], pen[c.CREAM], pen[c.DIM], pen[c.GOLD], pen[c.RED] = { .25, .13, .06 }, { .27, .15, .08 }, { .53, .41, .3 }, { .7, .37, .02 }, { .78, .19, .13 }
  for e, v in ipairs({ { .14, .47, .22 }, { .79, .26, .15 }, { .41, .41, .45 }, { .67, .43, .02 }, { .12, .36, .74 } }) do pen[c.ELEMENT[e]] = v end
  BOX[c.GOLD], BOX[c.LINE], BOX[c.CARD] = "gold", "beige", "card"
end
function Skin.ink(from, to) pen[from] = to end     -- 창마다 따로 쓰는 글자 색
function Skin.fill(c) return Skin.on and fill[c] or c end
function Skin.pen(c) return Skin.on and pen[c] or c end

-- 부품을 (x, y, w, h)에 늘여 그린다. 2px 칸에 맞춘다
function Skin.slice(name, x, y, w, h, a)
  local p = parts[name]
  x, y, w, h = floor(x / 2 + .5) * 2, floor(y / 2 + .5) * 2, floor(w / 2 + .5) * 2, floor(h / 2 + .5) * 2
  local cx, cy = p.sx * 2, p.sy * 2
  local mx, my = (w - 2 * cx) / p.mw, p.mh > 0 and (h - 2 * cy) / p.mh or 0
  lg.setColor(1, 1, 1, a or 1)
  for j = 0, 2 do
    local y0, ky = j == 0 and y or j == 1 and y + cy or y + h - cy, j == 1 and my or 2
    for i = 0, 2 do
      local q = p[j * 3 + i + 1]
      if q and ky > 0 then
        local x0, kx = i == 0 and x or i == 1 and x + cx or x + w - cx, i == 1 and mx or 2
        if kx > 0 then lg.draw(p.im, q, x0, y0, 0, kx, ky) end
      end
    end
  end
end
-- box()가 부른다: 부품으로 그렸으면 true
function Skin.box(x, y, w, h, c, a)
  local name = BOX[c]
  if not name or (a or 1) < .85 or h < 34 or w < 34 then return false end
  Skin.slice(name, x, y, w, name == "card" and h or h + 4)
  return true
end
function Skin.panel(x, y, w, h) Skin.slice("frame", x - 6, y - 6, w + 12, h + 12) end
function Skin.plaque(x, y, w) Skin.slice("plaque", x, y, w, 60) end
function Skin.close(x, y) lg.setColor(1, 1, 1); lg.draw(parts.close.im, x, y, 0, 2, 2) end
return Skin
