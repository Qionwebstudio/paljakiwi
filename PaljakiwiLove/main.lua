-- 팔자키우기 시작점: 창 맞춤·입력·저장·시간 진행. 규칙은 src/game(순수 Lua), 그리기는 src/view.
local VIEW_W, VIEW_H = 720, 1280      -- 게임 좌표(세로). 창 크기에 맞춰 비율대로 늘린다
local SAVE_FILE = "field.txt"
local STEP = 1 / 60
local STICK = 92                      -- 끌기 최대 길이

local R, M, Save, V, Sfx
local game                            -- nil이거나 born이 0이면 내 사주 고르기 화면
local scale, offsetX, offsetY = 1, 0, 0
local saveTimer, heldTime, carry, clockTimer = 0, 0, 0, 1
local readOnly = false                -- 확인용 실행은 저장하지 않는다
local oldHand = { -1, -1, -1, -1 }    -- 명식판 연출용: 바꾸기 전 명식(재사용)

-- 난수 주입 규칙(AGENTS.md): 규칙 함수에는 draw(n) → 0..n-1 을 넘긴다
local function draw(n) return love.math.random(0, n - 1) end

local function fit()
  local w, h = love.graphics.getDimensions()
  scale = math.min(w / VIEW_W, h / VIEW_H)
  offsetX = math.floor((w - VIEW_W * scale) / 2 + .5)
  offsetY = math.floor((h - VIEW_H * scale) / 2 + .5)
end

local function choosing() return not game or game.born == 0 end
-- 날짜(그 지역 시간): 0시·월요일 0시에 퀘스트를 비우고, 남은 시간을 화면에 넘긴다
local function clock()
  local t = os.date("*t")
  local day = require("src.saju.saju").daysFromCivil(t.year, t.month, t.day)
  if game then R.Tasks.roll(game, day, math.floor((day + 3) / 7)) end       -- 1970-01-01은 목요일
  if game and not choosing() and not V.practice and not readOnly then       -- 7일 출석: 처음 들어온 때와 새 날이 된 때, 받을 선물이 있으면 창을 띄운다
    R.Attend.roll(game, day)
    if R.Attend.can(game) and V.attendDay ~= day then V.attendDay, V.attendWait = day, true end
  end
  V.sv.date = { year = t.year, month = t.month, day = t.day, wday = t.wday, num = day }      -- 오늘의 운세가 보는 날짜
  V.tv.dayLeft = 1440 - t.hour * 60 - t.min
  V.tv.weekLeft = V.tv.dayLeft + (6 - (day + 3) % 7) * 1440
end

local function paint() if choosing() then V.drawBirth(game and game.animal) else V.draw(game) end end

local function save()
  if not game or readOnly then return end
  -- 쓰다가 꺼져도 되살릴 수 있게 직전 저장을 남긴다
  local old = love.filesystem.read(SAVE_FILE)
  if old and Save.decode(old) then love.filesystem.write(SAVE_FILE .. ".bak", old) end
  R.snapshot(game)
  love.filesystem.write(SAVE_FILE, Save.encode(game, os.time()))
end

local function loadSave()
  for _, name in ipairs({ SAVE_FILE, SAVE_FILE .. ".bak" }) do
    local text = love.filesystem.read(name)
    local g, time
    if text then g, time = Save.decode(text) end
    if g then
      game = R.start(g, draw)
      R.elapse(game, math.max(0, os.time() - time))
      return
    end
  end
end

