-- 저장 글 만들기·읽기. 순수 Lua. 한 줄에 "이름=값"이라 항목이 늘어도 이전 저장을 이어 쓸 수 있다(없는 항목은 기본값).
local Save = {}
Save.VERSION = 1

local numbers = { "animal", "level", "exp", "gold", "pouch", "luck", "era", "pending", "x", "y", "spill", "spillX", "spillY" }
local defaults = { level = 1, era = 1 }
local lists = { pillars = { 4, 0 }, hand = { 4, -1 }, charms = { 5, 0 }, equip = { 5, 0 }, beaten = { 4, 0 }, eaten = { 12, 0 }, fortunes = { 6, 0 } }

function Save.encode(g, now)
  local out = { "version=" .. Save.VERSION, "time=" .. ("%d"):format(now) }
  for _, k in ipairs(numbers) do out[#out + 1] = k .. "=" .. ("%.17g"):format(g[k]) end
  for k in pairs(lists) do out[#out + 1] = k .. "=" .. table.concat(g[k], ",") end
  return table.concat(out, "\n") .. "\n"
end

-- 저장 글 → 상태 표와 저장 시각. 깨진 저장이면 nil
function Save.decode(text)
  local raw = {}
  for k, v in text:gmatch("(%w+)=([^\r\n]*)") do raw[k] = v end
  if not tonumber(raw.version) or not tonumber(raw.animal) then return nil end
  local g = {}
  for _, k in ipairs(numbers) do g[k] = tonumber(raw[k]) or defaults[k] or 0 end
  if g.animal < 0 or g.animal > 11 or g.level < 1 or g.era < 1 then return nil end
  for k, rule in pairs(lists) do
    local list = {}
    for v in (raw[k] or ""):gmatch("[^,]+") do list[#list + 1] = tonumber(v) end
    for i = 1, rule[1] do list[i] = list[i] or rule[2] end
    g[k] = list
  end
  return g, tonumber(raw.time) or 0
end

return Save
