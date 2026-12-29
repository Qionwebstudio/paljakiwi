# 작업 요청: 명식판을 천명록 Unity 최신판과 똑같이 (세로 화면 가운데)

> 2026-12-29 천명록 쪽 Claude가 썼다. 천명록 Unity `Sanctuary.cs`의 `DrawBoard`·`TileFace`·`AnimatedTile`·`Reroll`과
> `Resources/BoardTuning.json`·`Art/ui/myeongsik/layout.json`을 읽고 값을 옮겼다. 천명록 저장소는 열지 않아도 된다.

## 할 일 한 줄
`PaljakiwiLove/src/view/board.lua`의 명식판을 **천명록 Unity 최신 명식판과 똑같은 모양·크기·자리·글자·연출**로 다시 만든다.
화면은 세로 720×1280, 명식판은 화면 가운데. **게임 규칙(비용·무료 횟수·리롤 후보·음양 전환 다이아 1)은 팔자키우기 것을 그대로 쓴다.** 바꾸는 것은 화면과 연출뿐이다.

## 시작 전
1. `git pull` → `AGENTS.md`·`HANDOFF.md`·`docs/MYEONGSIK.md`를 읽는다.
2. 이 파일과 함께 올라온 것(새로 만들 필요 없음):
   - `PaljakiwiLove/src/view/boardlayout.lua`: 천명록 배치표·손질값·색·연출 상수를 옮긴 데이터 표. **숫자는 여기서 읽고 board.lua에 다시 적지 않는다.**
   - `PaljakiwiLove/assets/fonts/jua-board.ttf`: 천명록 글꼴(주아 + Noto 합본)을 한글 2,350자·기호만 남겨 1.3MB로 줄인 것. 딱지·비용 칸 글자에 쓴다. OFL 원문 `jua-board-OFL-*.txt`.
   - 그림은 이미 모두 천명록 최신본과 같다(바이트 비교 확인): `assets/art/ui/myeongsik/`, `myeongsik-reference/`, `myeongsik-glyphs/`, `myeongsik-hangul/`.
3. 사용자 결정: 이 명식판은 천명록 디자인을 그대로 쓴다. 손그림이라 AGENTS.md의 "픽셀 UI·nearest" 규칙에서 빼고 `linear` 필터로 그린다(지금 board.lua와 같다). 이 예외를 AGENTS.md "UI 모양"과 `docs/MYEONGSIK.md`에 한 줄 적는다.

## 좌표 정하기
- 모든 값은 판 그림 픽셀(board.png 1584×801)이다. 화면 = `OX + x*S`, `OY + y*S`.
- `S = 0.45`, `OX = floor(360 - 1584*S/2)`.
- 판(801)과 그 밑 리롤 비용 줄(틈 25 + 높이 203)을 한 덩어리(1029)로 보고 화면 세로 가운데에 둔다: `OY = floor(640 - 1029*S/2)`.
- 지금 판 위에 있는 "명식" 제목은 뺀다(천명록에는 없다). 지금 판 밑 "명식 효과" 칸(오행 글자 수·합충·배율)은 팔자키우기 정보라 남기고 리롤 비용 줄 밑으로 내린다.
- 판 밖을 누르면 닫는 동작은 그대로 둔다.

## 그리는 순서와 자리 (L = boardlayout.lua, t = L.tune, p = L.pillars[i])
판 그림 `ui/myeongsik/board`를 `(0,0,1584,801)`에 깐다. 그다음 기둥 i = 1..4마다:

