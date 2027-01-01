-- 퀘스트 창(2026-12-31): 경험치 던전 · 일일 · 주간 · 업적 네 탭. 규칙은 src/game/tasks.lua, 여기서는 그리기만 한다.
-- 단추 id(main.lua가 받는다): tasks(창 열고 닫기) · taskTab(탭) · taskClaim_<what>(arg 줄 번호: 받기) · taskGo(하러 가기) · dunEnter(던전 번호) · dunLeave(나가기)
local R = require("src.game.rules")
local Art = require("src.view.art")
local T = R.Tasks
local floor, min, max = math.floor, math.min, math.max
local TV = { tab = 2, dayLeft = 0, weekLeft = 0 }     -- dayLeft·weekLeft: 초기화까지 남은 분(main.lua가 채운다)
local K                                          -- view.lua가 넘겨준 그리기 도구·색
local TABS = { { "던전", "icons/q-dungeon", "경험치 던전" }, { "일일", "icons/q-daily", "일일 퀘스트" }, { "주간", "icons/q-weekly", "주간 퀘스트" }, { "업적", "icons/q-achieve", "업적" } }
local CLAIM = { day = "taskClaim_day", week = "taskClaim_week", dayBox = "taskClaim_dayBox", weekBox = "taskClaim_weekBox", ach = "taskClaim_ach" }
local GIFT = { gold = "금화", luck = "다이아", stones = "승급석", scrolls = "주문서", incense = "행운 향", swift = "축지부" }
local ICON = { gold = "icons/q-coins", stones = "items/stone", scrolls = "items/scroll", incense = "items/incense", swift = "items/swift" }
local PURPLE, BLUE, JADE = { .36, .23, .5 }, { .2, .34, .5 }, { .42, .86, .38 }
local X, W = 32, 656                             -- 줄 왼쪽·너비

function TV.init(kit)
  K = kit
  for i = 1, #TABS do Art.get(TABS[i][2]) end
  for _, p in pairs(ICON) do Art.get(p) end
end
local function key(name, a) return name .. a end   -- memo 자리 이름
local function color(c, a) c = K.skin.fill(c); love.graphics.setColor(c[1], c[2], c[3], a or 1) end
function TV.giftText(kind, n) return GIFT[kind] .. " +" .. K.number(n) end

function TV.gift(kind, x, y, size, alpha)
  if kind == "luck" then K.diamond(x, y) else love.graphics.setColor(1, 1, 1); Art.icon(Art.get(ICON[kind]), x, y, size, alpha) end
end
-- 보상 칸: 그림 + 오른쪽 아래 수
local function cell(x, y, s, c)
  color(K.INK); K.prect(x, y, s, s, 8); color(c); K.prect(x + 4, y + 4, s - 8, s - 8, 6)
  color(K.EDGE); K.pframe(x, y, s, s, 8, 2)
end
local function giftCell(g, x, y, s, slotName, kind, n)
  cell(x, y, s, BLUE)
  TV.gift(kind, x + s / 2, y + s / 2 - 8, 72)
  K.outlined(K.memo(slotName, T.amount(g, kind, n), K.number), x, y + s - 36, s - 6, "right", 24, K.CREAM)
end
local function dot(x, y) love.graphics.setColor(1, 1, 1); love.graphics.circle("fill", x, y, 12); color(K.RED); love.graphics.circle("fill", x, y, 8) end
local function check(x, y, s) color(JADE); love.graphics.setLineWidth(8); love.graphics.line(x - s, y, x - s * .3, y + s * .7, x + s, y - s * .7) end
-- 줄 오른쪽 단추: 받기 · 하러 가기(이동) · 받음(표시)
local function action(g, what, i, x, y, w, h, done, go)
  if done then check(x + w / 2, y + h / 2, 20); return end
  if T.can(g, what, i) then
    local dy = K.button(CLAIM[what], i, x, y - 6, w, h + 12) and 4 or 0
    K.box(x, y + dy, w, h, K.GOLD, 10); K.text("받기", x, y + h / 2 - 17 + dy, w, "center", 36, K.INK)
  elseif go then
    local dy = K.button("taskGo", go, x, y - 6, w, h + 12) and 4 or 0
    K.box(x, y + dy, w, h, K.CARD, 10); K.text("이동", x, y + h / 2 - 17 + dy, w, "center", 36, K.CREAM)
  end
end
local GO = { [T.BOARD] = "pick", [T.DUNGEON] = "dungeon" }
local function progress(slotName, x, y, w, have, need)
  have = min(have, need)
  K.bar(x, y, w, 38, have / need, have >= need and K.GOLD or K.GREEN)
  K.outlined(K.memo(slotName, have * 1e6 + need, function() return K.number(have) .. "/" .. K.number(need) end), x, y + 3, w, "center", 24, K.CREAM)
end

