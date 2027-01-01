-- 퀘스트(2026-12-31): 경험치 던전 · 일일 · 주간 · 업적. 순수 Lua(love.* 안 씀). 마을 의뢰(gear.lua)와는 따로다.
-- 수치는 모두 임시(사용자 확인 전). 정한 것은 "일일에서 승급석 100%"(CONCEPT)뿐이다.
-- 날짜는 밖에서 넣는다: T.roll(g, day, week) — day = 1970-01-01부터 날수(그 지역 시간), week = 월요일에 바뀌는 주 번호
local floor, min = math.floor, math.min
local T = {}

-- 세는 것: g.dayN·weekN·total의 칸 번호
T.KILL, T.LONE, T.ELITE, T.BOSS, T.BOX, T.BOARD, T.DUNGEON = 1, 2, 3, 4, 5, 6, 7
T.COUNTERS = 7

-- 보상 { 종류, 수 }. gold의 수는 호리병 몇 병(성장에 따라 커짐), 나머지는 낱개
T.DAILY = {
  { k = T.KILL,    need = 100, point = 20, text = "괴물 100마리",     gift = { "stones", 1 } },
  { k = T.LONE,    need = 3,   point = 20, text = "센 요괴 3마리",    gift = { "scrolls", 1 } },
  { k = T.ELITE,   need = 1,   point = 20, text = "우두머리 1마리",   gift = { "luck", 1 } },
  { k = T.BOX,     need = 3,   point = 10, text = "아이템 상자 3개",  gift = { "incense", 1 } },
  { k = T.BOARD,   need = 1,   point = 10, text = "명식 확정 1번",    gift = { "swift", 1 } },
  { k = T.DUNGEON, need = 1,   point = 20, text = "경험치 던전 1번",  gift = { "gold", 3 } },
}
T.WEEKLY = {
  { k = T.KILL,    need = 700, point = 20, text = "괴물 700마리",     gift = { "luck", 2 } },
  { k = T.LONE,    need = 20,  point = 20, text = "센 요괴 20마리",   gift = { "scrolls", 3 } },
  { k = T.ELITE,   need = 5,   point = 20, text = "우두머리 5마리",   gift = { "stones", 3 } },
  { k = T.BOSS,    need = 1,   point = 10, text = "신수 1마리",       gift = { "luck", 3 } },
  { k = T.BOARD,   need = 10,  point = 10, text = "명식 확정 10번",   gift = { "incense", 2 } },
  { k = T.DUNGEON, need = 7,   point = 20, text = "경험치 던전 7번",  gift = { "gold", 10 } },
}
-- 점수 상자: 점수가 at에 닿으면 연다
T.BOX_AT = { 20, 40, 60, 80, 100 }
T.DAY_BOX = { { "gold", 1 }, { "scrolls", 1 }, { "luck", 1 }, { "stones", 1 }, { "luck", 2 } }
T.WEEK_BOX = { { "swift", 3 }, { "scrolls", 2 }, { "luck", 2 }, { "stones", 2 }, { "luck", 5 } }

local function kinds(g)                 -- 한 등급이라도 가진 동물 종 수
  local n = 0
  for a = 1, 12 do if g.alv[a] > 0 or g.alv2[a] > 0 or g.alv3[a] > 0 or g.alv4[a] > 0 then n = n + 1 end end
  return n
end
-- 업적: 단계를 차례로 받는다. 보상 수 = gift 수 × 단계 번호
T.ACHIEVE = {
  { value = function(g) return g.level end, steps = { 10, 20, 30, 40, 50 },     text = "레벨",          gift = { "luck", 2 } },
  { k = T.KILL,    steps = { 100, 1000, 5000, 20000 },                          text = "괴물",          gift = { "scrolls", 1 } },
  { k = T.LONE,    steps = { 10, 50, 200, 1000 },                               text = "센 요괴",       gift = { "scrolls", 1 } },
  { k = T.ELITE,   steps = { 1, 10, 50, 200 },                                  text = "우두머리",      gift = { "stones", 1 } },
  { k = T.BOSS,    steps = { 1, 5, 20 },                                        text = "신수",          gift = { "stones", 3 } },
  { k = T.BOX,     steps = { 5, 30, 100, 300 },                                 text = "아이템 상자",   gift = { "incense", 1 } },
  { value = kinds, steps = { 3, 6, 9, 12 }, go = "team",                        text = "동물 모으기",   gift = { "luck", 1 } },
  { k = T.DUNGEON, steps = { 5, 30, 100 },                                      text = "경험치 던전",   gift = { "gold", 5 } },
}
T.STEPS = 0
for _, a in ipairs(T.ACHIEVE) do T.STEPS = T.STEPS + #a.steps end

-- ── 경험치 던전: 결투장에서 60초 동안 괴물 24마리. 한 마리 경험치 = 들어갈 때 필요한 경험치 × exp ──
T.DUNGEONS = {
  { name = "초입", level = 1,  ring = 1, exp = .015, gold = 1 },
  { name = "중턱", level = 15, ring = 2, exp = .02,  gold = 2 },
  { name = "고개", level = 25, ring = 3, exp = .025, gold = 3 },
  { name = "정상", level = 35, ring = 4, exp = .03,  gold = 4 },
}
T.DUN_FREE, T.DUN_TIME, T.DUN_COUNT, T.DUN_WAVE = 2, 60, 24, 6      -- 하루 입장(던전마다) · 초 · 마리 · 한 번에 나오는 수

