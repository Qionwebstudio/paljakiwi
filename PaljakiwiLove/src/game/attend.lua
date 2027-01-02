-- 7일 출석(2027-01-02 사용자 결정): 게임에 들어온 날마다 선물 하나, 일곱째 날은 용 영수. 순수 Lua. 날짜는 main.lua(clock)가 그 지역 날짜 번호로 넘긴다.
-- 며칠 쉬어도 처음으로 돌아가지 않는다(들어온 날만 센다). 일곱 날을 다 받으면 끝나는 한 번짜리 잔치다.
-- g.attendDay 마지막으로 센 날짜 번호 · g.attendN 들어온 날 수(0~7) · g.attendGot 받은 날 수(차례대로 받는다)
local A = {}
A.DAYS = 7
A.ANIMAL, A.TIER = 4, 4                            -- 일곱째 날: 용 영수(辰)
A.GIFT = { { "luck", 3 }, { "scrolls", 3 }, { "stones", 3 }, { "swift", 3 }, { "luck", 5 }, { "incense", 3 }, { "animal", 2 } }      -- 임시 수치. animal의 수 = 조각(얻는 데 드는 만큼)

function A.init(g) g.attendDay, g.attendN, g.attendGot = g.attendDay or 0, g.attendN or 0, g.attendGot or 0 end
function A.roll(g, day)                            -- 새 날이면 하루를 더 센다 → 더했으면 true
  if day <= g.attendDay then return false end      -- 기기 시계를 뒤로 돌려도 다시 세지 않는다
  g.attendDay = day
  if g.attendN >= A.DAYS then return false end
  g.attendN = g.attendN + 1
  return true
end
function A.can(g) return g.attendGot < g.attendN end      -- 받을 선물이 있는가
function A.claim(g)                                -- 다음 날 몫 하나를 받는다 → 날 번호, 종류, 수. 동물 조각을 넣는 일은 rules.lua(R.claimAttend)가 한다
  if not A.can(g) then return nil end
  g.attendGot = g.attendGot + 1
  local gift = A.GIFT[g.attendGot]
  if gift[1] ~= "animal" then g[gift[1]] = (g[gift[1]] or 0) + gift[2] end
  return g.attendGot, gift[1], gift[2]
end
return A