-- 확인용: 장면별 그림을 720×1280으로 저장 폴더에 남긴다(저장 파일은 건드리지 않는다)
local RUSH = 8                                                    -- 연습 모드 이동 "빠르게": 걸음의 몇 배(2027-01-02 사용자 요청 "미친듯이 빠르게")
local PLENTY = 999999999                                           -- 연습 모드의 금전·다이아
local practice, practiceSet, practiceSkill, practiceStep, practiceLevel, act       -- 연습 모드 · 단추 처리(아래)
local function shots()
  local canvas = love.graphics.newCanvas(VIEW_W, VIEW_H)
  local function quiet() end
  -- PNG로 바꾸는 일이 오래 걸려 일꾼 넷에게 나눠 맡긴다(밀린 그림은 8장까지만)
  local todo, done, workers, sent = love.thread.getChannel("png"), love.thread.getChannel("png-done"), {}, 0
  for i = 1, 4 do
    workers[i] = love.thread.newThread('require("love.image")\nlocal a, b = ... while true do local j = a:demand() if not j then break end j[1]:encode("png", j[2]) b:push(1) end')
    workers[i]:start(todo, done)
  end
  -- --only 이름,이름 : 그 이름으로 시작하는 장면만. --part 2/4 : 장면을 넷으로 나눈 둘째 몫만(run.ps1이 넷을 함께 돌린다). 흐름 확인은 늘 끝까지 한다
  local only, part, parts, turn = nil, 1, 1, 0
  for n, a in ipairs(arg) do
    if a == "--only" then only = {}; for w in arg[n + 1]:gmatch("[^,]+") do only[#only + 1] = w end end
    if a == "--part" then part, parts = arg[n + 1]:match("(%d+)/(%d+)"); part, parts = tonumber(part), tonumber(parts) end
  end
  local function shoot(name)
    turn = turn + 1
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear()
    paint()
    love.graphics.setCanvas()
    local want = turn % parts == part - 1
    if only then want = false; for _, w in ipairs(only) do if name:sub(1, #w) == w then want = true end end end
    if not want or name == "touch" then return end
    todo:push({ canvas:newImageData(), "shot-" .. name .. ".png" }); sent = sent + 1
    while sent - done:getCount() > 8 do love.timer.sleep(.001) end
    if sent % 20 == 0 then collectgarbage() end
    print(love.filesystem.getSaveDirectory() .. "/shot-" .. name .. ".png")
  end
  local function run(seconds, mx, my)
    for _ = 1, seconds * 60 do R.step(game, STEP, mx or 0, my or 0); V.consume(game, quiet); V.update(game, STEP) end
  end
  love.math.setRandomSeed(8)
  V.birth.year, V.birth.month, V.birth.day, V.birth.hour, V.birth.pillars = 1994, 6, 15, 4, nil
  for _ = 1, 120 do V.update(nil, STEP) end; print("첫 화면(저장 없음) 움직임 확인 통과")      -- 게임이 아직 없을 때도 멈추지 않아야 한다(2027-01-02 여기서 게임이 안 열렸다)
  V.birth.sex = 1; shoot("birth"); V.reading = true; shoot("saju-first"); V.sv.toggleDeep(); for n = 1, 14 do V.sv.deepView.at = (n - 1) * 870; shoot("deep" .. n) end; V.sv.deepView.at = V.sv.deepView.luckAt or 0; shoot("deep-luck"); V.birth.sex = 0; V.sv.deepView.at = V.sv.deepView.luckAt or 0; shoot("deep-sex"); V.birth.sex = 1; V.sv.toggleDeep(); V.reading = false
  V.birth.hour, V.birth.pillars, V.birth.guess = -1, nil, nil; shoot("birth-unknown")   -- 시 모름: 시주 무작위
  V.birth.hour, V.birth.pillars = 4, nil
  do                                                          -- 입력 → 내 사주 → 다시 고르기 → 시작 → 프로필 → 부적 → 운세를 실제로 눌러 본다
    local bad = 0
    local function touch(x, y) shoot("touch"); x, y = x * scale + offsetX, y * scale + offsetY; love.mousepressed(x, y, 1); love.mousereleased(x, y, 1) end
    local function want(name, ok) if not ok then bad = bad + 1; print("사주 흐름 실패: " .. name) end end
    V.birth.sex = 0; touch(360, 1190); want("남·여 먼저", V.askSex and not V.reading); touch(460, 530); want("여자", V.birth.sex == 2); touch(250, 530); want("남자", V.birth.sex == 1); touch(360, 1190); want("내 사주 보기", V.reading and not game); touch(604, 44); want("처음에도 사주 자세히", V.sv.deep); touch(360, 1200); want("자세히 닫기", not V.sv.deep and V.reading); touch(140, 1200); want("다시 고르기", not V.reading and not game)
    touch(360, 1190); touch(500, 1200); want("시작", game and game.sex == 1 and game.animal == 10 and game.natal[3] == 8 and not V.reading); run(.1)
    touch(62, 58); want("프로필 = 내 사주", V.profile); touch(604, 44); want("사주 자세히", V.sv.deep); touch(580, 1198); want("내 풀이로", V.sv.deepView.at > 1000); touch(360, 1200); want("자세히 닫기", not V.sv.deep and V.profile); touch(360, 1200); want("닫기", not V.profile)
    touch(252, 262); want("운세 열기", V.fate and not V.sv.news(game)); touch(540, 150); want("내일의 운세", V.sv.ahead == 1); touch(180, 150); want("오늘의 운세", V.sv.ahead == 0); touch(360, 1200); want("운세 닫기", not V.fate)
    print(bad == 0 and "사주 흐름 확인 통과" or "사주 흐름 확인 실패 " .. bad)
  end
  game = R.new(R.birth(V.birthPillars(), { V.birth.year, V.birth.month, V.birth.day, V.birth.hour }, V.birth.sex), draw)
  run(.2); V.noticeTime = 0; shoot("village")
  V.hint = false
  -- 확인용으로 힘을 올려 섬마다 한 장
  local function visit(name, level, i, t, side, hp)     -- t: 큰길의 어디쯤(0..1)
    game.level, game.island = level, i; game[R.LV[level >= 22 and 3 or level >= 10 and 2 or 1]][game.animal + 1] = 1; R.refresh(game)
    game.x, game.y = M.along(i, t); game.y = game.y + side; game.hp, game.scan = game.stats.hp, 0
    run(1.2); game.hp = game.stats.hp * hp; V.flash, V.noticeTime = 0, 0; shoot(name)
  end
  visit("road", 1, 1, .06, 0, 1)
  visit("wood", 5, 1, .15, 260, .9)
  -- 다시 나오기 표시: 가까운 무리 하나를 다 잡힌 것으로 두고 한 장(무리마다 시계 하나)
  local best, bd
  for _, p in ipairs(game.packs) do
    local d = (p.hx - game.x) ^ 2 + (p.hy - game.y) ^ 2
    if p.dir == game.island and (not bd or d < bd) then best, bd = p, d end
  end
  if best then
    for _, e in ipairs(best.members) do e.dead = R.HOLD end
    best.dead = R.respawn(best) * .6
  end
  game.scan = 0; run(.05); V.noticeTime = 0; shoot("respawn")
  -- 혼자 다니는 센 요괴 옆에서 한 장
  for _, e in ipairs(game.enemies) do
    if e.kind == "lone" and e.dir == game.island then game.x, game.y, game.hp, game.scan = e.hx + 200, e.hy - 80, game.stats.hp, 0; break end
  end
  run(.1); V.noticeTime = 0; shoot("monster")
  local near, nd = nil, nil                          -- 피해 숫자 쌓임: 가장 가까운 상대 하나에 6번(5줄만 보임) + 내 동물 둘
  for _, e in ipairs(game.near) do local d = (e.x - game.x) ^ 2 + (e.y - game.y) ^ 2; if e.dead <= 0 and e.kind ~= "box" and (not nd or d < nd) then near, nd = e, d end end
  for _, e in ipairs({ near }) do
    if e then
      for n = 1, 6 do V.pushDmg(e, V.number(n * 1234), n % 3 == 0 and V.STRONG or n % 3 == 1 and V.WEAK or V.CREAM_DMG, n == 4 or n == 5, n % 2 == 0, (n - 1) % 5 + 1, n % 3 == 0 and V.STRONG or n % 3 == 2 and V.CREAM_DMG or nil); for _ = 1, 3 do V.dmgUpdate(.04) end end
      break
    end
  end
  V.pushDmg(game, "-52", V.RED_DMG); V.dmgUpdate(.2); V.pushDmg(game, "-48", V.RED_DMG); V.dmgUpdate(.3)
  shoot("damage")
  for _, kind in ipairs({ "boss", "elite" }) do       -- 신수·우두머리 체력 막대(몸 크기에 맞춰 길다)
    for _, e in ipairs(game.enemies) do
      if e.kind == kind and e.dir ~= M.TOWN then game.island, game.x, game.y, game.hp, game.scan = e.dir, e.x + 200, e.y + 140, game.stats.hp, 0; break end
    end
    run(.05); V.noticeTime = 0; shoot("bar-" .. kind)
  end
  game.absorb = { 84, 132, 61, 45, 97 }; game.power = { 61, 45, 97, 840, 132 }; game.hand = { 48, 12, 26, 9 }; game.luck = 4
  game.gold, game.pouch = 5000, 20; R.refresh(game)
  visit("fire", 16, 2, .4, 300, .6)
  visit("earth", 20, 3, .27, 0, .8)
  visit("metal", 26, 4, .62, -350, .45)
  visit("water", 34, 5, 1, 170, .2)
  for i = 1, 6 do visit("stair" .. i, 34, i, ({ .12, .3, .2, .5, .72, .2 })[i], 0, 1) end      -- 계단 길: 섬마다 큰길의 비스듬한 곳
  for n, t in ipairs({ .15, .45, .6, .8, .9 }) do visit("bridge" .. n, 34, 5, t, 0, 1) end
  do local gaps = V.fine.gaps(); print(gaps == 0 and "수 섬 다리 이어짐 확인 통과" or "수 섬 다리 이어짐 확인 실패 " .. gaps) end
  local hx = M.HX
  for n, at in ipairs({ { hx, 220 }, { 1100, -60 }, { 0, 1450 }, { hx + 60, -210 }, { hx, -60 }, { hx - 400, 300 }, { hx + 400, 420 }, { hx, 560 }, { 700, 1250 }, { 1504, 1250 }, { hx + 560, 110 }, { hx - 620, 40 }, { -96, -560 }, { hx - 380, -340 }, { -1330, -150 } }) do   -- 배꽃 마을: 마당 · 순례길 들머리 · 결투장 · 집·우물 · 결투장 가는 샛길 · 마을 들머리 장승
    game.island, game.x, game.y, game.hp, game.scan = M.TOWN, at[1], at[2], game.stats.hp, 0; run(.3); V.portal, V.shop, V.noticeTime = false, false, 0; shoot("town" .. n)
  end
  do                                                     -- 대장간: 앞에 서도 창이 안 열리고, 건물을 누르면 장신구 강화 창
    V.shop, V.gear = false, false
    game.x, game.y, game.scan = M.SMITH.x, M.SMITH.y + 60, 0; run(.5); V.noticeTime = 0; shoot("town-smith")
    local idle, px, py = not V.shop and not V.gear, nil, nil
    for y = 300, 700, 20 do for x = 200, 520, 20 do if V.hit(x, y) == "smith" then px, py = x, y end end end
    if px then love.mousepressed(px * scale + offsetX, py * scale + offsetY, 1); love.mousereleased(0, 0, 1) end
    print(idle and V.gear and not V.shop and "대장간 확인 통과" or "대장간 확인 실패"); V.gear = false
  end
  do                                                 -- 마을 울타리: 순례길을 따라 한 장씩
    game.island = M.TOWN
    for n, t in ipairs({ .12, .26, .36, .5, .62, .7, .8, .93 }) do game.x, game.y = M.routeAt(t); game.hp, game.scan = game.stats.hp, 0; run(.1); V.noticeTime = 0; shoot("wall" .. n) end
    for i = 1, 5 do                                  -- 포탈 다섯: 꺼짐과 문지기 → 켜짐
      local s = M.gates[M.TOWN][i]
      game.opened[i], game.x, game.y, game.hp, game.scan = 0, (s.inX + s.bossX) / 2 + 150, (s.inY + s.bossY) / 2, game.stats.hp, 0; run(.05); V.noticeTime = 0; shoot("keeper" .. i)
      game.opened[i], game.x, game.y, game.hp, game.scan = 1, s.inX, s.inY + 40, game.stats.hp, 0; run(.05); V.noticeTime = 0; shoot("keeper" .. i .. "-on")
      local b = M.gates[i][3]
      game.island, game.x, game.y, game.scan = i, b.inX, b.inY, 0; run(.2); V.flash, V.noticeTime = 0, 0; shoot("keeper" .. i .. "-isle"); game.island = M.TOWN
    end
    for i = 1, 5 do game.opened[i] = i % 2 end      -- 지도: 켜진 것과 꺼진 것이 섞여 보이게
    game.x, game.y = M.homeAt(M.TOWN); V.map = true; shoot("town-map"); V.world = true; shoot("town-world"); V.map, V.world = false, false
    for i = 1, 5 do game.opened[i] = 1 end
    game.x, game.y = M.HX, 220; run(.1); V.portal = false
  end
  V.quest = true; shoot("quest"); V.quest = false
  do                                                 -- 퀘스트 창 네 탭 · 던전 안
    local T = R.Tasks
    T.roll(game, 100, 14); V.tv.dayLeft, V.tv.weekLeft = 383, 383 + 1440 * 3
    for i, n in ipairs({ 100, 3, 0, 2, 1, 1, 0 }) do game.dayN[i], game.weekN[i], game.total[i] = n, n * 4, n * 13 end
    V.tasks = true
    R.claimTask(game, "day", 1); R.claimTask(game, "day", 2); R.claimTask(game, "dayBox", 1); V.consume(game, quiet); V.noticeTime = 0
    for tab = 1, 4 do V.tv.tab = tab; shoot("tasks" .. tab) end
    V.tasks = false
    V.week = true                                    -- 요일 던전: 화(둘)·토(넷)·일(여섯)과 던전 안
    for n, day in ipairs({ 103, 100, 101 }) do T.roll(game, day, 14); shoot("week" .. n) end
    V.week = false
    T.roll(game, 103, 14); R.enterDungeon(game, T.WEEK_DUN); run(2)
    for _, e in ipairs(game.enemies) do if e.dun then e.hp = 1 end end
    run(1.2); V.flash, V.noticeTime = 0, 0; shoot("week-dungeon"); R.leaveDungeon(game); V.consume(game, quiet); V.flash, V.noticeTime = 0, 0
    do                                                 -- 바위 깨기: 창과 때리는 모습(처음 · 반쯤 · 깨짐)
      V.week, V.wv.tab = true, 2; local was = game.rockNo; game.rockNo = 4; shoot("rock-menu"); V.week, V.wv.tab = false, 1
      for n, stage in ipairs({ 1, 3, 8, 12 }) do
        game.rockNo = stage; R.enterRock(game); run(.4)
        for _, e in ipairs(game.enemies) do if e.rock then e.hp = e.maxHp * (n == 1 and 1 or .35) end end
        run(.5); V.flash, V.noticeTime = 0, 0; shoot("rock" .. n)
        if n == 4 then for _, e in ipairs(game.enemies) do if e.rock then e.hp = 1 end end; for _ = 1, 90 do if game.dun.broken then break end; run(.02) end; run(.1); shoot("rock-break") end
        R.leaveDungeon(game); V.consume(game, quiet); V.flash, V.noticeTime = 0, 0
      end
      game.rockNo = was
    end
    R.enterDungeon(game, 1); run(3); V.flash, V.noticeTime = 0, 0; shoot("dungeon")
    do local seen, n = {}, 0                       -- 던전 안에서는 나가기 말고 누를 것이 없다
      for y = 0, 1279, 8 do for x = 0, 719, 8 do local id = V.hit(x, y); if id and not seen[id] then seen[id] = true; n = n + 1 end end end
      print(n == 1 and seen.dunLeave and "던전 화면 확인 통과" or "던전 화면 확인 실패")
    end
    R.leaveDungeon(game); V.consume(game, quiet); V.flash, V.noticeTime = 0, 0
  end
  for _, e in ipairs(game.enemies) do                -- 아이템 상자 옆에서 한 장
    if e.kind == "box" and e.dir == 1 then game.island, game.x, game.y, game.scan = 1, e.hx + 180, e.hy + 40, 0; run(.1); V.noticeTime = 0; shoot("box"); break end
  end
  V.settings = true; shoot("settings"); V.settings = false; V.profile = true; shoot("profile"); V.profile = false
  V.sv.date = { year = 2027, month = 1, day = 1, wday = 6, num = 20819 }; V.fate = true; shoot("fate"); V.sv.date = { year = 2027, month = 1, day = 4, wday = 2, num = 20822 }; V.sv.ahead = 1; shoot("fate2"); V.sv.ahead = 0; V.fate = false
  R.Gear.take(game, 1, 3); game.gearLv[1], game.gearFail[1], game.scrolls, game.incense = 4, 1, 5, 2; V.gear = true; shoot("gear"); V.gv.slot = 2; shoot("gear-empty"); V.gv.slot, V.gear = nil, false; V.shop = true; shoot("shop"); V.shop = false
  for i = 1, 5 do                                   -- 섬마다 큰 지형물(첫째) 앞에서 한 장
    for n = 1, 2 do                               -- 지형물 둘 다
      local m = V.markSpot(i, n)
      if m then game.island, game.x, game.y = i, m[1] + 230, m[2] + 120; run(.1); V.noticeTime = 0; shoot("mark" .. i .. (n == 2 and "b" or "")) else print("지형물 자리 없음", i, n) end
    end
  end
  V.map = true; shoot("map"); V.panX, V.panY = -300, 120; shoot("map-pan"); V.world = true; shoot("world-pan"); V.world, V.panX, V.panY = false, 0, 0; for i = 1, 4 do game.island = i; shoot("map" .. i) end; game.island = M.TOWN; shoot("map-town"); game.island = 5; V.world = true; shoot("world"); V.map, V.world = false, false
  game.x, game.y = M.safe[5][1].padX, M.safe[5][1].padY; run(.1); V.noticeTime = 0; shoot("portal"); V.portal = false
  -- 명식판: 천명록 참고 그림과 같은 명식(戊辰 己酉 丁亥 戊辰 → 공명 둘·×2 성체), 연출 반쯤 장면, 유료 비용
  local Board, Gz = require("src.view.board"), require("src.saju.ganji")
  local function set(a, b, c, d) local h = game.hand; h[1], h[2], h[3], h[4] = a, b, c, d; R.refresh(game) end
  local function roll(what, i, row, f) local h = game.hand; local old = { h[1], h[2], h[3], h[4] }; f(); Board.startFx(what, i, row, old) end
  game.gold = 60; V.pick = true; shoot("pick"); V.pick = false; game.gold = 9000          -- 명식 뽑기 화면
  V.panel = true; R.openBoard(game); game.luck = math.max(game.luck, 5)
  set(Gz.index(4, 4), Gz.index(5, 9), Gz.index(3, 11), Gz.index(4, 4)); Board.update(game, 1, true); shoot("pillars")
  roll("all", nil, nil, function() R.rerollAll(game) end); Board.update(game, .3, true); shoot("pillars-roll"); Board.update(game, 3, true)
  roll("flip", 2, 0, function() R.flip(game, 2) end); Board.update(game, .19, true); shoot("pillars-flip"); Board.update(game, 3, true)
  roll("row", nil, 1, function() R.rerollRow(game, 1) end); Board.update(game, .1, true); shoot("pillars-row"); Board.update(game, 3, true)
  set(Gz.index(9, 11), Gz.index(3, 3), Gz.index(7, 7), Gz.index(0, 2))   -- 癸亥 丁卯 辛未 甲寅: 공명 둘(삼합이 서도 아무 표시 없음)
  Board.update(game, 1, true); shoot("pillars-combo")
  game.many = true; shoot("pillars-many"); game.many = false
  for k = 0, 2 do set(k * 4, k * 4 + 1, k * 4 + 2, k * 4 + 3); Board.update(game, 1, true); shoot("glyphs" .. k + 1) end      -- 글씨 확인: 천간 10·지지 12 모두
  set(Gz.index(9, 11), Gz.index(3, 3), Gz.index(7, 7), Gz.index(0, 2))
  game.boardGot = { { animal = 2, grade = 1, n = 10 }, { animal = 4, grade = 2, n = 20 }, { animal = 8, grade = 3, n = 40 }, { animal = 0, grade = 4, n = 160 } }   -- 확정 연출: 기둥마다 새끼·성체·왕·영수
  Board.burst(game.boardGot); Board.update(game, .3, true); shoot("board-burst-mid"); Board.update(game, 1, true); shoot("board-burst"); game.many = true; shoot("board-burst10"); game.many = false
  do                                                          -- 한번 더 단추를 진짜로 눌러 본다: 옛 판이 날아가고 새 판이 날아든다
    local y = 700
    while y < 1200 and V.hit(236, y) ~= "boardAgain" do y = y + 10 end
    love.mousepressed(236 * scale + offsetX, y * scale + offsetY, 1); love.mousereleased(0, 0, 1)
    print("한번 더 연출", Board.busy() and not Board.bursting() and "통과" or "실패")
  end
  Board.update(game, .1, true); shoot("board-again1"); Board.update(game, .16, true); shoot("board-again2"); Board.update(game, 2, true); shoot("board-again3")   -- 한번 더: 새 판이 날아든다
  Board.help = true; shoot("board-help"); Board.help = false
  V.panel = false; V.restart = true; shoot("restart"); V.restart = false
  -- 동물 칸: 동료 셋을 넣고 들판 한 장, 십이지 창 한 장
  game.gold, game.level = 9000, math.max(game.level, R.TEAM_OPEN[R.TEAM])   -- 소환 칸이 모두 열린 레벨
  for a = 1, 12 do game.shards[a] = (a * 7) % 9 end            -- 조각 몇 개씩(십이지 창 사진용)
  game.alv = { 3, 1, 0, 2, 1, 0, 1, 4, 0, 1, 0, 2 }; game.alv3[game.animal + 1] = 1; game.alv2[9], game.shards2[9] = 2, 3   -- 내 동물은 왕, 원숭이는 성체도
  R.place(game, 1, game.animal, 3)                             -- 내 동물 칸은 왕으로
  local k = 2
  for _, a in ipairs({ 0, 1, 8, 4, 6 }) do game.alv[a + 1] = math.max(1, game.alv[a + 1]); R.place(game, k, a); k = k + 1 end   -- 申子辰 삼합, 子午 충
  game.x, game.y = M.along(4, .62); game.y = game.y - 350; game.island = 4; game.hp, game.scan = game.stats.hp, 0
  run(1.5); V.flash, V.noticeTime = 0, 0; shoot("team-field")
  -- 동물 칸 손짓: 후보 줄(많음·대장 칸), 끌기(되는 칸·안 되는 칸), 프리셋
  R.savePreset(game, 1); game.presetA[8], game.presetA[7], game.presetT[7], game.presetT[8] = 0, game.animal, 3, 1
  V.strip.open(game, 3); V.strip.pop(9); shoot("bench"); V.strip.open(game, 1); shoot("bench-lead"); V.strip.close()
  V.strip.press(game, "slot", 3, 320, 1160); V.strip.move(130, 1150); shoot("slot-drag"); V.strip.move(300, 800); shoot("slot-out"); V.strip.cancel()
  V.strip.press(game, "slot", 1, 110, 1160); V.strip.move(330, 1130); game.team[3] = -1; shoot("slot-drag-no"); game.team[3] = 1; V.strip.cancel()
  do                                                          -- 손짓 전체를 입력 함수로: 누르기 → 후보 줄 → 바꾸기, 끌기, 넘기기, 프리셋
    local keepT, keepG, lv, animal, bad = {}, {}, {}, game.animal, 0
    for k = 1, 6 do keepT[k], keepG[k] = game.team[k], game.tgrade[k] end
    for a = 1, 12 do lv[a] = game.alv2[a]; game.alv2[a] = math.max(1, lv[a]) end
    local function at(x, y) return x * scale + offsetX, y * scale + offsetY end
    local function touch(x, y, x2, y2)
      shoot("touch"); local a, b = at(x, y); love.mousepressed(a, b, 1)
      if x2 then for i = 1, 5 do a, b = at(x + (x2 - x) * i / 5, y + (y2 - y) * i / 5); love.mousemoved(a, b) end end
      love.mousereleased(a, b, 1)
    end
    local function want(name, ok) if not ok then bad = bad + 1; print("손짓 실패: " .. name) end end
    touch(230, 1160); want("칸 누르면 후보 줄", V.strip.slot == 2 and #V.strip.list == 12)
    touch(600, 1030, 200, 1030); want("줄을 끌면 넘기기만", V.strip.slot == 2 and game.team[2] == keepT[2]); shoot("bench-scroll")
    touch(230, 1160); want("같은 칸을 또 누르면 닫힘", V.strip.slot == nil)
    touch(230, 1160); local c = V.strip.list[1]; touch(60, 1020); want("맨 왼쪽 = 가장 센 동물로 바뀜", game.team[2] == c.a and game.tgrade[2] == c.t and V.strip.slot == nil)
    local a2, a1 = game.team[2], game.team[1]
    touch(230, 1160, 120, 1150); want("부하를 대장 칸으로", game.animal == a2 and game.team[2] == a1)
    touch(230, 1160, 300, 700); want("칸 밖으로 끌면 빠짐", game.team[2] == -1 and #game.pals < 5); touch(110, 1160, 300, 700); want("대장은 안 빠짐", game.team[1] >= 0)
    touch(216, 1072); want("프리셋 1", R.presetOn(game, 1) and game.animal == animal)
    touch(230, 1160); touch(360, 900); want("다른 곳을 누르면 닫힘", V.strip.slot == nil and game.team[2] == keepT[2])
    touch(360, 1072); want("빈 프리셋은 그대로", R.presetOn(game, 1))
    V.list.reset(); V.team, V.slot = true, 2; touch(560, 980); want("저장 단추", V.strip.saving); touch(228, 980); want("3번에 저장", R.presetOn(game, 3) and not V.strip.saving)
    do                                                      -- 십이지 창 카드를 아래 칸으로 끌어 바꾸기·빈칸에 넣기, 넘기기와 섞이지 않기
      touch(80, 392, 414, 1060); want("없는 동물 카드는 안 들림", game.team[4] == keepT[4] and V.list.at(1).a == 12 and not V.list.at(1).own); V.list.reset()      -- 맨 앞 네 장은 사방신
      touch(612, 392, 414, 1060); want("카드를 4번째 칸에", game.team[4] == V.list.at(5).a and game.tgrade[4] == V.list.at(5).t and not V.animal)
      local was = game.team[5]; R.place(game, 5, -1); touch(80, 584, 510, 1060); want("빈칸에 카드 넣기", game.team[5] == V.list.at(6).a); if was >= 0 then R.place(game, 5, was) end
      local t4 = game.team[4]; touch(80, 800, 80, 500); want("위로 끌면 넘기기만", V.list.scroll > 0 and game.team[4] == t4 and not V.animal); V.list.reset()
      shoot("touch"); local a, b = at(612, 392); love.mousepressed(a, b, 1); love.mousemoved(at(560, 760)); love.mousemoved(at(414, 1050)); shoot("team-drag"); V.strip.cancel(); love.mousereleased(a, b, 1)
      touch(80, 392); want("그냥 누르면 동물 창", V.animal ~= nil); V.animal = nil
      touch(594, 64); want("느낌표 → 능력치 창", V.stat.open); shoot("stat-help"); touch(360, 260); want("줄을 누르면 계산식", V.stat.more == 3); shoot("stat-detail"); touch(20, 1250); want("밖을 누르면 계산식만 닫힘", V.stat.open and not V.stat.more); touch(20, 1250); want("밖을 누르면 창이 닫힘", not V.stat.open and V.team and not V.animal)
    end
    do V.team = false; local n, got = game.attendN, game.attendGot; game.attendN, game.attendGot = 2, 1; V.at.show(); touch(360, 300); want("출석: 누르면 받기", V.attend and game.attendGot == 2); touch(360, 300); want("출석: 다시 누르면 닫힘", not V.attend); game.attendN, game.attendGot = n, got; V.team = true end
    touch(700 - 372, 1068); want("창에서는 칸 고르기", V.slot == 3 and not V.strip.slot); V.team = false
    print(bad == 0 and "손짓 확인 통과" or "손짓 확인 실패 " .. bad)
    for a = 1, 12 do game.alv2[a] = lv[a] end
    for k = 1, 6 do game.team[k], game.tgrade[k] = keepT[k], keepG[k] end
    game.animal = animal; R.pals(game); R.refresh(game); V.noticeTime, V.flash = 0, 0
  end
  game.clock = 700; run(4); V.flash, V.noticeTime = 0, 0; shoot("night"); game.clock = 0; run(4)
  do                                                          -- 대장·부하 함께 때리기: 강함·약함·관련 없음이 섞인 팀(부하 왕 포함)
    local keep = { game.x, game.y, game.island, game.hp }
    local foe; for _, e in ipairs(game.enemies) do if e.kind == "lone" and e.dir == 3 and e.dead <= 0 then foe = e; break end end
    foe.hp, foe.maxHp, foe.atk, foe.evade = 1e9, 1e9, 0, 0
    game.island, game.x, game.y, game.scan, game.bite, V.pals0 = 3, foe.x - 100, foe.y + 10, 0, 0, nil
    for n = 1, 4 do
      for _ = 1, 200 do run(1 / 60); if game.hits >= n and game.pals[#game.pals] and game.bite < R.BITE_COOL - (n % 2 == 0 and .27 or .17) then break end end
      V.noticeTime = 0; shoot("fight" .. n)
    end
    do                                                        -- 요정 다섯: 새끼 대장 곁에 가만히 · 한 박자 늦게 · 따라붙기 · 함께 때리기
      local t, gr = { unpack(game.team) }, { unpack(game.tgrade) }
      local own = { unpack(game.alv) }
      for k = 1, 6 do local a = ({ 10, 0, 1, 2, 6, 9 })[k]; game.alv[a + 1] = math.max(1, game.alv[a + 1]); game.team[k], game.tgrade[k] = a, 1 end
      game.animal = 10; R.pals(game); R.refresh(game)
      local x, y = game.x, game.y
      game.x, foe.dead = foe.x - 420, 5; run(1.5); V.noticeTime, V.flash = 0, 0; shoot("fairy-rest")
      run(.15, -1); shoot("fairy-late"); run(.2, -1); shoot("fairy-chase"); run(.8); game.alv3[11], game.tgrade[1] = 1, 3; R.refresh(game); run(1); shoot("fairy-king"); game.tgrade[1] = 1; R.refresh(game)
      -- 등급이 달라도 부하 크기는 같다 · 대장이 돌면 반대편으로 날아간다
      game.alv2[1], game.alv3[2], game.alv4[3] = 1, 1, 1; game.tgrade[2], game.tgrade[3], game.tgrade[4] = 2, 3, 4; R.pals(game); R.refresh(game); run(1); V.noticeTime, V.flash = 0, 0; shoot("fairy-grades")
      game.face = -game.face; run(.37); shoot("fairy-turn"); run(.8); shoot("fairy-turned")
      game.tgrade[2], game.tgrade[3], game.tgrade[4] = 1, 1, 1; R.pals(game); R.refresh(game)
      foe.dead, game.x, game.y, game.scan = 0, foe.x - 105, foe.y + 6, 0; run(1)
      for n = 1, 4 do
        local cool = R.leadCool(game) - ({ .017, .1, .3, .5 })[n]                  -- 함께 때리는 순간 · 물러남 · 앞에서 기다림 · 다시 달려듦
        for _ = 1, 300 do local was = game.bite; run(1 / 60); if was > cool and game.bite <= cool and game.bite > 0 then break end end
        V.noticeTime, V.flash = 0, 0; shoot("fairy-hit" .. n)
      end
      for a = 1, 12 do game.alv[a] = own[a] end
      for k = 1, 6 do game.team[k], game.tgrade[k] = t[k], gr[k] end; game.animal = t[1]; R.pals(game); R.refresh(game); game.x, game.y = x, y
    end
    -- 원거리 대장(토끼)·원거리 부하
    local t, gr = { unpack(game.team) }, { unpack(game.tgrade) }
    game.alv[4], game.alv2[4], game.alv[3] = 1, 1, 1; R.place(game, 1, 3, 2); game.alv2[9] = 1; R.place(game, 2, 8, 2); R.place(game, 3, 2, 1)
    game.x, game.y, game.bite, game.hits = foe.x - 215, foe.y + 10, 0, 0
    for n = 1, 3 do
      for _ = 1, 200 do run(1 / 60); foe.x, foe.y = game.x + (n == 3 and 170 or 215), game.y + (n == 3 and 90 or -10)
        if n == 1 and #game.arrows > 1 and game.arrows[1].x > game.x + 60 or n == 2 and game.hits > 1 and (game.pals[2].back or 0) > .1 or n == 3 and (foe.rage or 0) > 60 then break end end
      if n == 2 then foe.kind = "elite" end
      V.noticeTime, V.flash = 0, 0; shoot("far" .. n)
    end
    foe.kind, foe.rage = "lone", 0
    for n = 1, 6 do                                           -- 원거리 부하 넷 + 근거리 하나: 다가가기·기운 모으기·쏘기(대장은 1~3 근거리, 4~6 원거리)
      if n % 3 == 1 then
        local all = n == 1 and { { 10, 1 }, { 0, 2 }, { 3, 2 }, { 4, 3 }, { 7, 2 }, { 2, 1 } } or { { 3, 2 }, { 0, 2 }, { 5, 3 }, { 4, 3 }, { 7, 2 }, { 8, 3 } }
        for k = 1, 6 do local a, l = all[k][1], all[k][2]; game[R.LV[l]][a + 1] = math.max(1, game[R.LV[l]][a + 1]); game.team[k], game.tgrade[k] = a, l end
        game.animal = game.team[1]; R.pals(game); R.refresh(game); game.arrows = {}
        game.x, game.y = foe.x + (n == 1 and -100 or 150), foe.y + (n == 1 and 6 or 150); game.hits = 0
        for _ = 1, 400 do run(1 / 60); foe.x, foe.y = game.x + (n == 1 and 100 or -150), game.y - (n == 1 and 6 or 150); if game.hits > 0 then break end end
      end
      for _ = 1, 200 do run(1 / 60); local p = game.pals[1]
        if n % 3 == 1 or n % 3 == 2 and (p.wind or 0) > .8 or n % 3 == 0 and (p.recoil or 0) > .5 then break end end
      V.noticeTime, V.flash = 0, 0; shoot("volley" .. n)
    end
    for n = 1, 4 do                                           -- 원거리 부하 다섯: 대장과 몬스터가 나란히(왼쪽·오른쪽) · 몬스터가 위 · 아래
      local all = { { 3, 2 }, { 0, 2 }, { 5, 3 }, { 4, 3 }, { 9, 4 }, { 3, 4 } }
      for k = 1, 5 do local a, l = all[k][1], all[k][2]; game[R.LV[l]][a + 1] = math.max(1, game[R.LV[l]][a + 1]); game.team[k], game.tgrade[k] = a, l end
      game.team[6], game.tgrade[6] = 4, 2; game.team[4], game.tgrade[4] = 9, 2; game.team[5], game.tgrade[5] = 9, 4
      local dx, dy = ({ 225, -225, 20, -20 })[n], ({ 0, 10, -215, 215 })[n]
      game.animal = game.team[1]; R.pals(game); R.refresh(game); game.arrows = {}; game.hits = 0
      for _ = 1, 400 do run(1 / 60); foe.x, foe.y = game.x + dx, game.y + dy; if game.hits > 1 and #game.arrows > 1 then break end end
      V.noticeTime, V.flash = 0, 0; shoot("range" .. n)
    end
    do                                                        -- 어그로 게이지: 맞서는 중 · 범위 밖이라 닳는 중 · 포기하고 집으로(다시 차는 중)
      local hx, hy = foe.hx, foe.hy
      foe.hx, foe.hy, game.target = game.x + 60, game.y - 330, nil
      for n, v in ipairs({ 1, .45, .6 }) do
        foe.x, foe.y, foe.mad, foe.give, foe.aggro, foe.angry, game.bite = game.x + 90, game.y - 120, n < 3 or nil, n == 3 or nil, v, 0, 9
        V.noticeTime, V.flash = 0, 0; shoot("aggro" .. n)
      end
      R.calm(foe); foe.hx, foe.hy, game.bite = hx, hy, 0
    end
    do                                                        -- 날아가는 것 여섯 가지를 한 장에
      for page = 1, 2 do
      local all = page == 1 and { { 3, 2 }, { 0, 2 }, { 4, 3 }, { 5, 3 }, { 7, 2 }, { 8, 3 } } or { { 3, 2 }, { 9, 4 }, { 11, 4 }, { 5, 3 }, { 7, 2 }, { 8, 3 } }
      for k = 1, 6 do local a, l = all[k][1], all[k][2]; game[R.LV[l]][a + 1] = math.max(1, game[R.LV[l]][a + 1]); game.team[k], game.tgrade[k] = a, l end
      game.animal = 3; R.pals(game); R.refresh(game); run(.5); game.arrows = {}
      for k = 1, 6 do local s = game.arrows; s[k] = { u = k == 1 and game or game.pals[k - 1], slot = k, animal = all[k][1], e = foe, x = game.x + 60 + (k - 1) % 3 * 44, y = game.y - 70 + math.floor((k - 1) / 3) * 44, life = 1 } end
      V.noticeTime, V.flash = 0, 0; shoot(page == 1 and "far-all" or "far-spirits"); game.arrows = {} end
    end
    for k = 1, 6 do game.team[k], game.tgrade[k] = t[k], gr[k] end; game.animal = t[1]; R.pals(game); R.refresh(game)
    game.x, game.y, game.island, game.hp, game.scan = keep[1], keep[2], keep[3], keep[4], 0
  end
  V.team, V.slot = true, 5; shoot("team"); V.stat.show(); shoot("stat-more"); for _, k in ipairs({ 1, 4, 7, 9, 13 }) do V.stat.detail(k); shoot("stat-more" .. k) end; V.stat.open = false; V.strip.saving = true; shoot("team-preset"); V.strip.saving = false; V.filter = 3; shoot("team-filter")
  V.team = false                                                            -- 7일 출석: 누르면 받고 도장, 다시 누르면 닫힘
  do
    local n, got = game.attendN, game.attendGot
    game.attendN, game.attendGot = 5, 4; V.at.show(); for _ = 1, 40 do V.update(game, STEP) end; shoot("attend")
    act("attend"); for _ = 1, 30 do V.update(game, STEP) end; shoot("attend-got"); act("attend")
    game.attendN, game.attendGot = n, got
  end
  V.team = true
  V.filter = nil; game.shards3[game.animal + 1] = 40; game.alv3[game.animal + 1] = 42; R.refresh(game)
  V.animal, V.grade, V.place = 9, 1, true; V.av.resetPlace(); shoot("place"); V.animal, V.grade = game.animal, 3; V.av.resetPlace(); shoot("place-king"); V.place = false; shoot("team-animal"); V.grade = 1; V.animal = 8; shoot("team-animal-metal"); V.animal, V.grade = 3, 2; shoot("team-animal-far"); V.animal = 8; shoot("team-animal-far-metal"); V.grade = 4; shoot("team-animal-back"); V.grade = 1; V.animal = 2; shoot("team-animal-heavy"); V.animal = 0; shoot("team-animal-trait0"); V.animal = 9; shoot("team-animal-trait9"); V.animal = game.animal; shoot("team-animal-cub")
  V.animal, V.grade, V.av.tipFor = 3, 2, 3; V.av.touchTip(1); shoot("animal-tip1"); V.av.touchTip(2); shoot("animal-tip2"); V.animal = 0; V.mx, V.my = 370, 550; shoot("animal-tip3"); V.mx, V.my = nil, nil; V.animal = game.animal
  V.grade = 3; game.stones = 7; V.av.tab = 2; shoot("animal-rank"); V.av.tab = 3; shoot("animal-skill"); V.av.tab = 1
  for n, q in ipairs({ { 6, 3, 0 }, { 6, 2, 3 }, { 8, 4, 5 }, { 8, 4, 7 }, { 3, 4, 10 }, { 4, 4, 12 }, { 0, 1, 1 } }) do      -- 걸어 다니는 그림과 승급 별(0·3·5·7·10·12·1개), 스킬 설명
    local rank, lv = game[R.RANK[q[2]]], game[R.LV[q[2]]]; local i = q[1] + 1; local r0, l0 = rank[i], lv[i]
    V.animal, V.grade, V.av.tab, rank[i], lv[i] = q[1], q[2], n == 6 and 2 or 3, q[3], 60
    shoot("animal-walk" .. n); for _ = 1, 45 do V.update(game, STEP) end; shoot("animal-walk" .. n .. "b")
    rank[i], lv[i] = r0, l0
  end
  V.animal, V.grade, V.av.tab = game.animal, 3, 1
  for a = 0, 11 do V.animal = a; V.grade = a % 4 + 1; shoot("animal-" .. a) end                -- 십이지 음양·오행 표시 확인
  V.animal, V.grade = nil, 1
  for a = 1, 12 do game.shards3[a] = 2 end; R.trade(game, 1); game.holy[2], game.hlv[3] = 3, 2; V.list.reset(); V.list.wheel(-6); shoot("team-holy")
  do                                                          -- 호랑이·토끼·뱀·말의 공격 모습(평타·스킬 셋): 묶어 둔 몬스터 셋 앞에서
    local keep = { game.x, game.y, game.island, game.animal, game.level }
    local team, filter = V.team, V.filter; V.team, V.filter, V.animal = false, nil, nil
    local t, gr, lv = {}, {}, {}
    for k = 1, 6 do t[k], gr[k] = game.team[k], game.tgrade[k] end
    for _, a in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }) do lv[a] = { game.alv[a + 1], game.alv2[a + 1], game.alv3[a + 1], game.alv4[a + 1] }; for k = 1, 4 do game[R.LV[k]][a + 1] = 30 end end
    for k = 2, 6 do R.place(game, k, -1) end
    local foes = {}
    for _, e in ipairs(game.enemies) do if e.dir == 1 and e.kind == "wild" and #foes < 3 then foes[#foes + 1] = e end end
    local function stage(a, tier, n)
      R.place(game, 1, a, tier); game.island, game.x, game.y = 1, M.along(1, .3); game.scan, game.bite, game.bombs, game.fields, game.heat, game.sun = 0, 0, {}, {}, 0, 0; R.skillCue(game, n or 0); game.iron, game.wall, game.door, game.rock, game.dawn = nil, nil, nil, nil, nil; V.sx.clear()
      for i, e in ipairs(foes) do e.dead, e.maxHp, e.hp, e.atk, e.evade, e.angry, e.cage, e.bubble, e.root, e.wet, e.daze, e.sleep, e.venom = 0, 1e12, 1e12, 0, 0, 0; e.hx, e.hy = game.x + (i == 1 and 120 or 90 + i * 34), game.y + (i == 1 and 0 or i == 2 and -70 or 66); e.x, e.y = e.hx, e.hy end
      game.hp, game.events = game.stats.hp * .6, {}
    end
    local function till(k, after)                     -- 그 스킬이 나간 뒤 after초
      for _ = 1, 1500 do
        local hit; R.step(game, STEP, 0, 0)
        for _, ev in ipairs(game.events) do if ev.kind == "bite" and ev.b == k then hit = true end end
        V.consume(game, quiet); V.update(game, STEP)
        if hit then run(after); V.flash, V.noticeTime = 0, 0; return end
      end
      print("스킬이 안 나감 " .. k)
    end
    for _, a in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }) do
      if a == 3 then                                  -- 토끼 영수의 나비: 서 있을 때, 달릴 때(한 박자 늦게 따라온다), 돌아볼 때
        stage(a, 4); for _, e in ipairs(foes) do e.hx, e.x = e.hx + 900, e.x + 900 end
        print("나비 " .. V.bugs.count() .. (V.bugs.count() == 1 and "마리 확인 통과" or "마리: 한 마리여야 한다 오류"))
        run(.6); shoot("bugs1"); run(.07); shoot("bugs2"); run(.5, 1, 0); shoot("bugs3"); run(.08, -1, 0); shoot("bugs4"); run(.4, -1, 0); shoot("bugs5")
      end
      for tier = 1, 4 do stage(a, tier); till(0, .1); if a == 5 then run(3.4) end; shoot("style-" .. a .. "-t" .. tier) end
      for k = 4, 6 do                                 -- 왕(4)·영수(5·6)만의 스킬: 나가는 중과 터진 뒤
        stage(a, k == 4 and 3 or 4, k == 6 and 2 or 1); till(k, .17); shoot("style-" .. a .. "-k" .. k); run(a == 4 and k == 5 and .36 or a == 9 and k == 6 and .52 or a == 7 and k == 6 and .5 or .24); shoot("style-" .. a .. "-k" .. k .. "b")
      end
      for k = 1, 3 do stage(a, k + 1, k); till(k, a == 3 and k == 3 and .9 or a == 11 and k > 1 and .26 or a == 8 and k == 1 and .2 or a == 0 and k == 3 and .25 or a == 1 and k == 2 and .22 or a == 4 and .2 or a == 7 and k == 2 and .25 or a == 9 and k == 3 and .25 or .12); shoot("style-" .. a .. "-k" .. k) end
    end
    if part == 1 then                                 -- 스킬 일흔둘이 완전히 끝날 때까지 걸리는 시간(이펙트·남은 불·방패·가둔 시간까지)이 규칙(R.skillTime)과 맞나
      local off = {}
      for a = 0, 11 do
        for t = 2, 4 do for i, m in ipairs(R.KIT[t]) do
          stage(a, t, i)
          for _ = 1, 600 do
            local hit; R.step(game, STEP, 0, 0)
            for _, ev in ipairs(game.events) do if ev.kind == "bite" and ev.b == m then hit = true end end
            V.consume(game, quiet); V.update(game, STEP)
            if hit then break end
          end
          local seen, held = 0, 0
          for f = 1, 480 do
            game.bite = 9; R.step(game, STEP, 0, 0); V.consume(game, quiet); V.update(game, STEP)
            if V.sx.count() > 0 then seen = f / 60 end
            local on = #game.bombs + #game.fields + #game.pecks > 0 or game.cheer or game.rock or m == 3 and game.iron or game.door or (game.sun or 0) > 0
            for _, e in ipairs(foes) do on = on or e.cage or e.bubble or e.root or e.sleep or e.wound or e.venom end
            if on then held = f / 60 end
            if f > 60 and seen < f / 60 - .5 and held < f / 60 - .5 then break end
          end
          if R.skillTime and math.max(seen, held) > R.skillTime(a, m) + .05 then off[#off + 1] = R.MOVES[a][m][1] .. (" %.2f초"):format(math.max(seen, held)) end
        end end
      end
      print(#off == 0 and "스킬이 끝나는 시간 확인 통과" or "스킬이 끝나는 시간 오류: " .. table.concat(off, " · "))
    end
    for _, q in ipairs({ { 4, 2 }, { 4, 3 }, { 4, 4 }, { 8, 4 }, { 9, 2 }, { 9, 4 }, { 0, 4 } }) do      -- 쏜 것이 날아가는(떨어지는) 중
      stage(q[1], q[2]); foes[1].hx = game.x + 210; foes[1].x = foes[1].hx
      for _ = 1, 400 do run(STEP); if #game.arrows > 0 then break end end
      run(.1); V.flash, V.noticeTime = 0, 0; shoot("style-" .. q[1] .. "-fly" .. q[2])
    end
    stage(6, 3); game.y = game.y; for _, e in ipairs(foes) do e.dead = 1e9 end; run(1.6, -1, .3); shoot("style-6-run")
    for n = 1, 2 do                                 -- 개의 방패: 막는 순간 · 금이 감 · 흩어짐 (1 돌방패, 2 바위 방패). 그 밖의 때에는 안 보인다
      stage(10, n * 2); run(.6); game.wall = n == 1 and 1 or 0; if n == 2 then game.door, game.doorMax, game.doorT, game.doorPower, game.doorAtk = 50, 100, 5, 0, nil end
      V.sx.clear(); V.flash, V.noticeTime = 0, 0; shoot("shield" .. n .. "-0"); V.sx.guard(game, "block", n)
      for q, t in ipairs({ .05, .1, .14 }) do V.sx.update(game, t); shoot("shield" .. n .. "-" .. q) end
      game.wall, game.door = 0, nil
    end
    for _, e in ipairs(foes) do e.dead = 0 end
    stage(0, 1); R.place(game, 2, 2, 4); R.place(game, 3, 3, 4); R.place(game, 4, 5, 4); R.place(game, 5, 6, 4); run(2.3); V.flash, V.noticeTime = 0, 0; shoot("style-pals")
    R.place(game, 2, 8, 4); R.place(game, 3, 10, 4); R.place(game, 4, 11, 4); R.place(game, 5, -1); run(2.3); V.flash, V.noticeTime = 0, 0; shoot("style-pals2")
    R.place(game, 2, 0, 4); R.place(game, 3, 1, 4); R.place(game, 4, 4, 4); R.place(game, 5, 7, 4); R.place(game, 6, 9, 4); run(2.3); V.flash, V.noticeTime = 0, 0; shoot("style-pals3")
    V.team, V.animal, V.grade, V.av.tab = true, 3, 3, 3; shoot("style-skills"); V.grade = 2; shoot("style-skills2"); V.grade = 4; shoot("style-skills4"); V.animal, V.grade, V.av.tab = nil, 1, 1; V.team, V.filter = team, filter
    for a, q in pairs(lv) do for k = 1, 4 do game[R.LV[k]][a + 1] = q[k] end end
    for k = 1, 6 do game.team[k], game.tgrade[k] = t[k], gr[k] end
    game.x, game.y, game.island, game.animal, game.level = unpack(keep); game.fields = {}; R.pals(game); R.refresh(game); R.populate(game); game.hp, game.scan = game.stats.hp, 0
  end
  do                                                          -- 신수 창(여덟)과 팀에 넣은 모습
    local t, gr, lv = {}, {}, {}
    for k = 1, 6 do t[k], gr[k] = game.team[k], game.tgrade[k] end
    for h = 1, 8 do lv[h] = game.hlv[h]; game.hlv[h] = ({ 42, 12, 2, 0, 33, 8, 61, 25 })[h] end
    for h = 1, 8 do V.animal = 11 + h; V.av.tab = (h - 1) % 3 + 1; shoot("holy-win" .. h) end
    do                                              -- 스킬 설명이 칸(세 줄) 안에 들어가는지: 가장 긴 0단계·5단계
      local Tell, Skin, long, n = require("src.game.skilltext"), require("src.view.skin"), "", 0
      Skin.begin()
      for a = 0, 19 do for t = a > 11 and R.HOLY_GRADE or 2, a > 11 and R.HOLY_GRADE or 4 do for k = 1, R.SKILL_COUNT[t] do for st = 0, R.SKILL_MAX do
        n = n + 1; if Skin.lines(V.tagFont, Tell.text(a, t, k, st), V.av.SKILL_W) > V.av.SKILL_LINES then long = long .. " " .. R.nameOf(a) .. t .. "-" .. k end
      end end end end
      Skin.finish(); print(long == "" and "스킬 설명 " .. n .. "개 세 줄 안 확인 통과" or "스킬 설명이 칸을 넘음 오류" .. long)
    end
    V.animal, V.place = 12, true; V.av.resetPlace(); shoot("holy-place"); V.animal, V.place, V.filter, V.team, V.av.tab = nil, false, nil, false, 1
    game.hlv[4], game.hlv[6] = 20, 20
    local keep = { game.x, game.y, game.island }
    for page = 1, 2 do
      for k = 2, 6 do R.place(game, k, -1) end
      for k = 2, 5 do R.place(game, k, 11 + (page - 1) * 4 + k - 1) end
      game.x, game.y = M.along(4, .62); game.y = game.y - 350; game.island = 4; game.hp, game.scan = game.stats.hp, 0
      run(1.5); V.flash, V.noticeTime = 0, 0; shoot("holy-field" .. page)
    end
    V.strip.open(game, 6); shoot("holy-bench"); V.strip.close()
    for h = 1, 8 do                                            -- 신수 대장
      R.place(game, 1, 11 + h); game.hp = game.stats.hp; run(.9); V.flash, V.noticeTime = 0, 0; shoot("holy-lead" .. h)
    end
    for h = 1, 8 do game.hlv[h] = lv[h] end
    for k = 1, 6 do game.team[k], game.tgrade[k] = t[k], gr[k] end
    game.x, game.y, game.island = keep[1], keep[2], keep[3]; game.animal = t[1]; R.pals(game); R.refresh(game); game.hp, game.scan = game.stats.hp, 0
    V.team = true
  end
  V.grade = 1; V.filter = nil; V.swap = true; game.shards[1] = 23; V.list.reset(); shoot("team-swap"); V.swap = false   -- 신수 칸: 청룡 교환 1번, 주작 레벨 올리기 가능
  V.team, V.filter = false, nil
  do                                                          -- 얻은 능력치: 나타남 · 머묾(둘이 쌓임, 숫자 더하기) · 사라짐, 창이 열려 있으면 기다림
    local P = V.gain
    P.clear(); V.noticeTime, V.flash = 0, 0
    do                                              -- 레벨 업 이펙트: 지금 동물(왕)과 새끼에서 장면 넷씩, 끝나면 사라진다
      local function up(name)
        game.events[#game.events + 1] = { kind = "level", x = game.x, y = game.y, a = game.level }; V.consume(game, quiet); V.noticeTime = 0
        for k, wait in ipairs({ .36, .4, .5, 1.3 }) do V.update(game, wait); shoot(name .. k) end
        V.update(game, 2); print(V.levelFx.on() and "레벨 업 이펙트 확인 실패" or "레벨 업 이펙트 확인 통과")
      end
      up("levelup")
      do                                            -- 동물 레벨 업: 대장은 크게, 소환 동물은 그 자리에서 조그맣게(2027-01-03)
        game.hp, game.x = game.stats.hp, game.x - 300; R.pals(game); run(1.2); V.noticeTime, V.flash = 0, 0
        local lead = game[R.AXP[R.heroTier(game)]]; lead[game.animal + 1] = R.expNeed(R.slotLevel(game, 1)) * .4      -- 막대가 40% 찬 모습
        for k = 1, R.TEAM do if game.team[k] and game.team[k] >= 0 then game.events[#game.events + 1] = { kind = "animalLevel", x = game.x, y = game.y, a = k, b = 10, c = 9 } end end
        V.consume(game, quiet)
        for k, wait in ipairs({ .36, .4, .5, 1.3 }) do V.update(game, wait); shoot("animalup" .. k) end
        V.update(game, 2); V.noticeTime = 0
        game.events[#game.events + 1] = { kind = "animalLevel", x = game.x, y = game.y, a = 2, b = 12, c = 11 }; V.consume(game, quiet); V.update(game, .9); shoot("animalup-pal")
        local on = V.levelFx.on(2) and not V.levelFx.on(); V.update(game, 3)
        print(on and not V.levelFx.on(2) and "소환 동물 레벨 업 확인 통과" or "소환 동물 레벨 업 확인 실패")
      end
      local tier = R.heroTier; R.heroTier = function() return 1 end; up("levelup-cub"); R.heroTier = tier; V.update(game, .01)
    end
    for _, pre in ipairs({ "", "power" }) do P.clear(); for e = 1, 5 do local k = pre == "" and e or pre .. e; P.push(k, 8, V.popIcon[k]) end; for _ = 1, 45 do V.update(game, .02) end; shoot("gain-size" .. pre) end; P.clear()   -- 오행 아이콘 크기 비교
    P.push(1, 3, V.popIcon[1]); P.push("power4", 3, V.popIcon.power4); V.update(game, .01); V.update(game, .06); shoot("gain1")
    for _ = 1, 20 do V.update(game, .02) end; P.push(2, 12, V.popIcon[2]); P.push("power5", 12, V.popIcon.power5); P.push(1, 3, V.popIcon[1]); for _ = 1, 15 do V.update(game, .02) end; shoot("gain2")
    for _ = 1, 40 do V.update(game, .02) end; shoot("gain3")
    for _ = 1, 60 do V.update(game, .02) end
    V.tasks = true; P.push("luck", 2, V.gainIcon.luck); P.push("stones", 3, V.gainIcon.stones); for _ = 1, 60 do V.update(game, .02) end
    local held = #P.list == 0 and #P.wait == 2
    V.tasks = false; for _ = 1, 20 do V.update(game, .02) end; shoot("gain4")
    print(held and #P.list == 2 and #P.wait == 0 and "능력치 알림 확인 통과" or "능력치 알림 확인 실패"); P.clear()
  end
  -- 돼지 픽셀아트 확인: 내 동물을 돼지로 바꿔 새끼·영수 한 장씩(물 섬, 돼지 무리 곁)
  game.animal, game.team[1] = 11, 11; R.pals(game)
  for _, lv in ipairs({ 5, 36 }) do
    game.level = lv; game.alv3[12], game.alv4[12] = 0, lv > 30 and 1 or 0; R.refresh(game)
    game.island = 5; game.x, game.y = M.along(5, .15); game.y = game.y + 500; game.hp, game.scan = game.stats.hp, 0
    run(.6); V.flash, V.noticeTime = 0, 0; shoot("pig-" .. lv)
  end
  -- 지형 확인: 섬마다 가장 큰 언덕과 못 곁에서 한 장씩, 부스터로 달리는 모습
  game.near, game.enemies, game.packs, game.waiting = {}, {}, {}, {}; game.level = 24; game.alv3[12], game.alv4[12] = 1, 0; R.refresh(game)
  for i = 1, 5 do
    game.island = i
    for name, list in pairs({ hill = M.hills[i], lake = i == 5 and M.deep or M.lakes[i] }) do
      local big = list[1]                           -- 못·언덕이 없는 섬도 있다
      if big then
        for _, f in ipairs(list) do if not f.crater and f.r > big.r or f.tiers and f.tiers > big.tiers then big = f end end
        game.x, game.y = big.x + big.r * .5, big.y + (name == "hill" and 0 or big.r * .8); game.hp = game.stats.hp; run(.4); V.noticeTime = 0; shoot(name .. i)
      end
    end
  end
  do                                                          -- 떨어지는 아이템: 솟는 중 · 다섯 등급의 빛 · 나에게 날아옴
    local keep = { game.x, game.y, game.island }
    for _, i in ipairs({ 1, 4 }) do
      game.island = i; game.x, game.y = M.along(i, .3); game.scan, game.hp = 0, game.stats.hp; run(.05)
      for _, e in ipairs(game.enemies) do if e.dir == i then e.dead = 1e9 end end
      run(.3); V.drop.clear(); V.flash, V.noticeTime = 0, 0
      for q = 1, 5 do V.consume({ events = { { kind = "gear", x = game.x - 200 + (q - 1) * 90, y = game.y + 130 + q % 2 * 130, a = ({ 1, 2, 6, 5, 7 })[q], b = q } }, island = i, x = game.x, y = game.y }, quiet) end
      V.consume({ events = { { kind = "kingShard", x = game.x + 190, y = game.y - 20, a = i == 1 and 8 or 4, b = 10 } }, island = i, x = game.x, y = game.y }, quiet)
      V.consume({ events = { { kind = "scroll", x = game.x - 130, y = game.y - 130, a = 1 }, { kind = "stone", x = game.x, y = game.y - 150, a = 1 }, { kind = "luck", x = game.x + 130, y = game.y - 130, a = 3 } }, island = i, x = game.x, y = game.y }, quiet)
      for _ = 1, 15 do V.update(game, STEP) end; shoot("drop" .. i .. "a"); for _ = 1, 50 do V.update(game, STEP) end; shoot("drop" .. i .. "b")
      for _ = 1, 260 do V.update(game, STEP) end; print(#V.drop.list == 0 and "떨어진 아이템 확인 통과" or "떨어진 아이템 확인 실패 " .. #V.drop.list)
    end
    R.populate(game); game.x, game.y, game.island = keep[1], keep[2], keep[3]; game.hp, game.scan = game.stats.hp, 0; V.flash, V.noticeTime = 0, 0
  end
  do                                                          -- 열두 동물 굴: 입구 열둘, 굴 안 두 층, 왕, 지도
    local keep = { game.x, game.y, game.island }; R.populate(game)
    for i = 1, 5 do for _, o in ipairs(M.doors[i]) do
      game.island, game.x, game.y, game.hp, game.scan = i, o.x + 10, o.y + 110, game.stats.hp, 0; run(.3); V.flash, V.noticeTime = 0, 0; shoot("den-door" .. o.animal)      -- 문 앞: 입구와 표지판의 이름·권장 레벨
      local t0 = love.timer.getTime()
      for n = 1, M.DEN_FLOORS do
        local id = M.denId(o.animal, n); local d = M.dens[id]
        game.island, game.x, game.y, game.scan = id, d.inX, d.inY, 0; run(.2); V.flash, V.noticeTime = 0, 0; shoot("den" .. o.animal .. "-" .. n .. "a")
        if n == 1 then print(("굴 첫 그림 %.0fms"):format((love.timer.getTime() - t0) * 1000)) end
        for _, q in ipairs(M.doors[id]) do if q.up then game.x, game.y, game.scan = q.inX, q.inY + 150, 0; game.hp = game.stats.hp; run(.1); V.flash, V.noticeTime = 0, 0; shoot("den" .. o.animal .. "-" .. n .. "b") end end
      end
      for _, e in ipairs(game.enemies) do if e.king and e.animal == o.animal then game.x, game.y, game.scan, game.hp = e.hx + 20, e.hy + 210, 0, game.stats.hp; run(.1); V.flash, V.noticeTime = 0, 0; shoot("den" .. o.animal .. "-king") end end
    end end
    V.map = true; shoot("den-map"); V.mapAt = 3; shoot("den-map3"); V.mapAt = nil; V.world = true; shoot("den-world"); V.map, V.world = false, false
    game.x, game.y, game.island = keep[1], keep[2], keep[3]; game.hp, game.down, game.scan = game.stats.hp, 0, 0
  end
  for i = 1, 5 do local s = M.gates[i][1]; game.island, game.x, game.y = i, s.inX, s.inY; run(.3); V.flash, V.noticeTime = 0, 0; shoot("gate" .. i) end
  for i = 1, 2 do local s = M.gates[2][i]; game.island, game.x, game.y = 2, M.clamp(2, s.x + s.dx * 2000 + 200, s.y + s.dy * 2000); run(.3); shoot("strait" .. i) end
  game.island = 1; game.x, game.y = M.along(1, .06); V.stick = { x = 360, y = 960, mx = .8, my = .6 }; run(1.2, .8, .6); shoot("boost"); V.stick = nil
  V.practice = true; shoot("practice"); V.practice = false
  -- 4방향 확인: 아래로 걷기(앞모습이 있으면 앞모습)
  game.level = 5; game.alv3[12], game.alv4[12] = 0, 0; R.refresh(game); run(.4, 0, 1); shoot("look-down"); run(.4, 1, 0); shoot("look-side")
  do                                                -- 연습 모드에서 스킬 골라 보기: 단추대로 그 스킬만 나가는지
    V.practice = true; practiceSet(5, 4); game.hp = game.stats.hp; practiceSkill(2)
    local seen, other = 0, 0
    for _ = 1, 900 do
      practiceStep(); R.step(game, STEP, 0, 0)
      for _, ev in ipairs(game.events) do if ev.kind == "bite" and ev.a == game and ev.b > 0 then if ev.b == R.KIT[4][2] then seen = seen + 1 else other = other + 1 end end end
      V.consume(game, quiet); V.update(game, STEP)
    end
    print("연습 스킬 고르기: 고른 것 " .. seen .. "번, 다른 것 " .. other .. "번")
    V.flash, V.noticeTime = 0, 0; shoot("practice-skill"); V.practice, V.practiceK = false, nil
    local keep = game                               -- practice.bat으로 켰을 때의 첫 화면: 생일 고르기가 아니라 바로 들판이어야 한다
    practice(); local bad = choosing(); run(.3); shoot("practice-start"); game, V.practice, V.practiceK = keep, false, nil
    print(bad and "연습 모드 첫 화면 확인 실패: 생일 고르기 화면이 뜬다" or "연습 모드 첫 화면 확인 통과")
    do                                              -- 연습 모드 레벨: 올리면 칸이 열리고, 동물·등급을 바꿔도 그대로, 내리면 닫힌 칸은 빈다 + 체력 막대·소환 동물 자리(bar-등급)
      practice()
      local lead = { { 11, 1 }, { 5, 2 }, { 7, 3 }, { 2, 4 } }      -- 돼지 새끼 · 뱀 성체 · 양 왕 · 호랑이 영수
      for a = 0, 11 do practiceSet(a, 4) end
      for _ = 1, 5 do act("pLevel", 10) end; act("pLevel", -1)
      local up, open = game.level, R.teamOpen(game)
      for t = 1, 4 do
        practiceSet(lead[t][1], lead[t][2]); for k = 2, 6 do R.place(game, k, ({ 0, 3, 4, 8, 9 })[k - 1], 1) end
        run(.1, 1); run(.5); V.flash, V.noticeTime = 0, 0; shoot("bar-" .. t)
      end
      local stay, pals = game.level == up, #game.pals
      for _ = 1, 4 do act("pLevel", -10) end
      local low = #game.pals == R.teamOpen(game) - 1
      for _ = 1, 9 do act("pLevel", -10) end
      print(open == 6 and stay and pals == 5 and low and game.level == 1 and "연습 모드 레벨 확인 통과" or ("연습 모드 레벨 오류: LV %d 칸 %d 부하 %d"):format(up, open, pals))
      game, V.practice, V.practiceK, V.practiceLv = keep, false, nil, nil
    end
    do                                              -- 연습 모드에서는 모든 동물(48마리 + 신수·계절 8)이 레벨 100이고 어느 칸에나 들어간다
      practice(); local bad, n = R.teamOpen(game) < R.TEAM and 1 or 0, 0
      for a = 0, 19 do for t = a > 11 and R.HOLY_GRADE or 1, a > 11 and R.HOLY_GRADE or 4 do
        for k = R.TEAM, 1, 1 - R.TEAM do R.place(game, k, a, t); n = n + 1; if game.team[k] ~= a or R.slotGrade(game, k) ~= t or R.slotLevel(game, k) ~= 100 then bad = bad + 1 end end
        if a > 11 then run(.05); V.practice = true; paint(); act("pTier", 1); bad = bad + (game.animal < 12 and 0 or 1) end
      end end
      for k = 1, 6 do R.place(game, k, ({ 2, 9, 12, 5, 16, 11 })[k], ({ 4, 4, 5, 4, 5, 4 })[k]) end
      run(.6); V.flash, V.noticeTime = 0, 0; shoot("practice-all")
      V.team = true; run(.1); shoot("practice-team"); V.team = false
      print(bad == 0 and "연습 모드 모든 동물 레벨 100 확인 통과: " .. n or "연습 모드 모든 동물 오류: " .. bad)
      game, V.practice, V.practiceK, V.practiceLv = keep, false, nil, nil
    end
    -- 설정 창 단추로 들어갔다 나오기: 내 저장 글이 한 자도 안 바뀌고, 나오면 그 저장의 대장·레벨로 돌아오는지(진짜 저장은 건드리지 않게 이름을 잠깐 바꿔 시험한다)
    local file, can, lv = SAVE_FILE, V.canPractice, game.level
    SAVE_FILE, V.canPractice, readOnly = "practice-check" .. part .. ".txt", true, false      -- 나눠 찍는 셋이 서로 지우지 않게 파일을 따로
    act("practiceOn"); local wrote, inside = love.filesystem.read(SAVE_FILE), V.practice and not choosing() and not V.settings
    run(.3); V.settings = true; shoot("settings-practice"); V.settings = false; save()
    do                                               -- 이동 정상·빠르게 단추를 실제로 눌러 같은 시간에 간 거리를 견준다
      local function press(n) shoot("touch"); for y = 600, 1100, 10 do for x = 10, 710, 20 do local id, a = V.hit(x, y); if id == "pSpeed" and a == n then love.mousepressed(x * scale + offsetX, y * scale + offsetY, 1); love.mousereleased(0, 0, 1); return true end end end end
      local function dash() game.x, game.y = 0, 300; local x = game.x; run(.3, 1); return game.x - x end
      local slow = dash(); local hit = press(2); local quick = dash(); shoot("practice-fast"); press(1)
      print(hit and quick > slow * 6 and not game.rush and "연습 모드 이동 빠르게 확인 통과: " .. math.floor(quick / slow * 10 + .5) / 10 .. "배" or "연습 모드 이동 빠르게 확인 실패: " .. slow .. " " .. quick)
    end
    local same = love.filesystem.read(SAVE_FILE) == wrote
    act("practiceOff"); local back = not V.practice and game and game.level == lv
    love.filesystem.remove(SAVE_FILE); love.filesystem.remove(SAVE_FILE .. ".bak")
    SAVE_FILE, V.canPractice, readOnly, game = file, can, true, keep
    print((wrote and inside and same and back) and "연습 모드 드나들기 확인 통과" or "연습 모드 드나들기 확인 실패: " .. tostring(wrote ~= nil) .. tostring(inside) .. tostring(same) .. tostring(back))
  end
  do                                                -- 걷기·공격 동작(motion.lua): 48마리의 여덟 장면과 둘째 공격 네 장면 모음 + 때리는 순간에 맞는지
    local Art, Mo = require("src.view.art"), V.motion
    local missing, few = 0, 0
    for t = 1, 4 do
      love.graphics.setCanvas({ canvas, stencil = true }); love.graphics.clear(.47, .6, .36, 1)
      for a = 1, 12 do
        local y, set, base = a * 106 - 6, Mo.get(t, a), Art.get(R.TIER_DIRS[t] .. "/" .. require("src.saju.ganji").animalIds[a])
        love.graphics.setColor(1, 1, 1); love.graphics.draw(base.img, 40, y, 0, 1, 1, base.cx, base.foot)
        if set then for k = 1, 8 do local f = set[k]; love.graphics.draw(f.img, f.quad, 40 + k * 80, y, 0, 1, 1, f.cx, f.foot) end else missing = missing + 1 end
      end
      love.graphics.setCanvas(); canvas:newImageData():encode("png", "shot-motion-t" .. t .. ".png")
      love.graphics.setCanvas({ canvas, stencil = true }); love.graphics.clear(.47, .6, .36, 1)
      for a = 1, 12 do                                -- 왼쪽 넷 첫째 공격, 오른쪽 넷 둘째 공격
        local y, set = a * 106 - 6, Mo.get(t, a)
        love.graphics.setColor(1, 1, 1)
        for k = 5, 8 do for n = 0, 1 do local f = n == 0 and set[k] or n == 1 and set.two and set.two[k]; if f then love.graphics.draw(f.img, f.quad, 45 + (k - 5 + n * 4) * 90, y, 0, 1, 1, f.cx, f.foot) end end end
        if not set.two or not Mo.get(t, a, true).two then few = few + 1 end
      end
      love.graphics.setCanvas(); canvas:newImageData():encode("png", "shot-motion2-t" .. t .. ".png")
    end
    print(missing == 0 and "동작 그림 48마리 확인 통과" or "동작 그림 없는 동물 " .. missing .. "마리 오류")
    print(few == 0 and "둘째 공격 그림 48마리 확인 통과" or "둘째 공격 그림 없는 동물 " .. few .. "마리 오류")
    V.practice = true
    local bad, seen, looks = "", 0, { 0, 0 }
    for a = 0, 11 do for t = 1, 4 do                  -- 마리마다 2.6초 싸움: 때린 뒤 첫 그림이 7(때리는 순간)이고, 둘째 공격부터는 바로 앞 그림이 6(나감)이어야 한다
      practiceSet(a, t); game.hp, game.bite = game.stats.hp, .3; practiceSkill(0)
      local hits, was, ok, shown = 0, nil, true, {}
      for n = 1, 156 do
        practiceStep(); R.step(game, STEP, 0, 0); game.hp = game.stats.hp
        local hit = false
        for _, ev in ipairs(game.events) do if ev.kind == "shoot" and ev.a == game or ev.kind == "bite" and (not R.leadFar(game) or a == 5) then hit = true end end
        V.consume(game, quiet); V.update(game, STEP)
        local _, _, k = Mo.hero(game, t)
        shown[k or 0] = true
        if hit then hits = hits + 1; looks[Mo.look(game)] = looks[Mo.look(game)] + 1; if k ~= 7 and not (a == 5 and t > 1 and k == 6) or hits > 1 and was ~= 6 and not (a == 5 and t > 1) then ok = false end end
        was = k
      end
      if hits < 2 or not ok or not shown[7] then bad = bad .. " " .. a .. "-" .. t .. "(" .. hits .. ")" else seen = seen + 1 end
    end end
    print(("공격 모습 첫째 %d번 · 둘째 %d번"):format(looks[1], looks[2]))
    local team, grade = {}, {}
    for k = 1, 6 do team[k], grade[k] = game.team[k], game.tgrade[k] end
    for k = 2, 6 do R.place(game, k, -1) end         -- 대장의 동작만 보이게 부하를 잠깐 비운다
    for _, q in ipairs({ { 2, 2 }, { 6, 3 }, { 5, 3 }, { 3, 3 }, { 8, 2 }, { 7, 4 } }) do      -- 한 번 때리는 동안을 다섯 장으로(준비 → 나감 → 때림 → 돌아옴) + 걷는 모습
      practiceSet(q[1], q[2]); practiceSkill(0); game.bite = .9
      local function go(s, mx) for _ = 1, math.floor(s / STEP + .5) do practiceStep(); R.step(game, STEP, mx or 0, 0); game.hp = game.stats.hp; V.consume(game, quiet); V.update(game, STEP) end end
      go(.6); for _ = 1, 200 do local t = R.leadNext(game); if t and t < .2 then break end; go(STEP) end
      for n = 1, 5 do V.flash, V.noticeTime = 0, 0; shoot("act-" .. q[1] .. "-" .. n); go(n == 5 and .4 or .09) end
      V.practiceK = nil; go(.35, -1); shoot("act-" .. q[1] .. "-walk"); go(.11, -1); shoot("act-" .. q[1] .. "-walk2")
    end
    for n, q in ipairs({ { 6, 3, 2 }, { 9, 3, 2 } }) do      -- 말 왕 불칼 베기 · 닭 왕 쌍칼 베기: 베고 → 엇베고 → 땅을 내려치는 일곱 순간(땅 갈라짐은 몬스터 발밑에)
      practiceSet(q[1], q[2]); practiceSkill(q[3]); game.bite = .5
      local at, last = 0, 0
      for _ = 1, 400 do
        practiceStep(); R.step(game, STEP, 0, 0); game.hp = game.stats.hp
        local cast = false
        for _, ev in ipairs(game.events) do if ev.kind == "bite" and (ev.b or 0) > 0 then cast = true end end
        V.consume(game, quiet); V.update(game, STEP)
        if cast and at == 0 then at, last = 1, 0 elseif at > 0 then last = last + 1 end
        if at > 0 and last == ({ 3, 9, 15, 21, 26, 34, 48 })[at] then V.flash, V.noticeTime = 0, 0; shoot((n == 1 and "blaze-" or "twin-") .. at); at = at + 1; if at > 7 then break end end
      end
      if at <= 7 then print("베기 스킬이 안 나감 오류 " .. n) end
    end
    for t = 1, 4 do                                 -- 뱀: 몬스터가 바짝 붙었을 때(옆·아래·위·대각선)와 멀 때의 불길(2027-01-02 사용자 지적)
      for n, at in ipairs({ { 52, 6 }, { 8, 52 }, { -8, -48 }, { 42, 44 }, { 190, -20 } }) do
        practiceSet(5, t); V.practiceK = nil; practiceSkill(0); game.hp = game.stats.hp; game.heat = .8
        for _ = 1, 75 do
          local first = true
          for _, e in ipairs(game.enemies) do if e.dummy then if first then e.hx, e.hy = game.x + at[1], game.y + at[2] else e.hx, e.hy = game.x - 900, game.y end; e.x, e.y, first = e.hx, e.hy, false end end
          practiceStep(); R.step(game, STEP, 0, 0); game.hp = game.stats.hp; V.consume(game, quiet); V.update(game, STEP)
        end
        V.flash, V.noticeTime = 0, 0; shoot("snakenear-" .. t .. "-" .. n)
      end
    end
    for set, q in ipairs({ { { 1, 4 }, { 7, 2 }, { 2, 2 }, { 6, 3 }, { 10, 2 }, { 11, 2 } }, { { 2, 3 }, { 3, 2 }, { 4, 2 }, { 5, 2 }, { 0, 2 }, { 9, 2 } }, { { 3, 3 }, { 2, 2 }, { 3, 2 }, { 1, 2 }, { 4, 3 }, { 7, 3 } } }) do      -- 몬스터 여럿에 둘러싸였을 때 소환 동물이 피해 숫자에 안 가리나(palspot.lua): 근거리 다섯 · 원거리 다섯 · 섞어서
      practiceSet(q[1][1], q[1][2]); V.practiceK = nil; practiceSkill(0)
      for k = 2, 6 do R.place(game, k, q[k][1], q[k][2]) end
      R.pals(game); R.refresh(game)
      local n, ring = 0, {}
      for _, e in ipairs(game.enemies) do
        if e.dir == 1 and e.kind == "wild" and n < 7 then
          n = n + 1; ring[n] = e; e.dummy, e.dead, e.maxHp, e.hp, e.atk, e.evade = true, 0, 1e9, 1e9, 0, 0
        end
      end
      for f = 1, 300 do
        for k, e in ipairs(ring) do local a, d = k * 2 * math.pi / n + .3, k % 2 == 0 and 105 or 170; e.hx, e.hy = game.x + math.cos(a) * d, game.y + math.sin(a) * d * .8; e.x, e.y = e.hx, e.hy end
        practiceStep(); R.step(game, STEP, 0, 0); game.hp = game.stats.hp
        if f % 20 == 0 then for k, e in ipairs(ring) do if k > 1 then V.pushDmg(e, V.number(1234 + k * 300), V.CREAM_DMG, k == 3, k % 2 == 0, k % 5 + 1, V.CREAM_DMG) end end; V.pushDmg(game, "-52", V.RED_DMG) end
        V.consume(game, quiet); V.update(game, STEP)
        if f == 180 or f == 240 or f == 246 or f == 252 then V.flash, V.noticeTime = 0, 0; shoot("crowd-" .. set .. "-" .. (f == 180 and 1 or (f - 240) / 6 + 2)) end
      end
      if set == 3 then print("둘러싸인 싸움 확인 통과") end
    end
    practiceSet(2, 1); game.foe, game.x, game.y = nil, 0, 400                                    -- 호랑이 새끼의 걷기 여덟 장면(tools/art/tiger_cub_walk.py)
    for n = 1, 64 do R.step(game, STEP, -1, 0); game.hp = game.stats.hp; V.consume(game, quiet); V.update(game, STEP); if n % 8 == 0 then V.flash, V.noticeTime = 0, 0; shoot("cubwalk" .. n / 8) end end
    practiceSet(1, 4); practiceSkill(0); R.place(game, 2, 2, 2); R.place(game, 3, 3, 3); R.place(game, 4, 6, 3); game.hp = game.stats.hp      -- 부하의 동작: 호랑이(근)·토끼(원)·말(근)
    for n = 1, 66 do practiceStep(); R.step(game, STEP, 0, 0); game.hp = game.stats.hp; V.consume(game, quiet); V.update(game, STEP); if n > 36 and n % 6 == 0 then V.flash, V.noticeTime = 0, 0; shoot("act-pal-" .. (n - 36) / 6) end end
    for k = 1, 6 do game.team[k], game.tgrade[k] = team[k], grade[k] end
    R.pals(game); R.refresh(game); game.hp = game.stats.hp
    V.practice, V.practiceK = false, nil
    print(bad == "" and "동작이 때리는 순간에 맞음 확인 통과: " .. seen .. "마리" or "동작 때 맞추기 오류:" .. bad)
  end
  -- 걷기 프레임 확인: 돼지·쥐 새끼·성체·왕의 서기·앞·뒤를 4배로
  local Art = require("src.view.art")
  love.graphics.setCanvas({ canvas, stencil = true }); love.graphics.clear(.31, .47, .35, 1)
  local y = 20
  for _, id in ipairs({ "pig", "rat" }) do
    for t, dir in ipairs({ "cubs", "adults", "kings" }) do
      local a = Art.get(dir .. "/" .. id)
      local x = 20 + (t - 1) * 230
      local frames = { a, a.walk and a.walk[1] or a, a.walk and a.walk[2] or a }
      for k = 1, 3 do
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(frames[k].img, x + (k - 1) * 0, y + (k - 1) * 200, 0, 2, 2)
      end
    end
    y = y + 620
  end
  love.graphics.setCanvas()
  canvas:newImageData():encode("png", "shot-walk.png")
  for _ = 1, #workers do todo:push(false) end
  for _, w in ipairs(workers) do w:wait(); if w:getError() then print("그림 저장 오류: " .. w:getError()) end end
end

local G = require("src.saju.ganji")
-- ── 연습 모드(--practice): 저장하지 않고, 동물·단계를 바로 바꿔 그림·움직임을 본다 ──
-- 모든 동물을 레벨 100으로(2027-01-02 사용자 요청): 십이지 48마리와 신수·계절 동물 여덟. 100까지 가는 데 드는 승급도 다 한 것으로
local function practiceOwn()
  for t = 1, 4 do for a = 1, 12 do game[R.LV[t]][a], game[R.RANK[t]][a] = R.MAX_ALV, #R.RANK_STEPS end end
  for h = 1, #R.HOLY do game.hlv[h] = R.MAX_ALV end
end
function practiceSet(animal, tier)
  for t = 1, tier do local own = game[R.LV[t]]; own[animal + 1] = math.max(30, own[animal + 1]) end      -- 안 가진 등급도 볼 수 있게(연습 모드에서는 이미 100)
  R.place(game, 1, animal, tier); V.practiceK = nil
  practiceLevel(V.practiceLv or ({ 1, 10, 22, 36 })[tier])      -- 레벨을 손으로 바꿨으면 동물·등급을 바꿔도 그 레벨 그대로
  V.say(G.animalNames[animal + 1] .. " " .. R.TIER_NAMES[tier])
end
-- 내 레벨 바꾸기(1~99): 능력치와 열린 소환 칸이 그 레벨대로 된다. 닫힌 칸의 소환 동물은 뺀다
function practiceLevel(lv)
  game.level, game.exp = math.max(1, math.min(99, lv)), 0
  for k = R.teamOpen(game) + 1, R.TEAM do game.team[k], game.tgrade[k] = -1, 0 end
  R.pals(game); R.refresh(game); game.hp = game.stats.hp
end
-- 공격 골라 보기(2027-01-02 사용자 결정): 처음에는 모두 꺼져 있고, 켠 것만 나간다(0 평타 · 1~3 그 등급의 스킬). 한 번 더 누르면 꺼진다. 여럿을 켜면 차례로.
-- V.practiceK = 켠 것의 표(없으면 nil). 켜면 앞에 안 쓰러지는 몬스터 셋을 불러 세운다
function practiceSkill(k)
  local s = V.practiceK or {}
  s[k] = not s[k] or nil
  V.practiceK = next(s) and s or nil
  if not s[k] or game.dun then return end
  if game.island ~= 1 or M.safeAt(1, game.x, game.y) then game.island = 1; game.x, game.y = M.along(1, .3) end
  local n, f = 0, game.face or 1
  for _, e in ipairs(game.enemies) do
    if e.dir == 1 and e.kind == "wild" and n < 3 then
      n = n + 1; e.dummy = true
      e.dead, e.maxHp, e.hp, e.atk, e.evade, e.angry = 0, 1e9, 1e9, 0, 0, 0
      e.hx, e.hy = game.x + f * (n == 1 and 120 or 90 + n * 34), game.y + (n == 1 and 0 or n == 2 and -70 or 66); e.x, e.y = e.hx, e.hy
    end
  end
  game.scan = 0
  if k > 0 then R.skillCools(game, game, 1)[k] = 0 end       -- 막 켠 스킬은 바로 한 번, 그다음부터는 쿨타임마다
end
function practiceStep()                     -- 매 걸음 앞: 고른 것만 나가게 하고 몬스터를 채워 준다
  local on = V.practiceK
  if not on then game.bite = math.max(game.bite, 1) end                                     -- 다 꺼져 있으면 때리지 않는다
  if not on or not on[0] then for i = 1, #game.pals do game.pals[i].cool = math.max(game.pals[i].cool, 1) end      -- 소환 동물은 평타를 켰을 때만, 평타만
  else for i = 1, #game.pals do R.skillCue(game, 0, game.pals[i], game.pals[i].slot) end end
  if not on then return end
  local cools, ready = R.skillCools(game, game, 1), on[0]                        -- 스킬은 켜 두어도 쿨타임마다 나간다(2027-01-02 사용자 요청. 전에는 켜 두면 매번 나갔다)
  for k = 1, 3 do if not on[k] then cools[k] = math.max(cools[k], 1) elseif cools[k] <= 0 and game.busyT <= 0 and #game.arrows == 0 then ready = true end end
  if not ready then game.bite = math.max(game.bite, .05) end                      -- 평타를 껐으면 쿨타임이 돌 때까지 가만히 기다린다
  for _, e in ipairs(game.near) do if e.dummy then e.hp, e.dead = e.maxHp, 0 end end
end
function practice()
  readOnly, V.practice, V.practiceLv = true, true, R.TEAM_OPEN[R.TEAM]      -- 소환 칸 여섯이 모두 열린 레벨에서 시작
  local b = V.birth                                 -- 사주가 있어야 첫 화면(생일 고르기)을 건너뛴다(2027-01-02 연습 모드가 첫 화면에 막혔던 까닭)
  game = R.new(R.birth(V.birthPillars(), { b.year, b.month, b.day, b.hour }, 1), draw)
  game.rush = V.practiceFast and RUSH or nil
  for i = 1, 5 do game.absorb[i] = 2000 end         -- 넉넉한 힘: 어디든 다니며 볼 수 있게
  game.gold, game.luck = PLENTY, PLENTY
  practiceOwn()
  practiceSet(11, 1)
  game.island = 1; game.x, game.y = M.along(1, .3)
end
local function closeAll()                   -- 열린 창을 모두 닫는다
  V.settings, V.profile, V.fate, V.reading = false, false, false, false
  V.restart, V.team, V.panel, V.pick, V.map, V.portal, V.shop, V.gear, V.tasks, V.week, V.attend, V.stick = false, false, false, false, false, false, false, false, false, false, false, nil
end
-- 게임 안에서 연습 모드로(설정 창 단추, 2027-01-02 사용자 요청): 내 저장을 먼저 쓰고 들어가고, 나올 때 그 저장을 다시 읽는다
local function practiceOn() save(); closeAll(); practice() end
local function practiceOff()
  closeAll(); V.practice, V.practiceK, readOnly, game = false, nil, false, nil
  loadSave()
end

function love.load(args)
  local mode
  for _, v in ipairs(args) do
    if v == "--test" or v == "--shot" then       -- 확인용 실행: 오류 화면에서 기다리지 않고 내용을 찍고 끝낸다
      love.errorhandler = function(m) print(debug.traceback("오류: " .. tostring(m), 2)); return function() return 1 end end
    end
  end
  for _, a in ipairs(args) do
    if a == "--test" then love.event.quit(require("tests.run")() > 0 and 1 or 0); return end
    if a == "--shot" then mode = "shot" end
    if a == "--practice" then mode = "practice" end
  end
  love.graphics.setDefaultFilter("nearest", "nearest")
  R, M, Save = require("src.game.rules"), require("src.game.map"), require("src.game.save")
  V, Sfx = require("src.view.view"), require("src.view.sfx")
  V.load(); V.sound = true
  V.canPractice = not love.filesystem.isFused()    -- 설정 창의 연습 모드 단추: 묶어서 내보낸 출시판에서는 숨긴다
  fit()
  if mode == "shot" then
    readOnly = true; shots()
    local smooth = require("src.view.art").smooth()
    print("픽셀 아닌 그림 " .. #smooth .. "개" .. (#smooth > 0 and ": " .. table.concat(smooth, ", ") or ""))
    love.event.quit(); return
  end
  Sfx.load()
  if mode == "practice" then practice(); return end
  loadSave()
end

function act(id, arg)
  local ok = true
  if id == "birthRead" then                          -- 생일을 고른 뒤 내 사주 읽기(남·여를 안 골랐으면 그 칸이 반짝인다)
    if V.birth.sex == 0 then V.askSex = 1.2 else V.reading = true end
  elseif id == "sex" then                              -- 남자·여자(대운 방향). 옛 저장은 사주 자세히 창에서 고른다
    V.birth.sex = arg; if game then game.sex = arg; save() end
  elseif id == "birthBack" then V.reading = false
  elseif id == "sajuDeep" then V.sv.toggleDeep()           -- 사주 자세히 창
  elseif id == "sajuJump" then V.sv.jump()
  elseif id == "start" then
    V.reading = false
    local start = R.birth(V.birthPillars(), { V.birth.year, V.birth.month, V.birth.day, V.birth.hour }, V.birth.sex)
    if game then R.setBirth(game, start) else game = R.new(start, draw) end
    V.say(M.REGIONS[game.home].name .. " 마을"); save()
  elseif id == "turnUp" or id == "turnDown" then V.turn(arg, id == "turnUp" and 1 or -1)
  elseif id == "travel" then
    V.portal = false
    ok = R.travel(game, arg); save()
  elseif id == "portal" then V.portal = false
  elseif id == "map" then V.map, V.world, V.mapAt, V.panX, V.panY = not V.map, false, nil, 0, 0
  elseif id == "world" then V.world, V.panX, V.panY = true, 0, 0
  elseif id == "mapIsland" then V.world, V.mapAt, V.panX, V.panY = false, arg, 0, 0
  elseif id == "pillars" then                              -- 명식 단추: 뽑기 화면 열기 · 뽑기 화면/명식판 닫기(확정 없이 닫으면 되돌림)
    if V.pick then V.pick = false
    elseif V.panel then V.panel = false; R.closeBoard(game); require("src.view.board").help = false; save()
    else V.pick = true end
  elseif id == "drawPick" then                             -- ×1·×10 뽑기: 새 명식 판을 연출 없이 바로 연다(2026-12-30 사용자 결정)
    if R.openBoard(game, arg == 10) then V.pick, V.panel = false, true; save() else V.say("금전 " .. R.drawCost(arg == 10) .. " 필요") end
  elseif id == "confirm" then              -- 확정: 그 판의 공명대로 조각을 한 번 얻고 바로 보여 준다
    if R.confirmBoard(game) > 0 then require("src.view.board").burst(game.boardGot) end   -- 기둥이 하나씩 터지며 받은 조각을 보인다
    save()
  elseif id == "burstOk" then                    -- 연출 중에 누르면 끝까지 넘긴다. 끝나면 한번 더·그만하기로 고른다
    local Board = require("src.view.board")
    if not Board.burstDone() then Board.skipBurst() end
  elseif id == "boardHelp" then local Board = require("src.view.board"); Board.help = not Board.help   -- 명식판 규칙 설명서
  elseif id == "boardAgain" then                 -- 한번 더: 같은 뽑기(×1·×10)로 새 명식. 옛 칸이 날아가고 새 칸이 들어온다(2027-01-01 사용자 요청)
    local Board = require("src.view.board")
    local h, old = game.hand, oldHand
    old[1], old[2], old[3], old[4] = h[1], h[2], h[3], h[4]
    if R.openBoard(game, game.many) then Board.startFx("again", nil, nil, old); save() else V.say("금전 " .. R.drawCost(game.many) .. " 필요") end
  elseif id == "boardStop" then                  -- 그만하기: 확정한 명식 그대로 판을 닫는다
    local Board = require("src.view.board"); Board.endBurst(); Board.help = false; V.panel = false; save()
  elseif id == "grade" then V.grade = arg
  elseif id == "swapMode" then V.swap = not V.swap          -- 조각 교환: 켜면 동물을 눌러 10 → 1
  elseif id == "swapPiece" then if arg % 100 < 12 and R.exchange(game, arg % 100, math.floor(arg / 100)) then save() else V.say("조각 " .. R.EXCHANGE .. "개 필요") end
  elseif id == "gotOk" then V.got = nil
  elseif id == "reroll" or id == "rerollRow" or id == "rerollAll" or id == "rerollCell" or id == "flip" then
    -- 명식판: 바꾸기 전 명식을 남겨 두고, 바뀌면 천명록 연출을 건다(board.lua)
    local h, old = game.hand, oldHand
    old[1], old[2], old[3], old[4] = h[1], h[2], h[3], h[4]
    local Board = require("src.view.board")
    if id == "reroll" then ok = R.reroll(game, arg); if ok then Board.startFx("column", arg, 0, old) end
    elseif id == "rerollRow" then ok = R.rerollRow(game, arg); if ok then Board.startFx("row", nil, arg, old) end
    elseif id == "rerollAll" then ok = R.rerollAll(game); if ok then Board.startFx("all", nil, nil, old) end
    elseif id == "rerollCell" then
      local i, row = math.floor(arg / 10), arg % 10
      ok = R.rerollCell(game, i, row); if ok then Board.startFx("cell", i, row, old) end
    else ok = R.flip(game, arg); if ok then Board.startFx("flip", arg, 0, old) end end
    if not ok and id ~= "flip" then V.say("다이아 부족") end   -- 판은 흐리게 하지 않고 누를 때 알린다
    save()
  elseif id == "settings" then V.settings = not V.settings
  elseif id == "profile" then V.profile = not V.profile
  elseif id == "fateDay" then V.sv.ahead = arg
  elseif id == "fate" then                                 -- 오늘의 운세: 열면 오늘 본 것으로
    V.fate, V.sv.ahead = not V.fate, 0
    if V.fate then clock(); V.sv.look(game); save() end
  elseif id == "mail" or id == "vip" then V.say("준비 중")
  elseif id == "shop" then V.shop, V.gear, V.quest = not V.shop, false, false
  elseif id == "smith" then V.gear, V.shop, V.quest = true, false, false           -- 대장간을 누르면 장신구 강화 창
  elseif id == "townQuest" then V.quest, V.shop = not V.quest, false            -- 의뢰소를 누르면 의뢰 창
  elseif id == "questClaim" then if R.claimQuest(game, true) then save() end
  elseif id == "gear" or id == "shopGear" then V.gear, V.shop = id == "shopGear" or not V.gear, false
  elseif id == "gearSlot" then V.gv.slot = arg
  elseif id == "incenseUse" then V.gv.incense = not V.gv.incense
  elseif id == "gearUp" then
    local slot = V.gv.slot or 1
    ok = R.upgradeGear(game, slot, V.gv.incense) ~= nil
    if not ok then V.say(game.gearGrade[slot] < 1 and "장신구 없음" or game.scrolls < 1 and "주문서 부족" or "더 못 올림") end
    if game.incense < 1 then V.gv.incense = false end
    save()
  elseif id == "buy" then
    local item = type(arg) == "string"                 -- 행운 향·축지부는 이름, 매듭은 장신구 칸 번호
    ok = R.buy(game, item and arg or "extra", not item and arg or nil)
    if ok then V.say(item and (arg == "incense" and "행운 향 +1" or "축지부 +1") or R.Gear.SLOTS[arg].name .. " 실패 한도 +1") elseif not R.inTown(game) then V.say("배꽃 마을에서만") elseif not item and game.gearGrade[arg] < 1 then V.say("장신구 없음") else V.say("금화 부족") end
    save()
  elseif id == "book" then V.list.reset(); V.team, V.slot = true, R.teamOpen(game) >= 2 and 2 or 1
  elseif id == "fortune" then ok = R.chooseFortune(game, arg); save()
  elseif id == "slot" then                       -- 동물 칸: 전장에서는 바로 위에 후보 줄을 열고 닫고, 십이지 창에서는 그 칸을 고른다
    if arg > R.teamOpen(game) then V.say("LV " .. R.TEAM_OPEN[arg]); ok = false
    elseif V.team then V.slot = arg
    elseif V.strip.slot == arg then V.strip.close()
    elseif not V.strip.open(game, arg) then V.say("다른 동물 없음"); ok = false end
  elseif id == "slotSwap" then                   -- 끌어다 놓기: 십의 자리 = 끈 칸, 일의 자리 = 놓은 칸
    local to = arg % 10
    ok = R.swapSlots(game, math.floor(arg / 10), to)
    if ok then
      V.strip.close(); V.strip.pop(to); save()
      if V.team then V.slot = to end
    else V.say(to > R.teamOpen(game) and "LV " .. R.TEAM_OPEN[to] or "대장 칸은 비울 수 없음") end
  elseif id == "slotOut" then                    -- 소환 동물을 칸 밖으로 끌어냈다: 뺀다
    ok = R.place(game, arg, -1)
    if ok then V.strip.close(); V.strip.pop(arg); save() end
  elseif id == "cardPlace" then                  -- 십이지 창의 카드를 칸에 놓기: 빈 칸이면 넣고, 찬 칸이면 바꾼다
    local to, card = arg % 10, math.floor(arg / 10)
    local a, t = card % 100, math.floor(card / 100)
    ok = R.place(game, to, a, t)
    if ok then V.strip.pop(to); V.slot = to; save()
    elseif to > R.teamOpen(game) then V.say("LV " .. R.TEAM_OPEN[to])
    elseif to > 1 and R.usedAt(game, a, t) == 1 and game.team[to] < 0 then V.say("대장 칸은 비울 수 없음") end
  elseif id == "bench" then                      -- 후보 동물: 누르면 바로 그 칸에 들어간다
    local c, k = V.strip.list[arg], V.strip.slot
    ok = c and k and R.place(game, k, c.a, c.t) or false
    V.strip.close()
    if ok then V.strip.pop(k); save() end
  elseif id == "preset" then
    if V.strip.saving then V.strip.saving = false; R.savePreset(game, arg); V.say(arg .. "번에 저장"); save()
    elseif not R.presetUsed(game, arg) then V.say(V.team and "저장을 먼저 누르기" or "십이지에서 저장"); ok = false
    else ok = R.usePreset(game, arg); if ok then V.strip.pop(0); save() end end
  elseif id == "presetSave" then V.strip.saving = not V.strip.saving
  elseif id == "tasks" then                    -- 퀘스트 창: 받을 것이 있는 탭부터(던전은 빼고)
    V.tasks = not V.tasks
    if V.tasks then
      clock()
      for tab = 4, 2, -1 do if R.Tasks.news(game, tab) then V.tv.tab = tab end end
    end
  elseif id == "taskTab" then V.tv.tab = arg
  elseif id:sub(1, 10) == "taskClaim_" then ok = R.claimTask(game, id:sub(11), arg); save()
  elseif id == "taskGo" then                   -- 하러 가기
    if arg == "dungeon" then V.tv.tab = 1
    elseif arg == "pick" then V.tasks, V.pick = false, true
    else V.tasks, V.team, V.slot = false, true, 1 end
  elseif id == "dunEnter" then
    ok = R.enterDungeon(game, arg)
    if ok then V.tasks = false else V.say(game.dun and "던전 안" or game.down > 0 and "쓰러짐" or "오늘 입장 끝") end
    save()
  elseif id == "attend" then                    -- 7일 출석 창: 어디든 한 번 누르면 받고, 다시 누르면 닫힌다
    if R.Attend.can(game) then V.at.stamp(R.claimAttend(game)); Sfx.play("evolve"); save() else V.attend = false end
  elseif id == "week" then V.week = not V.week; if V.week then clock() end       -- 요일 던전 창
  elseif id == "dunTab" then V.wv.tab = arg
  elseif id == "rockEnter" then                -- 바위 깨기
    ok = R.enterRock(game)
    if ok then V.week = false else V.say(game.dun and "던전 안" or "쓰러짐") end
  elseif id == "weekEnter" then
    clock()
    ok = R.enterDungeon(game, R.Tasks.WEEK_DUN)
    if ok then V.week = false else V.say(game.dun and "던전 안" or game.down > 0 and "쓰러짐" or "오늘 입장 끝") end
    save()
  elseif id == "dunLeave" then R.leaveDungeon(game); save()
  elseif id == "swift" then
    ok = R.useSwift(game)
    if not ok then V.say(game.swift < 1 and "축지부 없음" or "시간 가득") end
    save()
  elseif id == "animalTurn" then V.animal = V.animal > 11 and 12 + (V.animal - 12 + arg) % 8 or (V.animal + arg) % 12      -- 신수는 신수끼리
  elseif id == "animalTab" then V.av.tab = arg
  elseif id == "animalTip" then V.av.touchTip(arg)       -- 거리·음양 단추: 말풍선
  elseif id == "rankUp" then ok = R.promote(game, arg, V.grade or 1); save()
  elseif id == "pick" then V.animal = arg % 100; if V.animal < 12 then V.grade = math.floor(arg / 100) end       -- 동물 창(레벨 업·스킬·소환)
  elseif id == "animal" then V.animal, V.place = nil, false
  elseif id == "summon" then                   -- 배치 창 열기(어느 칸에 놓을지 ▲▼를 보고 고른다)
    if R.levelOf(game, arg, V.grade or 1) < 1 then V.say("아직 없음") else V.place = true; V.av.resetPlace() end
  elseif id == "placeClose" then V.place = false
  elseif id == "summonAt" then
    ok = V.animal and R.place(game, arg, V.animal, V.grade or 1)
    if ok then V.slot, V.place, V.animal = arg, false, nil
    elseif V.animal and arg > 1 and game.team[arg] < 0 and R.usedAt(game, V.animal, V.grade or 1) == 1 then V.say("대장 칸은 비울 수 없음") end
    save()
  elseif id == "autoTeam" then
    V.say(R.autoTeam(game) and "가장 센 배치" or "이미 가장 셈"); save()
  elseif id == "unslot" then ok = R.place(game, V.slot, -1); save()
  elseif id == "obtain" then ok = R.obtain(game, arg, V.grade or 1); save()
  elseif id == "trade" then ok = R.trade(game, arg); if not ok then V.say("왕 조각 부족") end; save()      -- 신수 창 합치기
  elseif id == "tradeAll" then ok = R.trade(game, arg, 1e9); if not ok then V.say("왕 조각 부족") end; save()
  elseif id == "holyUp" then ok = R.holyUp(game, arg); save()
  elseif id == "many" then R.setMany(game, arg == 10)
  elseif id == "statHelp" then V.stat.show()
  elseif id == "statMore" then V.stat.detail(arg)            -- 그 능력치가 나온 계산
  elseif id == "statBack" then V.stat.more = nil
  elseif id == "statClose" then V.stat.open = false
  elseif id == "team" then V.swap, V.stat.open = false, false; V.team, V.filter, V.animal, V.place = false, nil, nil, false
  elseif id == "filter" then V.filter = arg > 0 and arg or nil; V.list.reset()
  elseif id == "restart" then V.restart = true
  elseif id == "restartNo" then V.restart = false
  elseif id == "restartYes" then             -- 처음부터: 지금 저장은 따로 남기고(되살리기용) 사주 고르기 화면으로
    save()
    local old = love.filesystem.read(SAVE_FILE)
    if old then love.filesystem.write("field-before-restart.txt", old) end
    love.filesystem.remove(SAVE_FILE); love.filesystem.remove(SAVE_FILE .. ".bak")
    game = nil; closeAll()
  elseif id == "practiceOn" then practiceOn()
  elseif id == "practiceOff" then practiceOff()
  elseif id == "sound" then V.sound = not V.sound; Sfx.on = V.sound
  elseif id == "pAnimal" then practiceSet((game.animal + arg) % 12, math.min(4, R.heroTier(game)))
  elseif id == "pTier" then practiceSet(game.animal % 12, arg)      -- 신수가 대장이면 쥐부터
  elseif id == "pSkill" then practiceSkill(arg)
  elseif id == "pSpeed" then V.practiceFast = arg == 2; game.rush = V.practiceFast and RUSH or nil
  elseif id == "pLevel" then practiceLevel(game.level + arg); V.practiceLv = game.level
  else return end
  if ok then Sfx.play("tap") end
end

local release
local function moveInput()
  if V.stick then return V.stick.mx, V.stick.my end
  local k = love.keyboard.isDown
  local x = (k("right", "d") and 1 or 0) - (k("left", "a") and 1 or 0)
  local y = (k("down", "s") and 1 or 0) - (k("up", "w") and 1 or 0)
  return x, y
end

function love.update(dt)
  if not V then return end
  dt = math.min(dt, .1)
  if not choosing() then
    if V.attendWait and not V.blocked(game) and not game.dun then V.attendWait = false; V.at.show(); release() end      -- 다른 창·던전이 끝난 뒤에 뜬다
    if not V.blocked(game) then
      local mx, my = moveInput()
      carry = carry + dt
      while carry >= STEP do carry = carry - STEP; if V.practice then practiceStep() end; R.step(game, STEP, mx, my) end
    end
    if V.practice then game.hp, game.gold, game.luck = game.stats.hp, PLENTY, PLENTY end  -- 연습: 쓰러지지 않고, 금전·다이아는 아무리 써도 그대로(2027-01-02 사용자 요청)
    V.gain.play = Sfx.play
    V.consume(game, Sfx.play)
    clockTimer = clockTimer + dt
    if clockTimer >= 1 then clockTimer = 0; clock() end
    saveTimer = saveTimer + dt
    if saveTimer >= 10 then saveTimer = 0; save() end
  end
  V.update(game, dt)
  if V.askSex then V.askSex = V.askSex > dt and V.askSex - dt or nil end
  -- 생년월일은 누르고 있으면 이어진다
  if V.held == "turnUp" or V.held == "turnDown" then
    heldTime = heldTime + dt
    if heldTime > .4 then heldTime = heldTime - .06; act(V.held, V.heldArg) end
  end
end

function love.draw()
  if not V then return end
  love.graphics.clear(.04, .04, .08)
  love.graphics.setScissor(offsetX, offsetY, math.ceil(VIEW_W * scale), math.ceil(VIEW_H * scale))
  love.graphics.push()
  love.graphics.translate(offsetX, offsetY)
  love.graphics.scale(scale)
  paint()
  love.graphics.pop()
  love.graphics.setScissor()
end

-- 단추가 아닌 곳을 누르고 끌면 그 자리가 조이스틱이 된다. 모바일 터치도 마우스로 들어온다
function love.mousepressed(x, y, b)
  if b ~= 1 or not V then return end
  local vx, vy = (x - offsetX) / scale, (y - offsetY) / scale
  local id, arg = V.hit(vx, vy)
  if not choosing() and V.strip.press(game, id, arg, vx, vy) then return end       -- 동물 칸·후보 줄은 손을 뗄 때 정한다
  if V.scroll().press(id, arg, vx, vy, game) then return end       -- 넘기는 목록·긴 글도 손을 뗄 때
  if id == "mapDrag" then V.drag = { x = vx, y = vy, px = V.panX or 0, py = V.panY or 0 }   -- 지도를 눌러 끌면 카메라가 옮겨 간다
  elseif id then V.held, V.heldArg, heldTime = id, arg, 0; act(id, arg)
  elseif not choosing() then V.stick = { x = vx, y = vy, mx = 0, my = 0 } end
end
function love.mousemoved(x, y, _, _, touch)
  if V then V.mx, V.my = not touch and (x - offsetX) / scale or nil, not touch and (y - offsetY) / scale or nil end      -- 마우스를 올린 자리(손가락은 빼고)
  if V and (V.strip.move((x - offsetX) / scale, (y - offsetY) / scale) or V.scroll().move((y - offsetY) / scale, (x - offsetX) / scale)) then return end
  local d = V and V.drag
  if d then                                        -- 지도 끌기: 끈 만큼 지도가 따라 움직인다(끝없이 가지 않게 ±500px)
    local vx, vy = (x - offsetX) / scale, (y - offsetY) / scale
    V.panX = math.max(-500, math.min(500, d.px + vx - d.x))
    V.panY = math.max(-500, math.min(500, d.py + vy - d.y))
    return
  end
  local s = V and V.stick
  if not s then return end
  local dx, dy = ((x - offsetX) / scale - s.x) / STICK, ((y - offsetY) / scale - s.y) / STICK
  local len = math.sqrt(dx * dx + dy * dy)
  if len > 1 then dx, dy = dx / len, dy / len end
  s.mx, s.my = dx, dy
end
function release() V.held, V.heldArg, V.stick, V.drag = nil, nil, nil, nil; V.strip.cancel(); V.list.cancel(); V.sv.cancel() end
function love.mousereleased(_, _, b)
  if b ~= 1 or not V then return end
  local id, arg = V.strip.release()
  if not id then id, arg = V.scroll().release() end
  release()
  if id then act(id, arg) end
end
function love.keypressed(key)
  if key == "escape" then love.event.quit() end
  if V and V.practice and game then                -- 연습: Q·E 동물, 1~4 단계, -·= 레벨
    if key == "q" then act("pAnimal", -1) elseif key == "e" then act("pAnimal", 1)
    elseif key == "1" or key == "2" or key == "3" or key == "4" then act("pTier", tonumber(key))
    elseif key == "-" then act("pLevel", -1) elseif key == "=" then act("pLevel", 1)
    elseif key == "0" then act("pSkill", 0) elseif key == "7" or key == "8" or key == "9" then local k = tonumber(key) - 6; if k < R.heroTier(game) then act("pSkill", k) end end
  end
end
function love.resize() fit() end
function love.wheelmoved(_, n) if V then V.scroll().wheel(n) end end      -- 마우스 바퀴: 십이지 목록·사주 자세히

-- 앱을 내리면 바로 저장한다(다녀온 사이 보상은 없다, 2026-12-29 사용자 결정)
function love.focus(on)
  if not V then return end
  if not on then release(); save() end
end
function love.quit() if V then save() end end