-- ── 요일 던전(2027-01-01 사용자 결정): 그 요일의 동물만 나오고, 그 동물 조각과 그 오행 능력치를 많이 준다 ──
-- 월 = 음, 화 = 화, 수 = 수, 목 = 목, 금 = 금, 토 = 토, 일 = 양. 음양은 전통대로 지지 차례의 홀짝(쥐 = 양, 소 = 음), 월·일은 달(태음)과 해(태양)라 전통과도 맞는다
-- 단계는 레벨에 맞춰 저절로(고를 것 없이 입장 한 번). 조각·능력치 수는 임시
T.WEEK_DUN = 5                                    -- g.dunUsed의 칸 번호(1~4는 경험치 던전)
T.WEEK_STAGE = {                                  -- 다 잡으면 그날 동물 하나의 조각 덤: 등급·수
  { level = 1,  ring = 1, grade = 1, bonus = 10 },
  { level = 15, ring = 2, grade = 2, bonus = 5 },
  { level = 25, ring = 3, grade = 3, bonus = 3 },
  { level = 35, ring = 4, grade = 4, bonus = 2 },
}
T.WEEK_GAIN = 3                                   -- 오행 능력치: 같은 고리 들판 몬스터의 몇 배
T.WEEK_ANIMALS = { [0] = { 1, 3, 5, 7, 9, 11 }, { 5, 6 }, { 0, 11 }, { 2, 3 }, { 8, 9 }, { 1, 4, 7, 10 }, { 0, 2, 4, 6, 8, 10 } }
T.WEEK_ELEMENT = { [0] = -1, 1, 4, 0, 3, 2, -1 }  -- 그날의 오행(-1 = 음양의 날)
function T.weekday(day) return (day + 3) % 7 end  -- 0 월 … 6 일(1970-01-01은 목요일)
function T.weekStage(g) local s = 1; for i = 2, #T.WEEK_STAGE do if g.level >= T.WEEK_STAGE[i].level then s = i end end return s end

