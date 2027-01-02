-- 공격 모양(2026-12-31): 십이지 동물마다 하나씩 12가지. 대장·부하의 평타와 스킬에 같이 쓴다. 등급이 높을수록 크고 줄이 굵다.
-- 선 끝점은 상대 가운데 기준(-1~1). 한 획 = { x1, y1, x2, y2, ... }. 색은 동물 오행 색(view.lua가 넘긴다)
local F = {}
local lg = love.graphics
local INK = { .09, .08, .12 }
F.SHAPES = {
  { { -.7, -.5, -.35, -.1, 0, -.5, .35, -.1, .7, -.5 }, { -.5, .45, 0, .1, .5, .45 } },                       -- 쥐: 앞니로 갉기
  { { -.9, -.7, -.6, .1, 0, .4, .6, .1, .9, -.7 }, { 0, .4, 0, .9 } },                                        -- 소: 뿔 들이받기
  { { -.7, -.9, -.2, .9 }, { -.1, -1, .3, .9 }, { .5, -.9, .8, .8 } },                                        -- 호랑이: 세 줄 할퀴기
  { { 0, -.9, 0, .9 }, { -.9, 0, .9, 0 }, { -.55, -.55, .55, .55 }, { -.55, .55, .55, -.55 } },               -- 토끼: 뒷발차기 별
  { { -.9, .6, -.5, -.3, 0, .3, .4, -.6, .9, -.2 }, { -.7, .9, -.2, .2, .2, .8, .7, .1 } },                   -- 용: 굽이치는 숨결
  { { -.5, -.9, -.35, .5 }, { .5, -.9, .35, .5 }, { -.8, .8, -.3, .6, .3, .9, .8, .6 } },                     -- 뱀: 독니 두 줄
  { { -.6, .8, -.7, -.2, -.35, -.8, .35, -.8, .7, -.2, .6, .8 } },                                            -- 말: 발굽 자국
  { { -.8, .1, -.4, -.7, .4, -.7, .8, .1 }, { -.45, .4, 0, -.1, .45, .4 }, { 0, .3, 0, .9 } },                -- 양: 박치기
  { { -.9, .9, .9, -.9 }, { -.2, -.9, .3, -.7 }, { .2, .9, .8, .5 } },                                        -- 원숭이: 막대 휘두르기
  { { -.9, -.6, .1, 0, -.9, .6 }, { .3, -.7, .8, -.9 }, { .4, 0, .95, 0 }, { .3, .7, .8, .9 } },              -- 닭: 부리 쪼기
  { { -.9, -.4, -.5, .1, -.2, -.3, .2, -.3, .5, .1, .9, -.4 }, { -.8, .7, -.4, .3, 0, .7, .4, .3, .8, .7 } }, -- 개: 위아래로 물기
  { { -.8, -.6, -.2, .5, .1, -.7 }, { .2, .8, .6, -.4, .9, .6 } },                                            -- 돼지: 엄니 치받기
  { { -.2, -1, .3, -.3, -.25, -.1, .25, .9 }, { -.9, -.5, -.6, 0, -.85, .3 }, { .9, -.6, .6, -.1, .9, .3 } },   -- 청룡: 번개
  { { 0, .9, -.6, .2, -.9, -.7, -.3, -.2, 0, -.9, .3, -.2, .9, -.7, .6, .2, 0, .9 } },                       -- 주작: 불새 날개
  { { -.9, -.8, -.4, .9 }, { -.4, -1, 0, 1 }, { .1, -1, .5, 1 }, { .6, -.8, .9, .7 } },                      -- 백호: 네 줄 할퀴기
  { { -.9, .2, -.5, -.6, 0, -.1, .5, -.6, .9, .2 }, { -.9, .8, -.45, .3, 0, .8, .45, .3, .9, .8 } },         -- 현무: 큰 물결 둘
  { { 0, -.8, 0, .8 }, { -.8, 0, .8, 0 }, { -.3, -.3, .3, .3 }, { .3, -.3, -.3, .3 } },                      -- 봄: 꽃
  { { 0, -1, 0, -.5 }, { 0, .5, 0, 1 }, { -1, 0, -.5, 0 }, { .5, 0, 1, 0 }, { -.7, -.7, -.4, -.4 }, { .4, .4, .7, .7 }, { .7, -.7, .4, -.4 }, { -.4, .4, -.7, .7 } },   -- 여름: 햇살
  { { -.8, .6, -.2, .1, .1, -.7, .5, .1, .9, .3, .1, .6, -.8, .6 } },                                        -- 가을: 잎
  { { 0, -.9, 0, .9 }, { -.8, -.45, .8, .45 }, { -.8, .45, .8, -.45 } },                                     -- 겨울: 눈송이
}
-- 날아가는 것(원거리 동물, 픽셀 그림). 오른쪽을 보고 그리고 왼쪽이면 뒤집는다. 색은 그 동물의 오행 색
F.SHOTS = {
  [0] = { { ".....k......", "....kbk.....", "....kbk.....", "...kbbbk....", "...kbbbk....", "..kbwbbbk...", ".kbwbbbbbk..", ".kbwbbbbdk..", ".kbbbbbddk..", "..kbbbddk...", "...kkkkk...." }, { k = INK, b = { .3, .62, .96 }, w = { .85, .96, 1 }, d = { .18, .4, .78 } } },              -- 쥐: 물방울
  [5] = { { "........kk....", "....kkkkrrk...", ".kkkrrrroork..", "krrrooooyyork.", "kkroooyyywwyk.", ".kkkrrooyyork.", "....kkkrrork..", ".......kkkk..." }, { k = INK, r = { .88, .22, .16 }, o = { .98, .55, .2 }, y = { 1, .85, .35 }, w = { 1, .98, .85 } } },   -- 뱀: 불침
  [7] = { { "...kkk.kk...", "..kwwwkwwk..", ".kwwwwwwwwk.", ".kwwdwwwdwwk", "kwwwwddwwwwk", "kwwwdwwwdwk.", ".kwwwwwwwwwk", ".kwdwwddwdk.", "..kwwwwwwk..", "...kkkkkk..." }, { k = INK, w = { .97, .94, .86 }, d = { .76, .72, .64 } } },                                 -- 양: 털뭉치
  [8] = { { "..kkk....kkk....", "..kyyk...kwwk...", "...kyyk...kwyk..", "....kyyk...kwyk.", "kkk..kydk..kwyk.", "kyyk.kydk...kwyk", ".kydk.kydk..kwyk", ".kydk.kydk..kwyk", ".kydk.kydk..kwyk", "kyyk.kydk...kwyk", "kkk..kydk..kwyk.", "....kyyk...kwyk.", "...kyyk...kwyk..", "..kyyk...kwwk...", "..kkk....kkk...." }, { k = INK, y = { 1, .85, .36 }, w = { 1, 1, .88 }, d = { .8, .56, .18 } } },       -- 원숭이 영수: 금종 소리(퍼져 나가는 물결)
  [9] = { { ".......kkkkk......", ".kkk..kwwwwwkkk...", "kyyykkwwwwwwwwwkk.", "kykykdyyyyyyyyyyyk", "kyyykkdddddddddkk.", ".kkk..kdddddkkk...", ".......kkkkk......" }, { k = INK, w = { 1, .98, .82 }, y = { .98, .78, .28 }, d = { .76, .52, .16 } } },                     -- 닭 성체: 칼날 수리검(세 자루)
  star = { { "......k......", ".....kwk.....", ".....kwk.....", "....kwydk....", "...kwwydkkk..", ".kkwwykkydkk.", "kwwwyk.kyyydk", ".kkyykkydkkk.", "..kkkyyddk...", "....kyydk....", ".....kdk.....", ".....kdk.....", "......k......" }, { k = INK, w = { 1, .98, .82 }, y = { .98, .78, .28 }, d = { .76, .52, .16 } } },   -- 닭 영수: 표창(네 갈래 별)
  [11] = { { "..kkk.......", ".kbbbkkkk...", "kbwwbbbbbkk.", "kwwcccbbbbbk", "kbwwccccccwk", "kwwcccbbbbbk", "kbwwbbbbbkk.", ".kbbbkkkk...", "..kkk......." }, { k = INK, b = { .3, .5, .92 }, c = { .6, .85, 1 }, w = { .92, .98, 1 } } },                            -- 돼지: 물줄기
  -- 신수: 청룡 번개구슬 · 주작 불 깃털 · 봄 꽃 · 여름 햇살 · 가을 잎 · 겨울 눈송이
  [12] = { { "...kkkkkk...", "..kggggggk..", ".kgwwgggggk.", ".kgwgyygggk.", "kggggyykggGk", "kgggyyyyggGk", "kggggkyygGGk", ".kgggyygGGk.", ".kggggGGGGk.", "..kGGGGGGk..", "...kkkkkk..." }, { k = INK, g = { .5, .85, .55 }, G = { .28, .6, .4 }, w = { 1, 1, 1 }, y = { 1, .95, .5 } } },
  [13] = { { "......kkkkk.", "...kkkyyoork", "..kyyyooorrk", ".kyyooorrrk.", "kyyoorrrkk..", "kyorrkkk....", "krrkk.......", "kkk........." }, { k = INK, y = { 1, .9, .45 }, o = { 1, .6, .25 }, r = { .88, .28, .18 } } },
  [16] = { { "...kk.kk...", "..kppkppk..", ".kkppkppkk.", "kppkkykkppk", "kpppyyypppk", ".kkkyyykkk.", "kppkkykkppk", "kpppkkkpppk", ".kkppkppkk.", "..kkk.kkk.." }, { k = INK, p = { 1, .66, .78 }, y = { 1, .88, .4 } } },
  [17] = { { ".....k.....", "..k.kyk.k..", ".kykkykkyk.", "..kyyyyyk..", ".kkyoooykk.", "kyyyoooyyyk", ".kkyoooykk.", "..kyyyyyk..", ".kykkykkyk.", "..k.kyk.k..", ".....k....." }, { k = INK, y = { 1, .84, .36 }, o = { 1, .55, .25 } } },
  [18] = { { ".......kkkk.", "....kkkyyrk.", "..kkyyyrrk..", ".kyyyyrrrk..", ".kyyyrrrk...", "kyyrrrrk....", "krrrkkk.....", "kkkk........" }, { k = INK, y = { .96, .76, .32 }, r = { .82, .4, .18 } } },
  [19] = { { "....kkk....", ".kk.kwk.kk.", ".kwkkwkkwk.", "..kwwwwwk..", "kkkwbbbwkkk", "kwwwbbbwwwk", "kkkwbbbwkkk", "..kwwwwwk..", ".kwkkwkkwk.", ".kk.kwk.kk.", "....kkk...." }, { k = INK, w = { .94, .98, 1 }, b = { .55, .78, 1 } } },
  -- 토끼: 새싹 달린 씨앗
  [3] = { { ".kkk...kkk..", ".kggk.kggk..", ".kgggkgggk..", "..kkgGgkk...", "...kkGkk....", "..kbbbbbk...", ".kbobbbbbk..", ".kbobbbbbk..", ".kbbbbbbdk..", ".kbbbbbddk..", "..kbbbddk...", "...kkkkk...." }, { k = INK, b = { .62, .4, .2 }, o = { .86, .64, .36 }, g = { .42, .8, .36 }, G = { .24, .55, .24 }, d = { .44, .26, .13 } } } }