### 1) 음양 알약 (기둥 맨 위)
- 자리: `x,w = p.pill[1], p.pill[3]`, `y = t.pillTop`, `h = p.pill[4]`. 그다음 `t.pill`을 적용한다(가운데 기준 scale배 + x·y 옮김). 결과는 `(249, 99, 166, 55)`처럼 나온다.
- 그림: 양이면 `myeongsik-reference/pill-yang`, 음이면 `pill-yin`. 사각형에 꽉 채워 늘린다.
- 글자 '양'/'음'은 글자 그림 `myeongsik-hangul/yang`·`yin`을 쓴다. 글자 칸 폭은 `w*.36`, 가운데 x는 `cx + (양 -.32 / 음 +.32)*w/2`, 칸의 y·높이는 `(pill.y - 1, pill.h)`. 여기에 `t.pillWord`의 x·y를 더하고 크기는 `t.pillWord.size`, 색은 `L.color.letter`.
- 태극 `myeongsik/icon-taegeuk`: 한 변 `pill.h*.74*t.pillMark.scale`, 가운데 x는 `cx + (양 +.36 / 음 -.36)*w/2`, 가운데 y는 `cy`. 비율을 지켜 맞춘다. 그래서 양은 "양 ☯", 음은 "☯ 음"이 된다.
- 누르면 `R.flip`(팔자키우기 규칙: 다이아 1). 못 누르는 상태면 흐리게 그린다. 누르는 동안 금테(`L.color.gold`)를 두른다(마우스 올리기 대신).

### 2) 천간 칸 · 지지 칸 (알약 밑 ~ 기둥 리롤 위를 채움)
```
start = t.pillTop + p.pill[4] + t.pillToTile                       -- 168
end   = t.buttonTop - t.badgeToButton - p.tier[4] + t.tierOverlap   -- 640
total = end - start - t.tileGap
hTop  = floor(total * 178 / (178 + 188) + .5)                       -- 천간 228, 지지 240
천간 칸 = (p.top[1],    start,               p.top[3],    hTop)
지지 칸 = (p.bottom[1], start + hTop + t.tileGap, p.bottom[3], total - hTop)
```
- 바탕: `myeongsik-reference/tile-<오행>-<양|음>`(wood fire earth metal water). 칸에 꽉 채워 늘린다. 양·음은 그 글자 번호의 짝·홀로 정한다(천간·지지 모두 짝수가 양).
- 칸 안 글자와 동물은 원본 칸(`p.top`·`p.bottom`) 기준 자리(`p.stemText` 등)를 늘어난 칸으로 옮긴다(TileSlot 규칙):
  ```
  sx   = 칸.w / 원본.w          -- 보통 1. 뒤집기 연출 때 줄어든다
  down = (칸.h - 원본.h) / 2
  자리 = (칸.x + (slot.x - 원본.x)*sx, 칸.y + down + (slot.y - 원본.y), slot.w*sx, slot.h)
  ```
  글자는 그 자리에서 `item.x*sx, item.y`만큼 옮긴다. 동물은 가운데 기준으로 `item.scale`배 하고 같은 양만큼 옮긴다.
- **글자는 글꼴이 아니라 글자 그림**으로 그린다(256px 캔버스, 글자 본체 약 204px). 그릴 크기 `side = size * 256/204`(판 픽셀)인 정사각형을 자리 가운데에 두고 그림을 비율대로 맞춘다. 색은 `L.color.ink[오행+1]`을 곱한다.
  - 천간 칸: 한자 `myeongsik-glyphs/stem-NN`(`p.stemText`, `t.stemHanja`), 이름 `myeongsik-hangul/stem-NN`(`p.stemNameText`, `t.stemName`).
  - 지지 칸: 한자 `myeongsik-glyphs/branch-NN`(`p.branchText`, `t.branchHanja`), 지지 이름 `myeongsik-hangul/branch-NN`(`p.nameText`, `t.branchName`, "자·축…"만 쓰고 동물 이름은 쓰지 않는다), 동물 `myeongsik/animal-<rat|ox|tiger|rabbit|dragon|snake|horse|goat|monkey|rooster|dog|pig>`(`p.animal`, `t.animal`, 비율 유지).
  - 두 칸 모두 오른쪽 위 오행 표식 `myeongsik-glyphs/element-<0..4>`(천간 `p.elementTopText`, 지지 `p.elementBottomText`, `t.elementMark`).
  - NN은 두 자리 번호(00~09, 00~11).
