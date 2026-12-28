-- 팔자키우기 시작점. 지금은 세팅 확인용 첫 화면: 명식 네 기둥을 뽑아 보여 주고, 화면을 누르면 다시 뽑는다.
-- 게임 규칙은 src/(순수 Lua)에 두고, 이 파일은 그 함수를 불러 그리기만 한다.
local G = require("src.saju.ganji")

-- 게임 좌표(세로 720×1280). 창 크기와 상관없이 이 크기로 그리고 비율을 맞춰 늘린다.
local VIEW_W, VIEW_H = 720, 1280
local scale, offsetX, offsetY = 1, 0, 0

local fonts, images = {}, {}
local hand = {}
local shotFrames = nil

-- 난수 주입 규칙(AGENTS.md): 규칙 함수에는 draw(n) → 0..n-1 을 넘긴다
local function draw(n) return love.math.random(0, n - 1) end

local function fit()
  local w, h = love.graphics.getDimensions()
  scale = math.min(w / VIEW_W, h / VIEW_H)
  offsetX = math.floor((w - VIEW_W * scale) / 2 + .5)
  offsetY = math.floor((h - VIEW_H * scale) / 2 + .5)
end

-- 화면 좌표 → 게임 좌표 (터치·마우스 공용)
local function toView(x, y) return (x - offsetX) / scale, (y - offsetY) / scale end

function love.load(args)
  for _, a in ipairs(args) do
    if a == "--test" then love.event.quit(require("tests.run")() > 0 and 1 or 0); return end
    if a == "--shot" then shotFrames = 3 end   -- 확인용: 몇 프레임 뒤 저장 폴더에 shot.png를 남기고 끈다
  end
  -- 픽셀아트가 흐려지지 않게 가장 가까운 픽셀로 늘린다
  love.graphics.setDefaultFilter("nearest", "nearest")
  fonts.big = love.graphics.newFont("assets/fonts/Galmuri11.ttf", 48)
  fonts.small = love.graphics.newFont("assets/fonts/Galmuri11.ttf", 24)
  for i, id in ipairs(G.animalIds) do images[i] = love.graphics.newImage("assets/art/cubs/" .. id .. ".png") end
  hand = G.deal(draw)
  fit()
end

function love.resize() fit() end

function love.update(dt)
  if shotFrames then
    shotFrames = shotFrames - 1
    if shotFrames == 0 then
      love.graphics.captureScreenshot(function(data)
        data:encode("png", "shot.png")
        print(love.filesystem.getSaveDirectory() .. "/shot.png")
        love.event.quit()
      end)
    end
  end
end

local elementColors = { { .35, .75, .4 }, { .9, .35, .3 }, { .85, .7, .35 }, { .85, .85, .9 }, { .3, .5, .9 } }
local pillarNames = { "연", "월", "일", "시" }

function love.draw()
  love.graphics.clear(.08, .07, .1)
  love.graphics.push()
  love.graphics.translate(offsetX, offsetY)
  love.graphics.scale(scale)
  love.graphics.setColor(.14, .12, .17)
  love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)

  for i, card in ipairs(hand) do
    local x = 40 + (i - 1) * 165
    local e = G.stemElement(card) + 1
    love.graphics.setColor(elementColors[e])
    love.graphics.rectangle("line", x, 140, 145, 300, 12)
    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(fonts.small)
    love.graphics.printf(pillarNames[i], x, 100, 145, "center")
    love.graphics.setFont(fonts.big)
    love.graphics.printf(G.stems[G.stem(card) + 1], x, 170, 145, "center")
    love.graphics.printf(G.branches[G.branch(card) + 1], x, 250, 145, "center")
    love.graphics.setFont(fonts.small)
    love.graphics.printf(G.resonates(card) and "공명" or "", x, 380, 145, "center")
  end

  -- 연주 띠 동물 새끼 그림 (긴 변 360px로 맞춤)
  local img = images[G.branch(hand[1]) + 1]
  local s = 360 / math.max(img:getWidth(), img:getHeight())
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(img, VIEW_W / 2, 900, 0, s, s, img:getWidth() / 2, img:getHeight() / 2)

  love.graphics.setFont(fonts.small)
  love.graphics.printf("탭: 리롤", 0, VIEW_H - 80, VIEW_W, "center")
  love.graphics.pop()
end

local function tap(x, y)
  local vx, vy = toView(x, y)
  if vx >= 0 and vy >= 0 and vx <= VIEW_W and vy <= VIEW_H then hand = G.deal(draw) end
end

-- 마우스와 터치를 하나로(모바일에서는 터치가 마우스로도 들어오므로 마우스만 쓴다)
function love.mousepressed(x, y, button) if button == 1 then tap(x, y) end end

function love.keypressed(key) if key == "escape" then love.event.quit() end end
