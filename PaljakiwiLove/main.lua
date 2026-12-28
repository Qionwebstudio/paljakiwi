-- 팔자키우기 시작점: 창 맞춤·입력·저장·시간 진행. 규칙은 src/game(순수 Lua), 그리기는 src/view.
local VIEW_W, VIEW_H = 720, 1280      -- 게임 좌표(세로). 창 크기에 맞춰 비율대로 늘린다
local SAVE_FILE = "field.txt"
local STEP = 1 / 60
local STICK = 92                      -- 끌기 최대 길이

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
  -- 쓰다가 꺼져도 되살릴 수 있게 직전 저장을 남긴다
  local old = love.filesystem.read(SAVE_FILE)
  if old and Save.decode(old) then love.filesystem.write(SAVE_FILE .. ".bak", old) end
  love.filesystem.write(SAVE_FILE, Save.encode(game, os.time()))
end

local function reward(seconds)
  local gold = R.offline(game, seconds)
  if gold > 0 then V.offline = "+" .. V.number(gold); save() end
end

local function loadSave()
  for _, name in ipairs({ SAVE_FILE, SAVE_FILE .. ".bak" }) do
    local text = love.filesystem.read(name)
    local g, time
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
  local function quiet() end
  local function shoot(name)
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear()
    if game then V.draw(game) else V.drawPick() end
    love.graphics.setCanvas()
    canvas:newImageData():encode("png", "shot-" .. name .. ".png")
    print(love.filesystem.getSaveDirectory() .. "/shot-" .. name .. ".png")
  end
  local function run(seconds, mx, my)
    for _ = 1, seconds * 60 do R.step(game, STEP, mx or 0, my or 0); V.consume(game, quiet); V.update(game, STEP) end
  end
  love.math.setRandomSeed(8)
  shoot("pick")
  game = R.new(2, draw)
  run(.2); shoot("home")
  V.hint = false
  -- 확인용으로 힘을 올려 방위마다 한 장
  local function visit(name, level, x, y)
    game.level = level; R.refresh(game)
    game.x, game.y, game.hp = x, y, game.stats.hp
    run(1.4); game.hp = game.stats.hp * .8; V.flash = 0; shoot(name)
  end
  visit("east", 4, 560, 60)
  game.charms = { 3, 1, 1, 9, 1 }; game.equip = { 1, 1, 0, 1, 1 }; game.pillars = { 7, 7, 7, 4 }; game.hand = { 48, 12, 26, 9 }; game.luck = 4
  game.gold, game.pouch = 5000, 90
  game.spill, game.spillX, game.spillY = 40, 200, 1500
  visit("south", 14, 60, 1150)
  visit("north", 26, 0, -1950)
  visit("west", 24, -1250, 100)
  game.spill = 0; game.x, game.y, game.pouch = 40, 110, 0; run(.3); V.noticeTime = 0; shoot("pillars")
  V.bag = true; shoot("charms"); V.bag = false
  game.pending = 1; R.offerFortune(game); shoot("fortune")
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
  elseif id == "raise" then ok = R.raise(game, arg)
  elseif id == "reroll" then ok = R.reroll(game, arg); save()
  elseif id == "flip" then ok = R.flip(game, arg); save()
  elseif id == "bag" then V.bag = not V.bag
  elseif id == "charm" then ok = R.toggleCharm(game, arg)
  elseif id == "fortune" then ok = R.chooseFortune(game, arg); save()
  elseif id == "close" then V.offline = nil
  elseif id == "sound" then V.sound = not V.sound; Sfx.on = V.sound
  else return end
  if ok then Sfx.play("tap") end
end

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
  if game then
    if not V.blocked(game) then
      local mx, my = moveInput()
      carry = carry + dt
      while carry >= STEP do carry = carry - STEP; R.step(game, STEP, mx, my) end
    end
    V.consume(game, Sfx.play)
    saveTimer = saveTimer + dt
    if saveTimer >= 10 then saveTimer = 0; save() end
  end
  V.update(game, dt)
  -- 기둥 세우기는 누르고 있으면 이어서 한다
  if V.held == "raise" then
    heldTime = heldTime + dt
    if heldTime > .4 then heldTime = heldTime - .09; act("raise", V.heldArg) end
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

-- 단추가 아닌 곳을 누르고 끌면 그 자리가 조이스틱이 된다. 모바일 터치도 마우스로 들어온다
function love.mousepressed(x, y, b)
  if b ~= 1 or not V then return end
  local vx, vy = (x - offsetX) / scale, (y - offsetY) / scale
  local id, arg = V.hit(vx, vy)
  if id then V.held, V.heldArg, heldTime = id, arg, 0; act(id, arg)
  elseif game then V.stick = { x = vx, y = vy, mx = 0, my = 0 } end
end
function love.mousemoved(x, y)
  local s = V and V.stick
  if not s then return end
  local dx, dy = ((x - offsetX) / scale - s.x) / STICK, ((y - offsetY) / scale - s.y) / STICK
  local len = math.sqrt(dx * dx + dy * dy)
  if len > 1 then dx, dy = dx / len, dy / len end
  s.mx, s.my = dx, dy
end
local function release() V.held, V.heldArg, V.stick = nil, nil, nil end
function love.mousereleased() if V then release() end end
function love.keypressed(key) if key == "escape" then love.event.quit() end end
function love.resize() fit() end

-- 앱을 내리면 바로 저장하고, 모바일에서 돌아오면 비운 시간만큼 보상한다
local leftAt
function love.focus(on)
  if not V then return end
  if not on then release(); leftAt = os.time(); save() end
end
function love.visible(on)
  if on and leftAt and game and not V.offline and love.system.getOS() == "Android" then reward(os.time() - leftAt) end
end
function love.quit() if V then save() end end