- 칸을 누르면 그 칸 하나만 리롤한다(천명록 규칙). 이웃 칸과 겹치지 않게 칸을 사방 6px 줄인 곳만 누르게 한다. **rules.lua에 `R.rerollCell(g, i, row)`를 더한다**: `payRoll` 뒤 `g.hand[i] = R.changeCell(g.hand[i], row, g.draw)`, `R.refresh(g)`. 같은 음양 안에서 다른 글자로 바뀐다. tests에 시험을 하나 넣는다.

### 3) 공명 빛 · 딱지 (그 기둥 칸이 연출 중이면 모두 그리지 않는다)
- 공명(천간·지지 오행이 같음) 기둥은 두 칸 모두 `myeongsik-reference/tile-glow`를 칸보다 사방 `L.glowPad`(2) 크게 그린다. 누르고 있는 칸도 그 칸만 같은 빛을 그린다.
- **공명 딱지**: `(p.resonance[1], mid - 49/2, 152, 49)`, `mid = (천간 칸 아래 끝 + 지지 칸 위 끝)/2`. 그다음 `t.resonance` 적용(scale 1.1). 바탕 `myeongsik-reference/badge-resonance`, 글자 "✦ 공명", 크기 `t.resonance.size`, 색 `L.color.resonance`.
- **등급 딱지**: 공명한 기둥 중 같은 지지가 n(≥2)개면 지지 칸 아래에 "×n 등급"을 단다. n=2 성체, 3 왕, 4 영수(색 `tierAdult`·`tierKing`·`tierSpirit`). 자리 `(p.tier[1], 지지 칸 아래 끝 - t.tierOverlap, 175, 49)`에 `t.tier` 적용. 바탕 `myeongsik-reference/badge-tier`에 등급 색을 곱한다. 글자는 등급 색으로, "×n"과 등급 이름을 따로 재서 그 사이를 글자 크기의 0.34배 띄우고 묶음 전체를 딱지 가운데에 둔다. 셈은 `G.resonanceCounts(hand)`를 쓴다. (글자 뜻은 천명록 그대로다. 팔자키우기 뜻으로 바꾸려면 사용자에게 먼저 묻는다.)
- **삼합·방합**: 팔자키우기 `g.bonus.combo`가 서고 그 세 기둥 중 공명이 하나 이상이면, 세 기둥의 지지 칸에 빛(사방 `glowPad*1.6`)을 `L.color.divine`으로 숨 쉬듯 그린다(투명도 `.65 + .35*sin(시간*3.2)`). 가운데 기둥의 등급 딱지 자리에 같은 딱지(청록)로 조합 이름을 단다. 등급 딱지가 이미 있으면 그 위로 `딱지 높이 + 4` 올린다.
- 딱지 글자(글꼴 `jua-board.ttf`)는 그림자를 먼저 그린다: `edge = max(2.2, size*.05)`만큼 아래로 `edge*1.9` 내려 `L.color.letterShadow`, 그 위에 본 글자. 굵게 겹쳐 그리지 않는다.

### 4) 단추 (`myeongsik/button-wood-square` 바탕, 비율을 지켜 맞춤)
- **기둥 리롤**(기둥마다): 크기 `L.right.stems`의 크기(109×74). 가운데 x는 지지 칸 가운데, 위 끝은 `t.buttonTop`(656). `t.columnButton` 적용. 아이콘은 `icon-swap`(64×64·scale)를 **90° 시계 방향으로 돌리되, 그림 위 절반과 아래 절반을 따로 그린다**: 돌리기 전 틀에서 위 반쪽은 `(gx + gw*.025, gy - 1.5*scale, gw*.95, gh/2)`, 아래 반쪽은 `(gx + gw*.025, cy + 1.5*scale, gw*.95, gh/2)`(Quad 두 개). 결과는 ↓↑ 모양이다. 누르면 `R.reroll(g, i)`.
- **오른쪽 세로 줄**: 가로 자리·크기는 `L.right`. 세로 가운데는 전체 = 알약 줄(`t.pillTop + 55/2`, 알약의 y 옮김 전 값), 천간 줄 = 천간 칸 가운데, 지지 줄 = 지지 칸 가운데. 그다음 각각 `t.rerollAll`(왼쪽 25·위 7, 1.1배)·`t.rerollStems`·`t.rerollBranches` 적용.
  - 전체: 아이콘 `icon-reroll`(62×62·scale) → `R.rerollAll`.
  - 천간 줄·지지 줄: 아이콘 `icon-swap`(64×64·scale, 돌리지 않음) → `R.rerollRow(g, 0|1)`.
