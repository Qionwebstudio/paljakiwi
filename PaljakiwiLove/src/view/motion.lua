-- 걷기·공격 동작(2027-01-02 사용자 요청 "48개 동물 다 자연스럽게 걷고 공격하는 모션"): 십이지 네 단계 48마리.
-- 그림은 assets/art/motion/<단계>/<이름>.png(대장·몬스터, 한 칸 2px) · motion/pal-<단계>/(부하, 1px). tools/art/motion_sheet.py가 코덱스 시트에서 만든다.
-- 한 줄에 여덟 장면: 걷기 1~4 · 공격 5 준비, 6 나감, 7 때리는 순간, 8 돌아옴. 걷기를 더 잘게 나눈 동물(Mo.WALKS)은 걷기 장면이 먼저 오고 공격 넷이 뒤에 온다. 가만히 있을 때는 원래 그림 그대로다.
-- 공격 모습은 마리마다 둘(2027-01-02 사용자 결정): 둘째 네 장면은 <이름>-2.png. 때릴 때마다 반반으로 하나를 고른다(그림만 다르고 피해·사거리는 같다).
-- 규칙(때리는 때·피해)은 그대로 두고, 다음에 때릴 때까지 남은 시간(R.leadNext)에 맞춰 준비 장면을 먼저 보여 준다.
local R = require("src.game.rules")
local G = require("src.saju.ganji")
local Art = require("src.view.art")
local lg = love.graphics
local floor, min, max = math.floor, math.min, math.max
local Mo = {}
Mo.UNDER, Mo.PAL_UNDER = 12, 10                       -- 발끝 아래 남긴 줄(도구와 같은 값)
Mo.WIND, Mo.HIT, Mo.BACK = .26, .16, .14             -- 준비(5·6) · 때리는 순간(7) · 돌아옴(8)의 가장 긴 시간(초). 빨리 때리는 동물은 간격에 맞춰 짧아진다
Mo.PACE = 6                                          -- 걷기: 초당 장면 수(네 장면 = 두 걸음). 2027-01-02 사용자 요청으로 9에서 늦춤. 부스터를 켜도 발 박자는 그대로(빨라졌다 느려졌다 하지 않게)
Mo.WALKS = { [103] = 8 }                             -- 걷기 장면이 넷이 아닌 대장 그림: 단계 × 100 + 동물 번호 + 1 → 장면 수. 아기 호랑이(tools/art/tiger_cub_walk.py)
-- 뱀 대장이 불을 뿜는 입 자리(단계 → 장면 6·7 → 발끝 가운데에서 앞으로·위로 몇 칸). 그림에서 잰 값
Mo.MOUTH = { [2] = { [6] = { 17, 34 }, [7] = { 24, 33 } }, [3] = { [6] = { 23, 54 }, [7] = { 35, 56 } }, [4] = { [6] = { 17, 48 }, [7] = { 35, 47 } } }
Mo.MOUTH2 = { [2] = { [6] = { 23, 27 }, [7] = { 29, 28 } }, [3] = { [6] = { 28, 45 }, [7] = { 39, 44 } }, [4] = { [6] = { 18, 43 }, [7] = { 30, 47 } } }                                       -- 둘째 공격의 입 자리
Mo.pick = function() return love.math.random(2) end  -- 어느 공격 모습(1·2). 확인할 때 바꿔 쓴다
local sets = {}
-- 띠를 장면으로. Art.stand가 그리는 모양(img·quad·기준점)으로. 없으면 false
local function load(dir, a, under, walks, second)
  local path = "assets/art/motion/" .. dir .. "/" .. G.animalIds[a] .. (second and "-2" or "") .. ".png"
  if not love.filesystem.getInfo(path) then return false end
  local data = love.image.newImageData(path)
  local img = Art.crisp(lg.newImage(data))
  walks = second and 0 or walks or 4
  local w, h = img:getWidth() / (walks + 4), img:getHeight()
  local set = { walk = {} }                          -- walk[1..] 걷기, [5]~[8] 공격
  for k = 1, walks + 4 do
    local one = { img = img, fine = true, cell = 1, quad = lg.newQuad((k - 1) * w, 0, w, h, img:getWidth(), h), pixel = true, cx = w / 2, cy = floor((h - under) / 2), foot = h - under, w = w, h = h }
    if k <= walks then set.walk[k] = one; if k <= 4 then set[k] = one end else set[k - walks + 4] = one end
  end
  if not second then set.two = load(dir, a, under, walks, true) end      -- two[5]~[8] 둘째 공격
  return set
end
local function get(t, a, pal)                       -- t 단계 1~4, a 동물 번호 + 1
  if t > 4 or t < 1 or a > 12 then return false end
  local key = t * 100 + a + (pal and 1000 or 0)
  if sets[key] == nil then sets[key] = pal and load("pal-" .. R.TIER_DIRS[t], a, Mo.PAL_UNDER) or not pal and load(R.TIER_DIRS[t], a, Mo.UNDER, Mo.WALKS[key]) or false end
  return sets[key]
