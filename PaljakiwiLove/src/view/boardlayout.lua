-- 명식판 배치값: 천명록 Unity 최신 명식판(2026-12-29 기준)을 그대로 옮긴 데이터. 순수 Lua 표(그리기 없음).
-- 출처: 천명록 Assets/Resources/Art/ui/myeongsik/layout.json(판 원본 좌표) + Assets/Resources/BoardTuning.json(사용자 손질값).
-- 단위는 모두 판 그림(board.png 1584×801) 픽셀. 화면에 그릴 때 판 배율(S)을 곱한다.
-- 사각형은 { x, y, w, h }(왼쪽 위 원점).
local L = {}

L.board = { w = 1584, h = 801 }

-- 기둥 4개(연·월·일·시, 왼쪽부터). top = 천간 칸, bottom = 지지 칸의 '원본' 자리(가로 자리·폭은 그대로 쓰고,
-- 세로는 아래 tune 값으로 다시 잡는다). 글자·동물 자리는 원본 칸 기준이며 TileSlot 규칙으로 늘어난 칸에 옮긴다.
L.pillars = {
  { pill = { 249, 160, 166, 55 }, top = { 187, 220, 281, 178 }, bottom = { 187, 421, 281, 188 },
    resonance = { 255, 380, 152, 49 }, tier = { 245, 604, 175, 49 }, button = { 249, 666, 170, 63 },
    stemText = { 222, 233, 137, 104 }, stemNameText = { 234, 330, 110, 45 },
    branchText = { 211, 432, 129, 107 }, nameText = { 216, 538, 134, 47 }, animal = { 343, 480, 104, 110 },
    elementTopText = { 407, 235, 40, 42 }, elementBottomText = { 407, 436, 40, 42 } },
  { pill = { 526, 160, 167, 55 }, top = { 468, 220, 281, 178 }, bottom = { 468, 421, 281, 188 },
    resonance = { 536, 380, 152, 49 }, tier = { 526, 604, 175, 49 }, button = { 526, 666, 170, 63 },
    stemText = { 503, 233, 137, 104 }, stemNameText = { 515, 330, 110, 45 },
    branchText = { 492, 432, 129, 107 }, nameText = { 497, 538, 134, 47 }, animal = { 624, 480, 104, 110 },
    elementTopText = { 688, 235, 40, 42 }, elementBottomText = { 688, 436, 40, 42 } },
  { pill = { 803, 160, 167, 55 }, top = { 746, 220, 281, 178 }, bottom = { 746, 421, 281, 188 },
    resonance = { 814, 380, 152, 49 }, tier = { 804, 604, 175, 49 }, button = { 803, 666, 170, 63 },
    stemText = { 781, 233, 137, 104 }, stemNameText = { 793, 330, 110, 45 },
    branchText = { 770, 432, 129, 107 }, nameText = { 775, 538, 134, 47 }, animal = { 902, 480, 104, 110 },
    elementTopText = { 966, 235, 40, 42 }, elementBottomText = { 966, 436, 40, 42 } },
  { pill = { 1082, 160, 166, 55 }, top = { 1023, 220, 281, 178 }, bottom = { 1023, 421, 281, 188 },
    resonance = { 1091, 380, 152, 49 }, tier = { 1081, 604, 175, 49 }, button = { 1080, 666, 170, 63 },
    stemText = { 1058, 233, 137, 104 }, stemNameText = { 1070, 330, 110, 45 },
    branchText = { 1047, 432, 129, 107 }, nameText = { 1052, 538, 134, 47 }, animal = { 1179, 480, 104, 110 },
    elementTopText = { 1243, 235, 40, 42 }, elementBottomText = { 1243, 436, 40, 42 } },
}

-- 오른쪽 세로 단추 줄(전체 · 천간 줄 · 지지 줄). 크기만 쓰고 세로 가운데는 코드가 다시 잡는다.
L.right = { all = { 1314, 202, 109, 74 }, stems = { 1314, 302, 109, 74 }, branches = { 1314, 452, 109, 74 } }
-- 단추 안 아이콘 크기(가운데 맞춤). reroll = icon-reroll, swap = icon-swap
L.icon = { reroll = { 62, 62 }, swap = { 64, 64 } }
L.glowPad = 2                                       -- 공명 빛 테두리(tile-glow)가 칸 밖으로 나가는 양