- 리롤할 수 없으면(`R.canRoll` 거짓) 단추·칸을 흐리게 하고 누르지 못하게 한다. 누르는 동안 단추를 0.92배로 줄인다. 누르는 영역은 손가락 크기를 위해 그림보다 사방 12px(화면) 넓힌다. 이웃 단추와는 겹치지 않게 한다.

### 5) 리롤 비용 칸 (판 바로 밑, 천명록 모양)
- 판 밑 25 띄우고 높이 203 줄. 그 가운데에 칸 `532×165`(판 픽셀)를 둔다. 바탕 검정 투명도 .28, 모서리 38, 테 1px 놋쇠색 `(201,158,82)` 투명도 .35.
- 위쪽(칸 위에서 16, 높이 51)에 "리롤 비용"(크기 38, `L.color.muted`). 아래쪽(칸 위에서 66부터 칸 끝 -10까지) 값:
  - 무료가 남으면 "무료 n"(크기 63, `L.color.free`).
  - 다 쓰면 다이아 아이콘 + `R.ROLL_COST`(크기 63, 다이아가 모자라면 `L.color.warn`, 아니면 `L.color.paid`).
- 천명록 판 밑의 '돌리기/소환' 옻칠 단추와 '✓ 소환 완료' 어두워짐은 팔자키우기 명식판 창에 맞는 단계가 없어 옮기지 않는다(돌리기는 지금처럼 다른 화면에 있다). 사용자가 넣으라고 하면 `L.color.lacquer*` 값을 쓴다.

## 연출 (지금의 룰렛을 지우고 천명록 연출로)
칸 8개(기둥 4 × 행 2)마다 `{ 종류, 시작 시각, 옛 간지 }`를 둔다. 진행도 `p = (지금 - 시작)/시간`. `p < 0`이면 옛 칸을 그대로 그린다(연출 중으로 친다). `p ≥ 1`이면 끝. 시간은 `L.fx`: 밀기·올리기 .26초, 휘어 들어오기 .46초, 뒤집기 .38초. `e = 1 - (1-p)^3`.

| 무엇을 했나 | 연출 | 지연 |
|---|---|---|
| 칸 하나 누름 | **휘어 들어오기** 그 칸 | 0 |
| 천간 줄·지지 줄 | **밀기** 그 줄 네 칸 | 0 |
| 기둥 리롤 | **올리기** 그 기둥 두 칸 | 0 |
| 전체 리롤 | **휘어 들어오기** 여덟 칸, 오른쪽 기둥부터 | `(4 - i)*.06 + row*.03` (i = 1..4, row 0 = 천간) |
| 음양 알약 | **뒤집기** 그 기둥 두 칸 | 천간 0, 지지 .05 |

