-- 걷기·공격 동작(2027-01-02 사용자 요청 "48개 동물 다 자연스럽게 걷고 공격하는 모션"): 십이지 네 단계 48마리.
-- 그림은 assets/art/motion/<단계>/<이름>.png(대장·몬스터, 한 칸 2px) · motion/pal-<단계>/(부하, 1px). tools/art/motion_sheet.py가 코덱스 시트에서 만든다.
-- 한 줄에 여덟 장면: 걷기 1~4 · 공격 5 준비, 6 나감, 7 때리는 순간, 8 돌아옴. 걷기를 더 잘게 나눈 동물(Mo.WALKS)은 걷기 장면이 먼저 오고 공격 넷이 뒤에 온다. 가만히 있을 때는 원래 그림 그대로다.
-- 규칙(때리는 때·피해)은 그대로 두고, 다음에 때릴 때까지 남은 시간(R.leadNext)에 맞춰 준비 장면을 먼저 보여 준다.
local R = require("src.game.rules")
local G = require("src.saju.ganji")
local lg = love.graphics
local floor, min, max = math.floor, math.min, math.max
local Mo = {}
Mo.UNDER, Mo.PAL_UNDER = 6, 10                       -- 발끝 아래 남긴 줄(도구와 같은 값)
Mo.WIND, Mo.HIT, Mo.BACK = .26, .16, .14             -- 준비(5·6) · 때리는 순간(7) · 돌아옴(8)의 가장 긴 시간(초). 빨리 때리는 동물은 간격에 맞춰 짧아진다
Mo.PACE = 6                                          -- 걷기: 초당 장면 수(네 장면 = 두 걸음). 2027-01-02 사용자 요청으로 9에서 늦춤. 부스터를 켜도 발 박자는 그대로(빨라졌다 느려졌다 하지 않게)
Mo.WALKS = { [103] = 8 }                             -- 걷기 장면이 넷이 아닌 대장 그림: 단계 × 100 + 동물 번호 + 1 → 장면 수. 아기 호랑이(tools/art/tiger_cub_walk.py)
-- 뱀 대장이 불을 뿜는 입 자리(단계 → 장면 6·7 → 발끝 가운데에서 앞으로·위로 몇 칸). 그림에서 잰 값
Mo.MOUTH = { [2] = { [6] = { 17, 34 }, [7] = { 24, 33 } }, [3] = { [6] = { 23, 54 }, [7] = { 35, 56 } }, [4] = { [6] = { 17, 48 }, [7] = { 35, 47 } } }
local sets = {}
-- 여덟 장면. Art.stand가 그리는 모양(img·quad·기준점)으로. 없으면 false
local function load(dir, a, under, cell, walks)
  local path = "assets/art/motion/" .. dir .. "/" .. G.animalIds[a] .. ".png"
  if not love.filesystem.getInfo(path) then return false end
  local data = love.image.newImageData(path)
  local img = lg.newImage(data); img:setFilter("nearest", "nearest")
  walks = walks or 4
  local w, h = img:getWidth() / (walks + 4), img:getHeight()
  local set = { walk = {} }                          -- walk[1..] 걷기, [5]~[8] 공격
  for k = 1, walks + 4 do
    local one = { img = img, quad = lg.newQuad((k - 1) * w, 0, w, h, img:getWidth(), h), pixel = true, cx = w / 2, cy = floor((h - under) / 2), foot = h - under, w = w, h = h }
    if k <= walks then set.walk[k] = one; if k <= 4 then set[k] = one end else set[k - walks + 4] = one end
  end
  return set
end
local function get(t, a, pal)                       -- t 단계 1~4, a 동물 번호 + 1
  if t > 4 or t < 1 or a > 12 then return false end
  local key = t * 100 + a + (pal and 1000 or 0)
  if sets[key] == nil then sets[key] = pal and load("pal-" .. R.TIER_DIRS[t], a, Mo.PAL_UNDER, 1) or not pal and load(R.TIER_DIRS[t], a, Mo.UNDER, 2, Mo.WALKS[key]) or false end
  return sets[key]
end
Mo.get = get

-- 동물마다: 마지막으로 때린 뒤 지난 시간. 표는 대장·몬스터를 열쇠로 하고, 없어지면 저절로 지워진다
local last = setmetatable({}, { __mode = "k" })
local clock = 0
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
  if g.animal == 5 and t > 1 and not g.moving and (g.flameT or 0) > .15 then k = Mo.breath()      -- 뱀: 불을 뿜는 동안 입을 벌리고 있다
  else k = pose(clock - (last[g] or -9), R.leadNext(g), R.leadCool(g) / g.stats.haste) end
  if not k and g.moving then return step(set, clock), set end
  return k and set[k], set, k
end
-- 몬스터로 나오는 십이지(굴의 임금 등). e.stepT = 마지막으로 발을 옮긴 때
function Mo.foe(e, t)
  local set = get(t, e.animal + 1)
  if not set then return end
  if math.abs(e.x - (e.stepX or e.x)) + math.abs(e.y - (e.stepY or e.y)) > .2 then e.stepT = clock end
  e.stepX, e.stepY = e.x, e.y
  local k = pose(clock - (last[e] or -9), (e.rangeT or 0) > 0 and max(0, e.swing) or nil, R.foeCool(e))
  if not k and clock - (e.stepT or -9) < .12 then return step(set, clock + e.hx % 7) end
  return k and set[k]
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
  return k and set[k]
end
return Mo