end
Mo.get = get

-- 동물마다: 마지막으로 때린 뒤 지난 시간. 표는 대장·몬스터를 열쇠로 하고, 없어지면 저절로 지워진다
local last = setmetatable({}, { __mode = "k" })
local turns = setmetatable({}, { __mode = "k" })     -- 동물마다: k 바로 앞 장면 번호, v 이번 공격의 모습(1·2)
local clock = 0
-- 장면 번호 → 그림. 새 공격이 시작될 때(쉬다가, 또는 7·8에서 5·6으로) 모습을 새로 고른다. hold = 뱀이 불을 계속 뿜는 동안: 입을 다시 벌릴 때(0.67초)마다 고른다
local function art(o, set, k, hold)
  local s = turns[o]
  if not s then s = {}; turns[o] = s end
  local puff = hold and floor(clock * 1.5) or nil
  if k and (s.k == nil or hold and s.puff ~= puff or not hold and s.k >= 7 and k <= 6) then s.v = Mo.pick() end
  s.k, s.puff = k, puff
  return k and (s.v == 2 and set.two and set.two[k] or set[k]) or nil
end
function Mo.look(o) return turns[o] and turns[o].v or 1 end
function Mo.mouth(g, t) local m = Mo.look(g) == 2 and Mo.MOUTH2[t] or Mo.MOUTH[t]; return m and m[Mo.breath()] end      -- 지금 벌린 입 자리
function Mo.struck(o) last[o] = clock end            -- 규칙이 때렸다고 알린 순간(bite·shoot·swing)
function Mo.update(dt) clock = clock + dt end
-- 지금 장면 번호(없으면 nil = 서 있는 그림). next = 다음에 때릴 때까지 남은 초(모르면 nil), gap = 때리는 간격
local function pose(since, next, gap)
  local hit = min(Mo.HIT, gap * .34)
  if since < hit then return 7 end
  if next then
    local wind = min(Mo.WIND, gap * .45)
    if next < wind * .5 then return 6 elseif next < wind then return 5 end
  end
  if since < hit + min(Mo.BACK, gap * .26) then return 8 end
end
local function step(set, t) local n = #set.walk; return set.walk[floor(t * Mo.PACE * n / 4) % n + 1] end      -- 장면이 많아도 발 박자는 같다
-- 동물 창에서 계속 걷는 그림(단계 1~4, 동물 번호 + 1). 동작 그림이 없으면(신수) nil
function Mo.walking(t, a, time) local set = get(t, a); return set and step(set, time) or nil end
function Mo.breath() return floor(clock * 6) % 4 == 0 and 6 or 7 end      -- 불을 뿜는 동안의 장면: 입을 벌린 둘을 오간다
-- 내 대장의 지금 그림. 넘길 장면이 없으면 nil
function Mo.hero(g, t)
  local set = g.down <= 0 and get(t, g.animal + 1)
  if not set then return end
  local k
  local fire = g.animal == 5 and t > 1 and not g.moving and (g.flameT or 0) > .15
  if fire then k = Mo.breath()      -- 뱀: 불을 뿜는 동안 입을 벌리고 있다
  else k = pose(clock - (last[g] or -9), R.leadNext(g), R.leadCool(g) / g.stats.haste) end
  local now = art(g, set, k, fire)
  if not k and g.moving then return step(set, clock), set end
  return now, set, k
end
-- 몬스터로 나오는 십이지(굴의 임금 등). e.stepT = 마지막으로 발을 옮긴 때
function Mo.foe(e, t)
  local set = get(t, e.animal + 1)
  if not set then return end
  if math.abs(e.x - (e.stepX or e.x)) + math.abs(e.y - (e.stepY or e.y)) > .2 then e.stepT = clock end
  e.stepX, e.stepY = e.x, e.y
  local k = pose(clock - (last[e] or -9), (e.rangeT or 0) > 0 and max(0, e.swing) or nil, R.foeCool(e))
  local now = art(e, set, k)
  if not k and clock - (e.stepT or -9) < .12 then return step(set, clock + e.hx % 7) end
  return now
end
-- 부하: 달려들기·기 모으기에 맞춘 장면(palview.lua가 알려 준다)
function Mo.pal(p, t, next)
  local set = get(t, p.animal + 1, true)
  if not set then return end
  local k
  if p.recoil then k = p.recoil > .35 and 7 or 8
  elseif p.wind then k = p.wind > .5 and 6 or 5
  elseif p.back then k = p.back > .07 and 7 or 8
  elseif p.animal == 5 and p.shooter and (p.flameT or 0) > .15 then k = 7
  elseif next and next < .11 then k = 6 elseif next and next < .22 then k = 5 end      -- 걷기 장면은 쓰지 않는다: 떠서 미끄러지듯 따라온다(2027-01-02 사용자 결정)
  return art(p, set, k, k == 7 and p.animal == 5)
end
return Mo