function F.load(Art) F.art = {}; for a, d in pairs(F.SHOTS) do F.art[a] = Art.glyph(d[1], d[2]) end end
function F.shot(a, x, y, right, one, tier)
  local art = a == 9 and tier == 4 and F.art.star or F.art[a]
  if not art then return end
  if a == 9 and not one then F.shot(a, x + (right and -14 or 14), y - 18, right, true, tier); F.shot(a, x + (right and -14 or 14), y + 18, right, true, tier) end
  lg.setColor(1, 1, 1); lg.draw(art.img, math.floor(x / 2 + .5) * 2, math.floor(y / 2 + .5) * 2, 0, right and 2 or -2, 2, art.w / 2, art.h / 2)
end
local list, free = {}, {}
F.list = list
F.LIFE = .24
function F.add(animal, x, y, grade, c, face, big, small)
  local f = table.remove(free) or {}
  f.a, f.x, f.y, f.c, f.face, f.t = animal + 1, x, y, c, face, 0
  f.r = (small and 24 or 36) + grade * (small and 4 or 7)
  f.w = 2 + grade
  f.big, f.bump = big, nil
  if big then f.r = f.r * 1.7 end
  if #list > 40 then free[#free + 1] = table.remove(list, 1) end
  list[#list + 1] = f
end
-- 부하가 몸으로 부딪친 자리: 하얀 별이 번쩍하고 오행 색 조각이 튄다(2027-01-01). dir = 조각이 튀는 쪽
function F.bump(x, y, c, dir, big)
  F.add(0, x, y, 1, c, dir, big, true)
  list[#list].bump = true
end
local CHIPS = { { .2, -1 }, { .75, -.7 }, { 1, -.1 }, { .8, .5 }, { .1, .8 }, { -.5, -.8 } }
local function bump(f, p)
  local s = f.big and 2 or 1.3                       -- 2027-01-02 조금 더 크게(전에는 1.6·1)
  if p < .45 then
    local r = 16 * s * (1 - p)
    for pass = 1, 2 do                                -- 네 갈래 별: 먹 테두리, 하양
      local w = pass == 1 and 6 or 3
      if pass == 1 then lg.setColor(INK) else lg.setColor(1, 1, 1) end
      lg.rectangle("fill", f.x - r - (w - 2), f.y - w, (r + w - 2) * 2, w * 2); lg.rectangle("fill", f.x - w, f.y - r - (w - 2), w * 2, (r + w - 2) * 2)
    end
  end
  for k = 1, #CHIPS do
    local d, q = CHIPS[k], (8 + 30 * p) * s
    local x, y, w = math.floor((f.x + d[1] * f.face * q) / 2) * 2, math.floor((f.y + d[2] * q + 26 * p * p) / 2) * 2, p < .6 and (f.big and 8 or 6) or 4
    lg.setColor(INK); lg.rectangle("fill", x - 2, y - 2, w + 4, w + 4)
    lg.setColor(f.c[1], f.c[2], f.c[3]); lg.rectangle("fill", x, y, w, w)
  end
end
function F.update(dt)
  for i = #list, 1, -1 do
    local f = list[i]
    f.t = f.t + dt
    if f.t >= F.LIFE * (f.big and 1.5 or 1) then free[#free + 1] = table.remove(list, i) end
  end
end
local pts = {}
function F.draw()
  lg.setLineStyle("rough")
  for i = 1, #list do
    local f = list[i]
    local p = f.t / (F.LIFE * (f.big and 1.5 or 1))
    local r = f.r * (.6 + .4 * math.min(1, p * 4))              -- 확 커졌다가
    local w = f.w * 2 * math.max(.25, 1 - p * p)                -- 가늘어지며 사라진다
    if f.big and not f.bump then
      lg.setLineWidth(math.max(2, w)); lg.setColor(f.c[1], f.c[2], f.c[3]); lg.circle("line", f.x, f.y, f.r * (.5 + p * .9))
    end
    if f.bump then bump(f, p) end
    for pass = 1, f.bump and 0 or 2 do
      if pass == 1 then lg.setColor(INK); lg.setLineWidth(w + 6)
      elseif p < .25 then lg.setColor(1, 1, 1); lg.setLineWidth(w + 2)
      else lg.setColor(f.c[1], f.c[2], f.c[3]); lg.setLineWidth(w) end
      local s = F.SHAPES[f.a]
      for k = 1, #s do
        local q = s[k]
        for j = 1, #q, 2 do pts[j], pts[j + 1] = f.x + q[j] * r * f.face, f.y + q[j + 1] * r end
        for j = #pts, #q + 1, -1 do pts[j] = nil end
        lg.line(pts)
      end
    end
  end
  lg.setColor(1, 1, 1)
end
return F
