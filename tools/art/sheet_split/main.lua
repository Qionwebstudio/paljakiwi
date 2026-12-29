-- 가로로 늘어놓은 합본을 그림마다 자른다(Python 없는 컴퓨터용, 창 없음).
--   lovec tools/art/sheet_split <합본.png> <결과폴더> <이름1> <이름2> ...
-- 투명하지 않은 세로줄이 이어진 구간을 찾고, 40px 넘게 빈 틈으로 나눈다. 구간 수가 이름 수와 다르면 멈춘다.
-- 결과: 구간마다 위아래 투명 여백을 잘라 사방 6px. 반투명은 그대로 둔다(변환 도구가 정리).
local function load(path)
  local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close()
  return love.image.newImageData(love.filesystem.newFileData(s, "a.png"))
end
function love.load(args)
  local d = load(args[1])
  local w, h = d:getDimensions()
  local names = {}
  for i = 3, #args do names[#names + 1] = args[i] end
  local filled = {}
  for x = 0, w - 1 do
    filled[x] = false
    for y = 0, h - 1, 2 do local _, _, _, a = d:getPixel(x, y); if a > .5 then filled[x] = true; break end end
  end
  local runs, start, gap = {}, nil, 0
  for x = 0, w do
    if x < w and filled[x] then
      if not start then start = x end
      gap = 0
    elseif start then
      gap = gap + 1
      if gap > 40 or x == w then runs[#runs + 1] = { start, x - gap }; start, gap = nil, 0 end
    end
  end
  if #runs ~= #names then print(("구간 %d개, 이름 %d개: 다르다. 멈춤"):format(#runs, #names)); love.event.quit(1); return end
  for k, r in ipairs(runs) do
    local x0, x1, y0, y1 = r[1], r[2], h, -1
    for y = 0, h - 1 do for x = x0, x1 do local _, _, _, a = d:getPixel(x, y); if a > .5 then if y < y0 then y0 = y end; if y > y1 then y1 = y end end end end
    local o = love.image.newImageData(x1 - x0 + 13, y1 - y0 + 13)
    o:paste(d, 6, 6, x0, y0, x1 - x0 + 1, y1 - y0 + 1)
    local f = assert(io.open(args[2] .. "/" .. names[k] .. ".png", "wb")); f:write(o:encode("png"):getString()); f:close()
    print(names[k], x1 - x0 + 1, y1 - y0 + 1)
  end
  love.event.quit()
end
