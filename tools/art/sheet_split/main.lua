-- 합본을 그림마다 자른다(Python 없는 컴퓨터용, 창 없음). 여러 줄이면 줄부터 나누고 왼쪽 위부터 행 우선으로 번호를 매긴다.
--   lovec tools/art/sheet_split <합본.png> <결과폴더> <이름1> <이름2> ...
-- 투명하지 않은 줄(가로)·세로줄이 이어진 구간을 찾고, GAP(20px) 넘게 빈 틈으로 나눈다. 구간 수가 이름 수와 다르면 멈춘다.
-- 결과: 구간마다 투명 여백을 잘라 사방 6px. 반투명은 그대로 둔다(변환 도구가 정리).
local function load(path)
  local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close()
  return love.image.newImageData(love.filesystem.newFileData(s, "a.png"))
end
local GAP = 20
local function spans(filled, n)
  local runs, start, gap = {}, nil, 0
  for x = 0, n do
    if x < n and filled[x] then
      if not start then start = x end
      gap = 0
    elseif start then
      gap = gap + 1
      if gap > GAP or x == n then runs[#runs + 1] = { start, x - gap }; start, gap = nil, 0 end
    end
  end
  return runs
end
local function opaque(d, x, y) local _, _, _, a = d:getPixel(x, y); return a > .5 end
function love.load(args)
  local d = load(args[1])
  local w, h = d:getDimensions()
  local names = {}
  for i = 3, #args do names[#names + 1] = args[i] end
  local rowsFilled = {}
  for y = 0, h - 1 do
    rowsFilled[y] = false
    for x = 0, w - 1, 2 do if opaque(d, x, y) then rowsFilled[y] = true; break end end
  end
  local boxes = {}
  for _, band in ipairs(spans(rowsFilled, h)) do
    local filled = {}
    for x = 0, w - 1 do
      filled[x] = false
      for y = band[1], band[2], 2 do if opaque(d, x, y) then filled[x] = true; break end end
    end
    for _, r in ipairs(spans(filled, w)) do boxes[#boxes + 1] = { r[1], r[2], band[1], band[2] } end
  end
  if #boxes ~= #names then for _, b in ipairs(boxes) do print(b[1], b[2], b[3], b[4]) end; print(("구간 %d개, 이름 %d개: 다르다. 멈춤"):format(#boxes, #names)); love.event.quit(1); return end
  for k, b in ipairs(boxes) do
    local x0, x1, y0, y1 = b[1], b[2], b[4], b[3]
    for y = b[3], b[4] do for x = x0, x1 do if opaque(d, x, y) then if y < y0 then y0 = y end; if y > y1 then y1 = y end end end end
    local o = love.image.newImageData(x1 - x0 + 13, y1 - y0 + 13)
    o:paste(d, 6, 6, x0, y0, x1 - x0 + 1, y1 - y0 + 1)
    local f = assert(io.open(args[2] .. "/" .. names[k] .. ".png", "wb")); f:write(o:encode("png"):getString()); f:close()
    print(names[k], x1 - x0 + 1, y1 - y0 + 1)
  end
  love.event.quit()
end