-- BoardTuning.json(사용자 손질값). x·y = 옮김, size = 글자 크기, scale = 가운데 기준 배율
L.tune = {
  pillTop = 113, pillToTile = 0, tileGap = 4, tierOverlap = 35, badgeToButton = 2, buttonTop = 656,
  stemHanja = { x = 32, y = 3, size = 118 },
  stemName = { x = 34, y = 24, size = 38 },
  branchHanja = { x = 0, y = 3, size = 118 },
  branchName = { x = -7, y = 14, size = 38 },
  animal = { x = -3, y = 0, scale = 1.2 },
  elementMark = { x = 0, y = -14, size = 35 },
  pill = { x = 0, y = -14, scale = 1 },
  pillWord = { x = 0, y = 2, size = 40 },
  pillMark = { x = 0, y = 0, scale = 1.2 },
  resonance = { x = 0, y = 0, size = 36, scale = 1.1 },
  tier = { x = 0, y = 3, size = 36, scale = 1.1 },
  columnButton = { x = 0, y = 0, scale = 1 },
  rerollAll = { x = -25, y = -7, scale = 1.1 },
  rerollStems = { x = 0, y = 0, scale = 1 },
  rerollBranches = { x = 0, y = 0, scale = 1 },
}

-- 픽셀풍 손질(2026-12-29): 픽셀 글꼴은 12칸(화면 24px)보다 작게 못 쓰므로 한자를 조금 줄이고 알약·딱지를 키운다.
-- 그림 크기는 tools/art/board_pixel.py가 같은 값으로 만든다(바꾸면 둘 다 고친다)
L.pixel = {
  stemHanja = { x = 32, y = -6, size = 100 }, branchHanja = { x = 0, y = -4, size = 100 },
  stemName = { x = 34, y = 26 }, branchName = { x = -7, y = 18 },
  pillScale = 1.3, badgeScale = 1.3,
}

-- 확정 단추(팔자키우기, 2026-12-29 사용자 요청): 판 밑 리롤 비용 칸 오른쪽. 옻칠 단추 색을 쓴다
L.confirm = { rect = { 1096, 857, 300, 140 }, radius = 34, edge = 5, depth = 10, size = 63 }

-- 색(0~1). 천명록 Sanctuary.cs 값 그대로
local function c(r, g, b, a) return { r / 255, g / 255, b / 255, (a or 255) / 255 } end
L.color = {
  -- 칸 글자(한자·한글·오행 표식)에 곱하는 오행 색: 목 화 토 금 수(토 회색·금 금색, AGENTS 규칙)
  ink = { c(194, 237, 192), c(246, 185, 182), c(200, 200, 208), c(255, 222, 123), c(178, 222, 250) },
  letter = c(255, 242, 214),                         -- 알약 '양'·'음' 글자, 딱지 기본 글자
  letterShadow = c(34, 25, 24, 128),                 -- 글자 아래 그림자
  resonance = c(255, 215, 119),                      -- '✦ 공명' 글자
  tierAdult = c(180, 235, 83),                       -- '×2 성체' 딱지 색(바탕 그림에도 곱함)
  divine = c(120, 220, 200),                         -- 삼합·방합(신수) 빛·딱지 청록
  gold = c(234, 201, 130),
  warn = c(232, 110, 92),
  muted = c(150, 156, 152),
  free = c(142, 224, 122),                           -- 리롤 비용 '무료 n'
  paid = c(206, 160, 255),                           -- 리롤 비용 유료 값(천명록은 정수 보라)
  tierKing = { .25, .55, 1, 1 },                     -- '×3 왕' 딱지
  tierSpirit = { .70, .35, 1, 1 },                   -- '×4 영수' 딱지
  lacquer = c(168, 44, 32),                          -- 돌리기·소환 옻칠 단추 면
  lacquerEdge = c(58, 26, 14),                       -- 옻칠 단추 테
  lacquerOff = c(92, 72, 58),                        -- 누를 수 없을 때 면
  paper = c(243, 232, 206),                          -- 옻칠 단추 글자
}

-- 칸 연출 시간·모양(천명록 Sanctuary.cs TileFx)
L.fx = { swipe = .26, swap = .46, flip = .38, swapRadius = 130, swapTilt = 34 }

return L