-- 남은 시간(분) → "2일 3시간" · "3시간 5분" · "5분"
local function leftText(m)
  local d, h = floor(m / 1440), floor(m % 1440 / 60)
  if d > 0 then return d .. "일 " .. h .. "시간 뒤 초기화" end
  if h > 0 then return h .. "시간 " .. m % 60 .. "분 뒤 초기화" end
  return m % 60 .. "분 뒤 초기화"
end

-- 점수 길: 왼쪽 도장 + 지금 점수, 20점마다 보상함
local function track(g, which, x, y, w)
  local pts = T.points(g, which)
  local boxWhat = which == "day" and "dayBox" or "weekBox"
  local opened = g[boxWhat]
  local from, span = x + 36, w - 84
  K.bar(from, y + 26, span, 28, pts / 100, K.GOLD)
  love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-point"), x + 34, y + 38, 68)
  K.outlined(K.memo(key("tvp", which), pts, tostring), x - 6, y + 80, 80, "center", 24, K.GOLD)
  for i = 1, #T.BOX_AT do
    local cx = from + span * T.BOX_AT[i] / 100
    local can, got = T.can(g, boxWhat, i), opened[i] == 1
    local dy = K.button(CLAIM[boxWhat], i, cx - 46, y - 14, 92, 124) and 4 or 0
    if can then color(K.GOLD, .35 + .2 * math.sin(K.time() * 5)); love.graphics.circle("fill", cx, y + 38, 44) end
    love.graphics.setColor(1, 1, 1); Art.icon(Art.get(got and "icons/q-box-open" or "icons/q-box"), cx, y + 38 + dy, 68, got and .5 or 1)
    K.outlined(K.memo(key("tvb", i), T.BOX_AT[i], tostring), cx - 40, y + 80, 80, "center", 24, got and K.DIM or K.CREAM)
    if can then dot(cx + 34, y + 4) end
  end
end

local function group(g, which)
  local list, n, got = T.group(g, which)
  track(g, which, X, 172, W)
  for i = 1, #list do
    local q, y = list[i], 306 + (i - 1) * 134
    local done = got[i] == 1
    color(K.INK); K.prect(X, y, W, 124, 12); color(K.CARD); K.prect(X + 4, y + 4, W - 8, 116, 10); color(K.EDGE); K.pframe(X, y, W, 124, 12, 2)
    cell(X + 14, y + 14, 96, PURPLE)
    love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-point"), X + 62, y + 54, 60)
    K.outlined(K.memo(key(which, i), q.point, tostring), X + 14, y + 74, 90, "right", 24, K.CREAM)
    giftCell(g, X + 120, y + 14, 96, key(which == "day" and "tvdg" or "tvwg", i), q.gift[1], q.gift[2])
    K.text(q.text, X + 232, y + 18, 300, "left", 24, done and K.DIM or K.CREAM)
    progress(key(which == "day" and "tvdh" or "tvwh", i), X + 232, y + 66, 270, n[q.k], q.need)
    action(g, which, i, X + 520, y + 28, 120, 68, done, GO[q.k])
    if done then color(K.INK, .45); K.prect(X, y, W, 124, 12); check(X + 580, y + 62, 20) end
  end
end