-- ── 바위 깨기(2027-01-01 사용자 결정): 가만히 있는 아주 큰 바위를 제한 시간 안에 온 힘으로 깬다. 모든 오행이 강하게(강함 ×2, R.STRONG) 때린다 ──
-- 깨면 보상을 받고 다음 바위가 나온다. 못 깨도 잃는 것이 없고 몇 번이든 다시(보상은 바위마다 처음 깰 때 한 번뿐이라 되풀이해 벌 수 없다). 수치는 임시
T.ROCKS = { "흙바위", "이끼 돌", "화강암", "석탄 바위", "구리 바위", "철 바위", "은 바위", "황금 바위", "자수정", "에메랄드", "루비", "다이아몬드" }
T.ROCK_TIME, T.ROCK_END = 30, 1.6                 -- 제한 시간 · 깨진 뒤 나갈 때까지(초)
-- 단단함(2027-01-01 사용자 결정 "훨씬 많이": 처음 값의 5배에서 뒤로 갈수록 45배까지). 견줄 값 = 모의로 잰 팀의 30초 피해(가운데 값): 1분 1200 · 5분 2700 · 20분 5500 · 1시간 1만 2천 · 3시간 4만 4천 · 6시간 14만 7천
T.ROCK_HP = { 4500, 12000, 30000, 70000, 150000, 320000, 700000, 1.5e6, 3.5e6, 8e6, 2e7, 5e7 }
T.ROCK_MORE = 2                                   -- 다이아몬드 다음부터는 같은 다이아몬드가 이만큼씩 단단해진다
local ROCK_GIFT = { { "scrolls", 1 }, { "stones", 1 }, { "luck", 2 } }
function T.rockLook(n) return min(n, #T.ROCKS) end
function T.rockHp(n) return T.ROCK_HP[T.rockLook(n)] * T.ROCK_MORE ^ (n - T.rockLook(n)) end
function T.rockName(n) return T.ROCKS[T.rockLook(n)] .. (n > #T.ROCKS and " " .. n - #T.ROCKS + 1 or "") end
function T.rockGift(n) local a = ROCK_GIFT[(n - 1) % 3 + 1]; return a[1], a[2] + floor((n - 1) / 6) * a[2] end      -- 여섯 바위마다 한 몫씩 늘어난다

local LISTS = { dayN = 7, dayGot = 6, dayBox = 5, weekN = 7, weekGot = 6, weekBox = 5, total = 7, achGot = 8, dunUsed = 5 }
local function zero(t, n) for i = 1, n do t[i] = 0 end end
function T.init(g)                      -- 새 게임·옛 저장에 빈 칸을 붙인다
  for k, n in pairs(LISTS) do
    g[k] = g[k] or {}
    for i = 1, n do g[k][i] = g[k][i] or 0 end
  end
  g.taskDay, g.taskWeek = g.taskDay or 0, g.taskWeek or 0
  g.rockNo = math.max(1, g.rockNo or 1)     -- 다음에 깰 바위(1부터)
  g.fateDay = g.fateDay or 0            -- 오늘의 운세를 마지막으로 본 날
  if (g.taskV or 0) < 1 then            -- 옛 저장: 그동안 먹은 동물 수를 업적에 이어 준다
    local n = 0
    for a = 1, 12 do n = n + g.eaten[a] end
    g.total[T.KILL], g.taskV = n, 1
  end
end
-- 날짜가 바뀌면 비운다(받지 않은 보상도 사라진다)
function T.roll(g, day, week)
  if g.taskDay ~= day then
    g.taskDay = day
    zero(g.dayN, 7); zero(g.dayGot, 6); zero(g.dayBox, 5); zero(g.dunUsed, 5)
  end
  if g.taskWeek ~= week then g.taskWeek = week; zero(g.weekN, 7); zero(g.weekGot, 6); zero(g.weekBox, 5) end
end
function T.add(g, k)
  g.dayN[k], g.weekN[k], g.total[k] = g.dayN[k] + 1, g.weekN[k] + 1, g.total[k] + 1
end
local OF = { wild = false, lone = T.LONE, elite = T.ELITE, boss = T.BOSS, box = T.BOX }
function T.kill(g, kind)
  if kind ~= "box" then T.add(g, T.KILL) end
  if OF[kind] then T.add(g, OF[kind]) end
end

-- 일일(which = "day")·주간("week") 묶음: 목록, 센 수, 받음 표시, 점수 상자, 연 상자
function T.group(g, which)
  if which == "day" then return T.DAILY, g.dayN, g.dayGot, T.DAY_BOX, g.dayBox end
  return T.WEEKLY, g.weekN, g.weekGot, T.WEEK_BOX, g.weekBox
end
function T.points(g, which)             -- 받은 줄의 점수 합
  local list, _, got = T.group(g, which)
  local n = 0
  for i = 1, #list do if got[i] == 1 then n = n + list[i].point end end
  return n
end
function T.have(g, a) return a.k and g.total[a.k] or a.value(g) end      -- 업적에서 지금까지 한 수
function T.achieved(g) local n = 0; for i = 1, #T.ACHIEVE do n = n + g.achGot[i] end return n end

-- 받을 수 있는가. what: "day"·"week"(줄 i) · "dayBox"·"weekBox"(상자 i) · "ach"(업적 i)
function T.can(g, what, i)
  if what == "day" or what == "week" then
    local list, n, got = T.group(g, what)
    return list[i] ~= nil and got[i] == 0 and n[list[i].k] >= list[i].need
  elseif what == "dayBox" then return T.BOX_AT[i] ~= nil and g.dayBox[i] == 0 and T.points(g, "day") >= T.BOX_AT[i]
  elseif what == "weekBox" then return T.BOX_AT[i] ~= nil and g.weekBox[i] == 0 and T.points(g, "week") >= T.BOX_AT[i]
  elseif what == "ach" then
    local a = T.ACHIEVE[i]
    local s = a and a.steps[g.achGot[i] + 1]
    return s ~= nil and T.have(g, a) >= s
  end
  return false
end
function T.amount(g, kind, n) return kind == "gold" and floor(n * g.stats.pouch + .5) or n end
-- 받기: 준 것의 종류와 수(못 받으면 nil)
function T.claim(g, what, i)
  if not T.can(g, what, i) then return nil end
  local gift, times = nil, 1
  if what == "ach" then
    g.achGot[i] = g.achGot[i] + 1
    gift, times = T.ACHIEVE[i].gift, g.achGot[i]
  elseif what == "dayBox" then g.dayBox[i] = 1; gift = T.DAY_BOX[i]
  elseif what == "weekBox" then g.weekBox[i] = 1; gift = T.WEEK_BOX[i]
  else
    local list, _, got = T.group(g, what)
    got[i] = 1
    gift = list[i].gift
  end
  local kind, n = gift[1], T.amount(g, gift[1], gift[2] * times)
  g[kind] = g[kind] + n
  return kind, n
end
-- 알림 점: tab 1 던전 · 2 일일 · 3 주간 · 4 업적
function T.news(g, tab)
  if tab == 1 then
    for i = 1, #T.DUNGEONS do if T.dunOpen(g, i) then return true end end
    return false
  elseif tab == 4 then
    for i = 1, #T.ACHIEVE do if T.can(g, "ach", i) then return true end end
    return false
  end
  local which, box = tab == 2 and "day" or "week", tab == 2 and "dayBox" or "weekBox"
  for i = 1, 6 do if T.can(g, which, i) then return true end end
  for i = 1, 5 do if T.can(g, box, i) then return true end end
  return false
end
function T.dunOpen(g, i)
  if i == T.WEEK_DUN then return g.dunUsed[i] < T.DUN_FREE end
  local d = T.DUNGEONS[i]
  return d ~= nil and g.level >= d.level and g.dunUsed[i] < T.DUN_FREE
end

return T
