-- 저장 글 만들기·읽기. 순수 Lua. 한 줄에 "이름=값"이라 항목이 늘어도 이전 저장을 이어 쓸 수 있다(없는 항목은 기본값).
local G = require("src.saju.ganji")
local Save = {}
Save.VERSION = 5

local numbers = { "sex", "rockNo", "animal", "clock", "level", "exp", "gold", "pouch", "luck", "era", "pending", "x", "y", "spill", "spillX", "spillY", "restX", "restY", "home", "island", "restAt", "spillAt", "born", "spins", "scrolls", "incense", "quest", "questHave", "questNo", "questV", "gradeV", "powerV", "stones", "taskDay", "fateDay", "taskWeek", "taskV", "swift", "swiftT", "attendDay", "attendN", "attendGot" }   -- 주문서·행운 향·의뢰(2026-12-30)
local defaults = { rockNo = 1, level = 1, era = 1, restY = 90 }
-- team·shards·alv·holy·hlv(동물 칸·조각·동물 레벨·신수 조각·신수 레벨)는 옛 저장에 없으면 기본값으로 채우고 R.start가 다듬는다
local lists = { pillars = { 4, 0 }, hand = { 4, -1 }, absorb = { 5, 0 }, power = { 5, 0 }, beaten = { 5, 0 }, opened = { 5, 0 }, natal = { 4, -1 }, birth = { 4, 0 }, eaten = { 12, 0 }, fortunes = { 6, 0 },
  team = { 6, -1 }, tgrade = { 6, 0 }, presetA = { 30, -1 }, presetT = { 30, 0 },   -- 프리셋 다섯(여섯 칸씩, 2026-12-31. 옛 저장은 비어 있음)
  shards = { 12, 0 }, alv = { 12, 0 }, wait = { 32, 0 },
  shards2 = { 12, 0 }, alv2 = { 12, 0 }, shards3 = { 12, 0 }, alv3 = { 12, 0 }, shards4 = { 12, 0 }, alv4 = { 12, 0 },   -- 성체·왕·영수 조각·레벨(2026-12-30, gradeV 0 = 옛 저장)
  holy = { 8, 0 }, hlv = { 8, 0 }, holy2 = { 8, 0 }, hlv2 = { 8, 0 }, holy3 = { 8, 0 }, hlv3 = { 8, 0 }, holy4 = { 8, 0 }, hlv4 = { 8, 0 },   -- 신수 조각·레벨(2~4는 등급이 있던 옛 저장을 읽으려고 남긴 자리, R.start가 하나로 합친다)
  axp = { 12, 0 }, axp2 = { 12, 0 }, axp3 = { 12, 0 }, axp4 = { 12, 0 },   -- 동물이 지금 레벨에서 모은 경험치(등급마다, 2027-01-03. 옛 저장은 0에서)
  rank1 = { 12, 0 }, rank2 = { 12, 0 }, rank3 = { 12, 0 }, rank4 = { 12, 0 },   -- 동물 승급 단계(등급마다, 2026-12-31)
  dayN = { 7, 0 }, dayGot = { 6, 0 }, dayBox = { 5, 0 }, weekN = { 7, 0 }, weekGot = { 6, 0 }, weekBox = { 5, 0 }, total = { 7, 0 }, achGot = { 8, 0 }, dunUsed = { 5, 0 },   -- 퀘스트(tasks.lua, 2026-12-31)
  gearGrade = { 7, 0 }, gearLv = { 7, 0 }, gearFail = { 7, 0 }, gearExtra = { 7, 0 } }   -- 장신구 등급·강화·실패·늘린 한도(2026-12-30)   -- 신수·계절 동물 조각·레벨(2026-12-29, 옛 저장은 0)

function Save.encode(g, now)
  local out = { "version=" .. Save.VERSION, "time=" .. ("%d"):format(now) }
  for _, k in ipairs(numbers) do out[#out + 1] = k .. "=" .. ("%.17g"):format(g[k]) end
  for k in pairs(lists) do
    local v = k == "hand" and g.keep or g[k]                -- 명식판을 연 채 저장하면 확정 전 명식을 남긴다
    out[#out + 1] = k .. "=" .. table.concat(v or {}, ",")
  end
  return table.concat(out, "\n") .. "\n"
end

-- 저장 글 → 상태 표와 저장 시각. 깨진 저장이면 nil
function Save.decode(text)
  local raw = {}
  for k, v in text:gmatch("(%w+)=([^\r\n]*)") do raw[k] = v end
  if not tonumber(raw.version) or not tonumber(raw.animal) then return nil end
  local g = {}
  for _, k in ipairs(numbers) do g[k] = tonumber(raw[k]) or defaults[k] or 0 end
  if g.animal < 0 or g.animal > 19 or g.level < 1 or g.era < 1 then return nil end
  for k, rule in pairs(lists) do
    local list = {}
    for v in (raw[k] or ""):gmatch("[^,]+") do list[#list + 1] = tonumber(v) end
    for i = 1, rule[1] do list[i] = list[i] or rule[2] end
    g[k] = list
  end
  if tonumber(raw.version) < 2 then       -- 1판(작은 들판) → 2판(오행 섬): 마을에서 시작하고 든 정기는 담아 준다
    local b = g.beaten
    for i = 1, 12 do local e = G.branchElements[i] + 1; g.absorb[e] = g.absorb[e] + g.eaten[i] * 2 end   -- 그동안 먹은 만큼 오행을 채워 준다
    g.beaten = { b[1], b[2], 0, b[3], b[4] }            -- 동·남·서·북 → 목·화·토·금·수
    g.gold, g.pouch, g.spill = g.gold + g.pouch + g.spill, 0, 0
    g.x, g.y, g.restX, g.restY = 0, 90, 0, 90
  end
  if tonumber(raw.version) < 5 then       -- 5판(2026-12-29): 섬이 4분의 1로 작아져 자리가 달라진다. 아래와 같이 마을에서 이어 한다
    g.gold, g.spill = g.gold + g.spill, 0
    g.x, g.y, g.restX, g.restY = 0, 90, 0, 90
  end
  if tonumber(raw.version) < 4 then       -- 2판(길쭉한 섬)·3판(넓은 섬) → 4판(오각형 월드, 섬 방향이 바뀜): 자리가 달라져 마을에서 이어 하고, 쏟은 정기는 담아 준다
    g.gold, g.spill = g.gold + g.spill, 0
    g.x, g.y, g.restX, g.restY = 0, 90, 0, 90
  end
  for _, k in ipairs({ "home", "island", "restAt", "spillAt" }) do
    if g[k] < 1 or g[k] > (k == "home" and 5 or k == "restAt" and 6 or 30) then g[k] = k == "home" and (g.animal < 12 and G.branchElement(g.animal) or 0) + 1 or g.home end   -- 6 = 가운데 마을, 7~30 = 굴(den.lua)
  end
  return g, tonumber(raw.time) or 0
end

return Save