- 어떤 연출인지 알려면 main.lua의 `reroll`·`rerollRow`·`rerollAll`·`flip`(새 `rerollCell`) 처리에서 바꾸기 전 `hand`를 복사해 두고, 성공하면 `Board.startFx(종류, 기둥, 행, 옛 hand)`를 부른다. 지금 `B.update`의 "hand가 바뀌면 굴리기"는 지운다.
- **밀기**(행): 판 안에서만 보이게 자른다(scissor, 지금처럼 `transformPoint`로). 옛 칸은 `x - 1584*e`, 새 칸은 `x + 1584*(1-e)`. 새 칸 앞머리에 빛 띠 두 개: `(새x - 6, 폭 12)` 색 `(1,.95,.8, .55*(1-p))`, `(새x, 폭 40)` 색 `(1,.9,.6, .18*(1-p))`.
- **올리기**(기둥): 같은 방식을 세로로. 옛 칸 `y - 801*e`, 새 칸 `y + 801*(1-e)`. 빛 띠는 `(새y - 5, 높이 10)`과 `(새y, 높이 34)`.
- **휘어 들어오기**(반지름 R = 130, 최대 기울기 34°):
  - 옛 칸: `a = clamp(p/.7)`, `go = a*a`, `φ = go*π/2`. 옮김 `(-R + R*cos φ, -R*sin φ)`, 기울기 `-34°*go`, 투명도 `1 - go`. 왼쪽 위로 휘어 나간다.
  - 새 칸: `p ≥ .12`부터. `b = clamp((p - .12)/.88)`, `s = 1 - (1-b)^3`, `θ = π/2*(1 + s)`. 옮김 `(R + R*cos θ, -R*sin θ)`(오른쪽 위에서 출발해 제자리로), 기울기 `34°*(1 - s)`, 투명도 `clamp(b*3)`. `b > .8`이면 칸 테두리를 번쩍(색 `(1,.92,.7, (1-b)*5)`, 굵기 3, 모서리 9).
  - 기울기는 칸 가운데를 축으로 돌린다. LÖVE `rotate`도 양수가 시계 방향이라 숫자를 그대로 쓴다.
- **뒤집기**(음양): 칸 가운데 세로축으로 가로만 `sx = max(.02, |cos(p*π)|)`배. `p < .5`면 옛 칸, 아니면 새 칸을 그린다. 그 위에 검정 `.45*(1 - sx)`(모서리 9), 왼쪽 → 오른쪽으로 지나가는 흰 띠(폭 30, x = `lerp(-30, 칸폭 + 30, p)`, 투명도 `.22*sin(p*π)`).
- 효과음은 팔자키우기 것을 쓴다: 연출 시작에 `tick`, 칸이 자리에 박힐 때 `land`. 같은 프레임에는 한 번만 낸다.
- `B.busy()`는 연출 중인 칸이 있으면 참을 돌려준다(지금처럼).

## 성능·모바일
- 그림·글꼴(필요한 크기마다 `love.graphics.newFont`)·Quad는 `B.init`에서 한 번만 만든다. 매 프레임 표·문자열·클로저를 만들지 않는다("무료 n" 같은 글자는 `ui.memo`).
- 글꼴 크기는 `floor(size*S + .5)`(판 픽셀 × S). 쓰는 크기는 36·38·63 정도다.
- 누르는 대상은 모두 화면에서 40px 이상.

## 끝나면
1. `tools/love/run.ps1 --test` 통과(새 `R.rerollCell` 시험 포함).
2. `tools/love/run.ps1 --shot`으로 명식판 화면을 찍고 확인한다: 공명 두 기둥(빛·"✦ 공명"·"×2 성체"), 양·음 알약, ↓↑ 기둥 리롤, 오른쪽 세 단추, 리롤 비용 칸. 가능하면 연출 중 장면(휘어 들어오기 반쯤·뒤집기 반쯤)도 찍는다. 스크린샷은 `ArtConcepts/2026-12-29_명식판-천명록그대로/`에 한국어 이름으로 두고 INDEX.md에 한 줄.
3. `docs/MYEONGSIK.md`의 "명식판 창" 항목을 새 모양·연출로 고친다(룰렛 설명 삭제). 안 쓰게 된 그림은 지우지 말고 HANDOFF에 적는다.
4. HANDOFF 덮어쓰기 → 커밋 → push.