local function achieve(g)
  K.bar(X + 70, 198, W - 76, 40, T.achieved(g) / T.STEPS, K.GOLD)
  K.outlined(K.memo("tvach", T.achieved(g), function(v) return v .. "/" .. T.STEPS end), X + 70, 202, W - 76, "center", 24, K.CREAM)
  love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-achieve"), X + 36, 218, 68)
  for i = 1, #T.ACHIEVE do
    local a, y = T.ACHIEVE[i], 276 + (i - 1) * 105
    local step = g.achGot[i] + 1
    local done = step > #a.steps
    local s = min(step, #a.steps)
    color(K.INK); K.prect(X, y, W, 98, 12); color(K.CARD); K.prect(X + 4, y + 4, W - 8, 90, 10); color(K.EDGE); K.pframe(X, y, W, 98, 12, 2)
    giftCell(g, X + 10, y + 8, 82, key("tvag", i), a.gift[1], a.gift[2] * s)
    K.text(a.text, X + 108, y + 10, 230, "left", 24, done and K.DIM or K.CREAM)
    for k = 1, #a.steps do color(k < step and K.GOLD or K.LINE); K.prect(X + 498 - (#a.steps - k + 1) * 24, y + 20, 16, 16, 0) end   -- 단계 점
    progress(key("tvah", i), X + 108, y + 50, 390, T.have(g, a), a.steps[s])
    action(g, "ach", i, X + 520, y + 15, 120, 64, done, a.go or GO[a.k])
  end
end

local function dungeons(g)
  K.text("60초 안에 괴물 24마리", X, 178, W, "left", 24, K.CREAM)
  K.text("모두 잡으면 금화 덤", X, 216, W, "left", 24, K.GOLD)
  for i = 1, #T.DUNGEONS do
    local d, y = T.DUNGEONS[i], 276 + (i - 1) * 208
    local locked, left = g.level < d.level, T.DUN_FREE - g.dunUsed[i]
    color(K.INK); K.prect(X, y, W, 196, 14); color(K.CARD); K.prect(X + 4, y + 4, W - 8, 188, 12); color(K.EDGE); K.pframe(X, y, W, 196, 14, 2)
    color(K.INK); K.prect(X + 16, y + 20, 156, 156, 10); color(PURPLE); K.prect(X + 20, y + 24, 148, 148, 8)
    love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-dungeon"), X + 94, y + 98, 132)
    K.outlined(d.name, X + 192, y + 16, 150, "left", 48, K.CREAM)
    K.text(K.memo(key("tvdl", i), d.level, K.level), X + 310, y + 30, 130, "left", 24, K.DIM)
    cell(X + 192, y + 78, 96, BLUE); love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-exp"), X + 240, y + 118, 60)
    K.outlined(K.memo(key("tvde", i), R.expNeed(g.level) * d.exp * T.DUN_COUNT * g.stats.exp, K.number), X + 180, y + 138, 104, "right", 24, K.CREAM)
    giftCell(g, X + 300, y + 78, 96, key("tvdc", i), "gold", d.gold)
    if locked then
      color(K.INK, .6); K.prect(X, y, W, 196, 14)
      K.lock(X + 540, y + 70, 1)
      K.outlined(K.memo(key("tvdk", i), d.level, function(v) return "LV " .. v .. " 열림" end), X + 440, y + 106, 200, "center", 24, K.CREAM)
    else
      K.text(K.memo(key("tvdn", i), left, function(v) return "오늘 " .. v .. "/" .. T.DUN_FREE end), X + 440, y + 34, 200, "center", 24, left > 0 and K.CREAM or K.DIM)
      local on = left > 0 and not g.dun
      local dy = K.button("dunEnter", i, X + 440, y + 80, 200, 96) and 4 or 0
      K.box(X + 440, y + 84 + dy, 200, 80, on and K.GOLD or K.LINE, 12); K.text("입장", X + 440, y + 107 + dy, 200, "center", 36, on and K.INK or K.DIM)
      if on then dot(X + 634, y + 86) end
    end
  end
end

function TV.draw(g)
  local tab = TV.tab
  K.veil(); K.button("panel", nil, 12, 12, 696, 1256)
  K.panel(12, 12, 696, 1256); K.plaque(TABS[tab][3], 230, 30, 396)
  if tab < 4 then
    K.text(K.memo("tvleft", tab == 3 and TV.weekLeft or TV.dayLeft, leftText), X, 104, 560, "left", 24, K.GREEN)
  else K.text("단계마다 보상", X, 104, 560, "left", 24, K.DIM) end
  K.close("tasks")
  if tab == 1 then dungeons(g) elseif tab == 4 then achieve(g) else group(g, tab == 2 and "day" or "week") end
  for i = 1, #TABS do
    local x, on = X + (i - 1) * 166, i == tab
    local dy = K.button("taskTab", i, x, 1126, 158, 126) and 4 or 0
    K.box(x, 1130 + dy, 158, 116, on and K.GOLD or K.CARD, 12)
    love.graphics.setColor(1, 1, 1); Art.icon(Art.get(TABS[i][2]), x + 79, 1172 + dy, 64)
    K.text(TABS[i][1], x, 1208 + dy, 158, "center", 24, on and K.INK or K.CREAM)
    if T.news(g, i) then dot(x + 146, 1138) end
  end
end

function TV.news(g) for i = 1, #TABS do if T.news(g, i) then return true end end return false end

-- 던전 안: 남은 시간 · 잡은 수 · 나가기
-- 던전 안에 남는 단 하나의 표시(2027-01-01 사용자 요청 "전투 화면만"): 맨 위 한 줄에 남은 시간 · 막대 · 나가기
function TV.hud(g)
  local u, rock = g.dun, nil
  if u.rock then for i = 1, #g.enemies do if g.enemies[i].rock then rock = g.enemies[i] end end end
  K.outlined(K.memo("tvht", max(0, math.ceil(u.time)), function(v) return v .. "초" end), 24, 30, 100, "left", 48, u.time < 10 and K.RED or K.GOLD)
  local f = not u.rock and u.kills / T.DUN_COUNT or rock and max(0, rock.hp) / rock.maxHp or 0
  K.bar(136, 38, 424, 36, f, u.rock and K.RED or K.GREEN)
  K.outlined(u.rock and K.memo("tvhr", u.rock * 1000 + math.ceil(f * 100), function(v) return T.rockName(floor(v / 1000)) .. "  " .. v % 1000 .. "%" end)
    or K.memo("tvhk", u.kills, function(v) return v .. "/" .. T.DUN_COUNT .. " 마리" end), 136, 40, 424, "center", 24, K.CREAM)
  local dy = K.button("dunLeave", nil, 576, 14, 140, 88) and 4 or 0
  K.box(584, 24 + dy, 120, 64, K.LINE, 10); K.text("나가기", 584, 39 + dy, 120, "center", 24, K.CREAM)
end

return TV
