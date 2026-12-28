-- 팔자키우기 시작점: 창 맞춤·입력·저장·시간 진행. 규칙은 src/game(순수 Lua), 그리기는 src/view.
local VIEW_W, VIEW_H = 720, 1280      -- 게임 좌표(세로). 창 크기에 맞춰 비율대로 늘린다
local SAVE_FILE = "save.txt"
local STEP = 1 / 60

local R, Save, V, Sfx
local game                            -- nil이면 동물 고르기 화면
local scale, offsetX, offsetY = 1, 0, 0
local saveTimer, heldTime, carry = 0, 0, 0
local readOnly = false                -- 확인용 실행은 저장하지 않는다

-- 난수 주입 규칙(AGENTS.md): 규칙 함수에는 draw(n) → 0..n-1 을 넘긴다
local function draw(n) return love.math.random(0, n - 1) end

local function fit()
  local w, h = love.graphics.getDimensions()
  scale = math.min(w / VIEW_W, h / VIEW_H)
  offsetX = math.floor((w - VIEW_W * scale) / 2 + .5)
  offsetY = math.floor((h - VIEW_H * scale) / 2 + .5)
end

local function save()
  if not game or readOnly then return end
  local text = Save.encode(game, os.time())
  -- 쓰다가 꺼져도 되살릴 수 있게 직전 저장을 남긴다
  local old = love.filesystem.read(SAVE_FILE)
  if old and Save.decode(old) then love.filesystem.write(SAVE_FILE .. ".bak", old) end
  love.filesystem.write(SAVE_FILE, text)
end

local function reward(seconds)
  local gold, exp, counted = R.offline(game, seconds)
  if counted then
    V.offline = { gold = "+" .. V.number(gold), exp = "+" .. V.number(exp) }
    save()
  end
end

local function loadSave()
  for _, name in ipairs({ SAVE_FILE, SAVE_FILE .. ".bak" }) do
    local text = love.filesystem.read(name)
    local g, time = nil, 0
    if text then g, time = Save.decode(text) end
    if g then
      game = R.start(g, draw)
      reward(os.time() - time)
      return
    end
  end
end

-- 확인용: 장면별 그림을 720×1280으로 저장 폴더에 남긴다(저장 파일은 건드리지 않는다)
local function shots()
  local canvas = love.graphics.newCanvas(VIEW_W, VIEW_H)
  local function shoot(name)
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear()
    if game then V.draw(game) else V.drawPick() end
    love.graphics.setCanvas()
    canvas:newImageData():encode("png", "shot-" .. name .. ".png")
    print(love.filesystem.getSaveDirectory() .. "/shot-" .. name .. ".png")
  end
  local function run(seconds)
    for _ = 1, seconds * 60 do
      R.step(game, STEP); V.consume(game, function() end); V.update(game, STEP)
      for i = 1, 5 do R.upgrade(game, i) end
      if game.pending > 0 then R.chooseFortune(game, 1) end
    end
  end
  local function untilPhase(phase, time)
    for _ = 1, 3000 do
      if game.phase == phase and game.timer >= time then return end
      R.step(game, STEP); V.consume(game, function() end); V.update(game, STEP)
    end
  end
  love.math.setRandomSeed(8)
  shoot("pick")
  game = R.new(2, draw)
  untilPhase("fight", .3); shoot("start")
  run(200); untilPhase("eat", .2); shoot("eat")
  V.tab = 2; untilPhase("fight", .3); shoot("board")
  V.tab = 3; shoot("dex")
  V.tab = 1; game.stage, game.wave, game.farming = 25, R.WAVES, false
  R.gainExp(game, 1e5); R.spawn(game); untilPhase("fight", .5); V.flash = 0; shoot("boss")
  game.pending = 1; R.offerFortune(game); shoot("fortune")
  game.pending = 0; reward(3600); shoot("offline")
end

function love.load(args)
  local mode
  for _, a in ipairs(args) do
    if a == "--test" then love.event.quit(require("tests.run")() > 0 and 1 or 0); return end
    if a == "--shot" then mode = "shot" end
  end
  love.graphics.setDefaultFilter("nearest", "nearest")
  R, Save = require("src.game.rules"), require("src.game.save")
  V, Sfx = require("src.view.view"), require("src.view.sfx")
  V.load(); V.sound = true
  fit()
  if mode == "shot" then readOnly = true; shots(); love.event.quit(); return end
  Sfx.load()
  loadSave()
end

local function act(id, arg)
  local ok = true
  if id == "pick" then game = R.new(arg, draw); save()
  elseif id == "tab" then V.tab = arg
  elseif id == "up" then ok = R.upgrade(game, arg)
  elseif id == "chomp" then R.chompNow(game); return
  elseif id == "auto" then game.auto = not game.auto
  elseif id == "boss" then ok = R.challenge(game)
  elseif id == "reroll" then ok = R.reroll(game, arg); save()
  elseif id == "flip" then ok = R.flip(game, arg); save()
  elseif id == "fortune" then ok = R.chooseFortune(game, arg); save()
  elseif id == "close" then V.offline = nil
  elseif id == "sound" then V.sound = not V.sound; Sfx.on = V.sound
  else return end
  if ok then Sfx.play("tap") end
end

function love.update(dt)
  if not V then return end
  dt = math.min(dt, .25)
  if game then
    if not V.offline then
      carry = carry + dt
      while carry >= STEP do carry = carry - STEP; R.step(game, STEP) end
    end
    V.consume(game, Sfx.play)
    saveTimer = saveTimer + dt
    if saveTimer >= 10 then saveTimer = 0; save() end
  end
  V.update(game, dt)
  -- 강화는 누르고 있으면 이어서 산다
  if V.held == "up" then
    heldTime = heldTime + dt
    if heldTime > .4 then heldTime = heldTime - .07; act("up", V.heldArg) end
  end
end

function love.draw()
  if not V then return end
  love.graphics.clear(.04, .04, .08)
  love.graphics.setScissor(offsetX, offsetY, math.ceil(VIEW_W * scale), math.ceil(VIEW_H * scale))
  love.graphics.push()
  love.graphics.translate(offsetX, offsetY)
  love.graphics.scale(scale)
  if game then V.draw(game) else V.drawPick() end
  love.graphics.pop()
  love.graphics.setScissor()
end

-- 모바일 터치도 마우스로 들어오므로 마우스만 쓴다
function love.mousepressed(x, y, b)
  if b ~= 1 or not V then return end
  local id, arg = V.hit((x - offsetX) / scale, (y - offsetY) / scale)
  if id then V.held, V.heldArg, heldTime = id, arg, 0; act(id, arg) end
end
function love.mousereleased() if V then V.held, V.heldArg = nil, nil end end
function love.keypressed(key)
  if key == "space" and game and not V.offline and game.pending == 0 then R.chompNow(game)
  elseif key == "escape" then love.event.quit() end
end
function love.resize() fit() end

-- 앱을 내리면 바로 저장하고, 돌아오면 비운 시간만큼 보상한다
local leftAt
function love.focus(on)
  if not V then return end
  if not on then V.held = nil; leftAt = os.time(); save() end
end
function love.visible(on)
  if on and leftAt and game and not V.offline and love.system.getOS() == "Android" then reward(os.time() - leftAt) end
end
function love.quit() if V then save() end end
