-- 효과음: 파일 없이 코드로 만든 짧은 소리(외부 음원 라이선스 걱정 없음)
local Sfx = { on = true }
local sources = {}
local RATE = 22050

local function make(length, fn, volume)
  local n = math.floor(RATE * length)
  local data = love.sound.newSoundData(n, RATE, 16, 1)
  for i = 0, n - 1 do
    local t = i / RATE
    data:setSample(i, math.max(-1, math.min(1, fn(t, t / length) * volume)))
  end
  return love.audio.newSource(data)
end
local function sine(f, t) return math.sin(2 * math.pi * f * t) end
local function notes(list, step)
  return function(t)
    local i = math.min(#list, math.floor(t / step) + 1)
    local u = t - (i - 1) * step
    return (sine(list[i], t) + .3 * sine(list[i] * 2, t)) * math.exp(-u * 9) * math.min(1, u * 200)
  end
end

function Sfx.load()
  sources.hit = make(.08, function(t, p) return (sine(190 - 900 * t, t) + (love.math.random() - .5)) * (1 - p) end, .16)
  sources.chomp = make(.18, function(t, p) return (sine(420 - 1700 * t, t) + (love.math.random() - .5) * .8) * (1 - p) ^ 2 end, .4)
  sources.eat = make(.16, function(t, p) return sine(260 + 2400 * t, t) * math.sin(math.pi * p) end, .28)
  sources.tap = make(.06, function(t, p) return sine(700, t) * (1 - p) ^ 2 end, .2)
  sources.tick = make(.03, function(t, p) return sine(1300, t) * (1 - p) ^ 3 end, .14)              -- 룰렛 도는 딸깍
  sources.land = make(.28, notes({ 880, 1320 }, .06), .22)                                      -- 룰렛 멈춤
  sources.level = make(.5, notes({ 392, 494, 587 }, .1), .28)
  sources.evolve = make(1.1, notes({ 294, 370, 440, 587, 740 }, .14), .35)
  sources.bank = make(.45, notes({ 784, 988, 1175 }, .07), .2)
  sources.gain = make(.42, notes({ 1319, 1976 }, .07), .13)                                     -- 얻은 능력치: 띠링
  sources.down = make(.6, notes({ 294, 247, 196 }, .16), .3)
end

function Sfx.play(name)
  local s = sources[name]
  if Sfx.on and s then s:stop(); s:play() end
end

return Sfx
