-- 공격 이펙트 시트 재생(2027-01-02 사용자가 고른 VfxSmith 이펙트 26가지, MIT. assets/art/fx/vfx-LICENSE.txt). 시트·자리표는 tools/art/vfx_sheet.py가 만든다.
-- 어느 동물의 어느 스킬에 쓰는지는 docs/EFFECTS.md. 대장은 한 칸 2px, 부하는 1px. 한 이펙트 = 그리기 한 번이라 가볍다.
local DATA = require("src.view.vfxdata")
local lg = love.graphics
local floor, min = math.floor, math.min
local F = {}
local img, quads = {}, {}
local list, free = {}, {}
F.list = list
-- 상대에게 맞아 터지는 것은 조금 더 크게(2027-01-02 사용자 요청)
F.GROW = 1.25
local HITS = {}; for name in ("clawG clawS arrowhit rockhit slashF slashY dash comboY missilehit lancehit meteorhit smite thorns wave"):gmatch("%w+") do HITS[name] = true end
function F.load()
  for k = 1, DATA.pages do img[k] = lg.newImage("assets/art/fx/vfx-" .. k .. ".png"); img[k]:setFilter("nearest", "nearest") end
  for name, d in pairs(DATA) do
    if type(d) == "table" then
      local q = {}
      for i = 1, #d do local c = d[i]; q[i] = lg.newQuad(c[2], c[3], c[4], c[5], img[c[1]]:getDimensions()) end
      quads[name] = q
    end
  end
end
function F.time(name) return #DATA[name] / DATA[name].fps end
-- 한 장면을 그린다. i = 장면 번호(1부터), sx·sy = 배율(음수면 뒤집음)
function F.cell(name, i, x, y, angle, sx, sy)
  local c = DATA[name][i]
  lg.draw(img[c[1]], quads[name][i], floor(x / 2 + .5) * 2, floor(y / 2 + .5) * 2, angle or 0, sx, sy or sx, c[6], c[7])
end
-- 되풀이하는 것(불줄기·불덩이·회오리·포탈): t초째 장면
function F.loop(name, t, x, y, angle, sx, sy) local d = DATA[name]; F.cell(name, floor(t * d.fps) % #d + 1, x, y, angle, sx, sy) end
-- 한 번 재생. left = 왼쪽을 보게, s = 배율, wait = 기다릴 초, rate = 빠르기, under = 캐릭터 아래에
function F.play(name, x, y, left, s, wait, rate, under)
  local f = table.remove(free) or {}
  f.name, f.x, f.y, f.left, f.s, f.t, f.rate, f.under, f.to, f.life, f.dx, f.dy, f.on, f.hold = name, x, y, left, (s or 2) * (HITS[name] and F.GROW or 1), -(wait or 0), rate or 1, under, nil, nil, nil, nil, nil, nil
  if #list > 70 then free[#free + 1] = table.remove(list, 1) end
  list[#list + 1] = f
  return f
end
function F.clear() while #list > 0 do free[#free + 1] = table.remove(list) end end
function F.update(dt)
  for i = #list, 1, -1 do
    local f = list[i]
    f.t = f.t + dt * (f.t < 0 and 1 or f.rate)
    if f.on and f.t < f.hold then f.x, f.y = f.on.x, f.on.y + 2 end      -- 상대 발밑에 붙어 다닌다(hold초까지: 땅을 내려친 뒤에는 그 자리에 남는다)
    if f.dx and f.t > 0 then f.x, f.y = f.x + f.dx * dt, f.y + f.dy * dt end
    if f.t >= (f.life or F.time(f.name)) then free[#free + 1] = table.remove(list, i) end
  end
end
function F.draw(under)
  lg.setColor(1, 1, 1)
  for i = 1, #list do
    local f = list[i]
    if f.t >= 0 and (f.under or false) == under then
      local d = DATA[f.name]
      local k = floor(f.t * d.fps)
      F.cell(f.name, d.loop and k % #d + 1 or min(#d, k + 1), f.x, f.y, 0, f.left and -f.s or f.s, f.s)
    end
  end
end
return F
