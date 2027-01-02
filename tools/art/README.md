# 그림 분리·측정 도구

AGENTS.md "그림 분리·연결 기준"을 지키려고 쓰는 도구다. Windows PowerShell에서 System.Drawing으로 실행한다(C# 5 문법만, `=>` 멤버 금지).

```powershell
Add-Type -Path tools/art/Splitter.cs -ReferencedAssemblies System.Drawing
Add-Type -Path tools/art/Sheet.cs -ReferencedAssemblies System.Drawing
```

- `Splitter.Report(path, alphaMin, dilate, minArea)`: 투명 합본에서 붙은 덩어리(캐릭터) 수와 넓이를 센다. 마리 수와 다르면 alphaMin·dilate를 바꿔 다시 잰다.
- `Splitter.Split(path, outDir, prefix, alphaMin, dilate, minArea, rows, maxSide)`: 덩어리를 행 우선(왼쪽 위부터)으로 잘라, 합본마다 같은 캔버스·가로 가운데·발끝 아래 맞춤·여백 6px로 저장한다.
- `Sheet.Bands(path)`: 시트 전체의 가로줄 투영으로 내용 있는 띠(실제 줄 위치)를 찾는다. 줄 간격이 칸 높이와 다른지 확인한다.
- `Sheet.Columns(path, y0, y1)`: 한 줄 안의 실제 칸 가로 위치를 찾는다.
- `Repack.Run(src, dst, bottoms, cols, cellW, cellH, above, below, baseY, shiftX, frames)`: 줄마다 실제 바닥선(bottoms)을 기준으로 잘라 정확한 칸에 바닥 y=baseY, 가로 shiftX로 다시 놓는다.
- `GoldBoardParts.Extract(source, output, x, y, w, h, glyph, circle)`: 복원한 금장 명식판의 카드·버튼·아이콘을 투명 PNG로 분리한다. `Overview(dir, output)`으로 전체 확인 그림을 만든다. 좌표는 `ui/myeongsik-gold/layout.json`, 재조립 예제는 `ArtConcepts/2026-12-23_명식판부품분리/재조립검토.ps1` 참고.

장면별 위아래 범위 측정은 AGENTS.md 기준 5의 숫자 비교에 쓴다(원본 시트와 ±2px).

## pixel_grid.py (Python)
GPT 픽셀아트 그림에서 실제 픽셀 간격(색이 바뀌는 자리의 주기)을 찾아 한 칸 = 1픽셀로 줄인다. 반투명 제거, 32색, 여백 6px.
- `python -I tools/art/pixel_grid.py 원본.png 결과.png [--block 21.2] [--colors 32]`
- `--clean`: 스내퍼 결과의 반투명만 없애고 여백을 맞춘다.
- `--size 40`: 격자가 고르지 않은 그림은 몸 긴 변을 40칸으로 바로 줄인다(희미한 번짐은 몸 크기에서 뺀다).

## split_sheet.py (Python)

격자 맞춘 시트(한 칸 = 1픽셀, 큰 그림 윗줄·작은 그림 아랫줄)를 낱장으로 나눈다. 이름 수와 그림 수가 다르면 저장하지 않고 멈춘다.

- `python -I tools/art/split_sheet.py 격자맞춤.png 저장폴더 이름1,이름2,...`

## prop_pixel.py (Python)
- 들판 장식을 진짜 픽셀로: 줄이고 → 20색 → 외톨이 점 지움 → 짙은 외곽선 한 칸. `python -I tools/art/prop_pixel.py 원본.png 결과.png --size 80 [--colors 20] [--no-line]` (크기는 몸 긴 변 칸)

## prop_variants.py (Python)

있는 섬 장식에서 크기(`-s`)·색이 다른 변형을 만들어 `assets/art/field/`에 넣는다(벚나무·단풍·눈 소나무 등). 저장소 루트에서 `python -I tools/art/prop_variants.py`.

## board_pixel.py (Python)

천명록 명식판 손그림 부품(`ui/myeongsik/`·`myeongsik-reference/`·`myeongsik-glyphs/`)을 한 칸 = 화면 2px(판 1px = .225칸)로 줄이고 반투명을 없애 색 수를 줄인 픽셀 부품을 `ui/myeongsik-pixel/`에 만든다. 알약·딱지·한자 크기는 `boardlayout.lua` L.pixel과 같게 둔다. **2026-12-31부터 안 쓴다**(명식판을 고화질 손그림으로 되돌림, 만든 부품은 `ArtConcepts/2026-12-29_명식판-픽셀풍/`). 저장소 루트에서 `python -I tools/art/board_pixel.py`.

## split_blobs.py (Python)

투명 합본에서 붙은 덩어리를 찾아 한 마리씩 자른다(scipy 없이). 덩어리 수가 이름 수와 다르면 저장하지 않고 멈춘다. 붙은 그림은 `--grow 0`.
- `python -I tools/art/split_blobs.py 합본.png 저장폴더 ox,tiger,... [--rows 2] [--grow 2]`

## tile_cut (LÖVE, 창 없음)
섬 땅 타일 합본(8칸×5줄) → 게임용 128×80(칸 16×16). 칸은 투영으로 찾고, 경계 32칸은 이어 붙도록 `compose.lua`가 다시 합성한다(무늬·띠 색은 Codex 그림에서).
`lovec tools/art/tile_cut <합본.png> <게임용.png> [Codex 칸 그대로.png]` (한글 경로는 영문 임시 경로로 복사해서)

## icon_sheet.py (Python, Pillow만)
투명 아이콘 합본을 칸 경계(`--xs`·`--ys`)로 잘라 긴 변 30칸 픽셀 아이콘으로: 번짐 제거 → 줄이기 → 색 수 → 외곽선.
- `python -I tools/art/icon_sheet.py 합본.png 저장폴더 이름1,이름2,... --xs 0,322,... --ys 0,320,... [--size 30] [--colors 24]`

## wall_dirs.py (Python, Pillow만)
가로 돌담 `field/town-wall.png`과 Codex 세로 벽 원본으로 대각선·세로 조각(d1·d2·d3·v)을 만든다. 2027-01-02에 나무 울타리로 바뀌어 지금 게임에서는 쓰지 않는다.
- `python -I tools/art/wall_dirs.py [확인용.png]` (저장소 루트에서)

## road_step.py (Python, Pillow·numpy)
계단 길의 경계 타일(2027-01-02 사용자 요청): 칸에 맞춘 반듯한 가장자리 + 살짝 둥근 모서리 + 풀잎 + 파인 흙벽. `assets/art/tiles/<섬>.png` 여섯 장의 2~3줄을 1줄의 민바닥·민길로 다시 그리고, 배꽃 마을용 `assets/art/ground/road-edge.png`을 만든다. 여러 번 돌려도 같다. `tile_fine.py` 뒤에는 꼭 다시 돌린다.
- `python tools/art/road_step.py` (저장소 루트에서)

## tiger_cub_walk.py (Python, Pillow·numpy)
호랑이 새끼의 걷기 여덟 장면을 서 있는 그림에서 만들어 `assets/art/motion/cubs/tiger.png`(걷기 8 + 공격 4)에 쓴다. 다리 길이·보폭·드는 높이는 맨 위 숫자.
- `python tools/art/tiger_cub_walk.py [확인용.png]` (저장소 루트에서)

## road_depth.py (Python, Pillow·numpy. 2027-01-02부터 안 씀 → road_step.py)
섬 땅 타일(`assets/art/tiles/<섬>.png`)의 바닥↔길 경계 16칸에 살짝 파인 입체감(위·왼쪽 흙벽과 그늘, 땅 가장자리 밝은 선)을 입힌다. 가장자리 모양은 그대로. 두 번 입히지 않게 늘 원본(`ArtConcepts/2027-01-01_길픽셀입체/원본타일-<섬>.png`)에서 만든다.
- `python tools/art/road_depth.py 원본타일-wood.png PaljakiwiLove/assets/art/tiles/wood.png`

## fine_land.py (Python, Pillow·numpy)
Codex 원본(`ArtConcepts/2027-01-01_중세배꽃마을/`·`2027-01-01_수섬연못통나무/`)에서 배꽃 마을 건물·소품(`assets/art/town/`)과 땅(`assets/art/ground/`: 풀밭·돌길·광장·연못·통나무)을 만든다. 그림 1px = 화면 1px.
- `python tools/art/fine_land.py` (저장소 루트에서)

## mid_pixel.py (Python, Pillow·numpy)
배꽃 마을·땅·바위의 1px 그림(`ArtConcepts/2027-01-01_중간픽셀/원본-1px/`)을 한 칸 2px 그림(땅 색 12, 건물 색 24, 바위 색 18, 짙은 외곽선)으로 줄여 `assets/art/{town,ground,rocks}/`에 둔다. `fine_land.py`·`rocks.py`로 새로 만들었으면 결과를 원본-1px로 옮긴 뒤 돌린다.
- `python tools/art/mid_pixel.py` (저장소 루트에서)

## tile_fine.py (Python, Pillow·numpy)
16칸짜리 섬 땅 타일(`ArtConcepts/2027-01-02_맵픽셀줄이기/원본타일-16칸/`)을 32칸(한 칸 2px)으로 다듬어 `assets/art/tiles/`에 둔다. `road_depth.py`로 타일을 새로 만들었으면 그 결과를 원본타일-16칸에 옮긴 뒤 돌린다. 그다음 `road_step.py`를 돌린다(길 경계).
- `python tools/art/tile_fine.py` (저장소 루트에서)

## den_art.py (Python, Pillow·numpy)
Codex 시트(`ArtConcepts/2027-01-02_동물굴과연못/원본/`)에서 열두 동물 굴의 그림(`assets/art/den/<동물>/`)과 자리표(`src/view/dendata.lua`), 수 섬의 연못 물과 연꽃(`ground/pond.png`의 원본, `field/water-lotus1~5.png`)을 만든다. 안쪽 바닥은 코드로 만든 울퉁불퉁한 동굴 바위(벽과 같은 색, 2027-01-02 사용자 결정, `ground`·표 `CAVE`). 바닥만 다시 만들 때는 `python tools/art/den_art.py 바닥`.
- `python tools/art/den_art.py` (굴) · `python tools/art/den_art.py 연못` 뒤 `mid_pixel.py` (연못)

## level_up.py (Python, Pillow·numpy)
VfxSmith "Level up" 시트(`ArtConcepts/2027-01-01_레벨업이펙트/`)에서 사람 모양 잔상을 지우고 빈 끝 장면을 잘라 `assets/art/fx/level-up.png`를 만든다.
- `python tools/art/level_up.py` (저장소 루트에서)

## ui_parts.py (Python, Pillow)
전에 쓰던 픽셀 창 조각(2027-01-01부터 안 씀, `ArtConcepts/2027-01-01_두루마리창과사주/전의창조각/`)과 운세 창 그림(`assets/art/ui/fate/`)을 만든다.
- `python tools/art/ui_parts.py` (저장소 루트에서)

## rocks.py · week_icon.py (Python, Pillow·numpy)
- `python tools/art/rocks.py [확인용.png]`: 바위 깨기 원본 두 장을 덩어리별로 잘라 `assets/art/rocks/1~12.png`로.
- `python tools/art/week_icon.py`: `icon_sheet.py`로 줄인 던전 아이콘(`icons/week.png`)의 해·달 장식과 보석을 또렷하게 다시 찍는다.

## cut_sheet.py · zodiac_sheet.py (Python, Pillow·numpy·opencv)
동물 디자인 시안용. `cut_sheet.py`는 한지 바탕(또는 `--green` 초록 바탕) 시안에서 동물을 한 마리씩 떼어 투명 PNG로 만들고(바닥 그림자도 지움, `확인-*.png`로 눈으로 본다), `zodiac_sheet.py`는 그 48장을 한 장에 모아 컨셉 이름을 단다.
- `python tools/art/cut_sheet.py 시트.png 결과폴더 쥐1 쥐2 쥐3 쥐4` (저장하지 않을 마리는 `-`, 바탕과 비슷한 색이 깎이면 `--tight`)
- 초록 바탕은 `--green`, 초록 동물은 자홍 바탕에 그려 `--magenta`.
- `python tools/art/paper_gap.py 그림.png [x,y ...]`: 한지 시안에서 뗀 그림의 다리·꼬리 사이에 남은 종이색을 지운다.
- `python tools/art/line_even.py 분리폴더 최종폴더`: 바깥 외곽선 굵기를 모두 같게 맞추고 떠다니는 조각을 뺀다(기준은 사용자의 소·호랑이).
- `python tools/art/snake_cub_dark.py 원본 결과 [밝기]`: 뱀 새끼의 주홍 피부만 어둡게 한다(쓴 값 .88. 원래 색은 `분리/뱀1-밝은색.png`).
- `python tools/art/monkey_gold.py 원본 결과`: 원숭이 성체·왕의 주황 갈색 털을 새끼와 같은 밝은 금색으로 바꾼다(왕의 원래 색은 `분리/원숭이3-주황갈색.png`).
- `zodiac_sheet.py`의 `GROW`(동물 하나만 살짝 크게)·`SHOW`(한 장 그림에서만)·`NATURAL`(새끼를 네모에 가깝게 늘리지 않음)로 크기를 조절한다.
- `python tools/art/style_check.py 최종폴더 [동물 ...]`: 외곽선 굵기·색·가로세로 비율을 잰다. 3:4를 넘으면 ★. "잔무늬"(안쪽 선의 빽빽함, 31 넘으면 ☆)와 "얼룩"(색면의 흔들림)이 다른 동물보다 튀면 그림체가 다른 것이다.
- `python tools/art/pig_cub_navy.py 원본.png 결과.png`: 돼지 새끼의 분홍 살색만 성체·왕의 남색으로 바꾼다.
- `python tools/art/zodiac_sheet.py 최종폴더 결과.png`
- `python tools/art/snake_spirit_black.py 원본.png 결과.png`: 뱀 영수의 흰 피부만 검게 바꾼다.

## menu_icons.py · moon_drop.py (Python, Pillow·numpy·opencv)
- `python tools/art/menu_icons.py`: 보관해 둔 원본에서 전장 메뉴 아이콘 11개와 머리판 다이아를 긴 변 50칸(한 칸 1px)으로 → `assets/art/menu/`.
- `python tools/art/moon_drop.py`: 쥐 영수가 던지는 달 물방울(대장·소환 동물 두 크기) → `assets/art/fx/moondrop.png`.

## zodiac_pixel.py (Python, Pillow·numpy·opencv)
`최종/`의 12동물 그림을 게임용 픽셀로 줄인다. 칸마다 가장 많은 색을 고르고 짙은 외곽선을 살리며, 성체·왕·영수는 몸 면적(1685·3094·3274칸), 새끼는 가로·세로 길이(√(가로×세로) 34칸)를 맞춘다.
- `python tools/art/zodiac_pixel.py ArtConcepts/2027-01-01_12동물새디자인/최종 PaljakiwiLove/assets/art [닭4 용4 …]` (저장소 루트에서, 이름을 적으면 그 그림만)

## motion_sheet.py (Python, Pillow·numpy·opencv)
Codex가 그린 걷기·공격 동작 시트(`ArtConcepts/2027-01-02_걷기공격동작/원본/`, 가로 4 × 세로 2칸, 초록·자홍 배경)를 게임용 여덟 장면 띠로 바꾼다. 몸 크기·색표는 게임의 서 있는 그림에 맞추고, 장면마다 몸통 가운데와 발끝(떠 있는 영수 `FLY`는 몸통 높이)을 맞춘다. 몸이 여덟 개가 아니면 멈춘다. 오른쪽을 보는 장면은 `MIRROR`에 적어 뒤집는다.
- `python tools/art/motion_sheet.py [닭4 용4 …]` (저장소 루트에서, 이름을 적으면 그 그림만)

## portraits.py (Python, Pillow·numpy·opencv)
십이지 창 초상화. 줄이기 전의 큰 원본(12동물 `최종/` 48장, 신수 넷 손그림)에서 화질 좋은 초상화를 만들어 `assets/art/ui/portraits.png` 한 장과 `src/view/portraitdata.lua`(자리표)로 저장한다. 등급마다 크기가 다르고(`SIZE`: 새끼 44 · 성체 60 · 왕 76 · 영수 100), 픽셀 느낌은 `MIX`(0 = 매끈, 1 = 픽셀)로 조절한다. 동물 그림(`최종/`)을 바꾸면 `zodiac_pixel.py`와 함께 다시 돌린다.
- `python tools/art/portraits.py` (저장소 루트에서)

## vfx_sheet.py (Python, Pillow·numpy·opencv)
받은 공격 이펙트 26개(`ArtConcepts/2027-01-02_공격이펙트/원본/`)를 게임 그림체로 바꿔 `assets/art/fx/vfx-1.png`와 `src/view/vfxdata.lua`를 만든다. 어디에 쓰는지는 `docs/EFFECTS.md`.
- `python tools/art/vfx_sheet.py` (저장소 루트에서)

## hanja_brush.py (Python, Pillow)
오행 한자 다섯(木火土金水)을 명식판과 같은 붓글씨 글꼴(kai-board, OFL)로 세 크기(30·24·48칸) 그려 `assets/art/ui/hanja.png`로 저장한다. 색은 `src/view/hanja.lua`가 입힌다.
- `python tools/art/hanja_brush.py` (저장소 루트에서)

## town_hanok.py (Python, Pillow·numpy)
배꽃 마을의 주막·대장간·의뢰소·초가집·우물(`assets/art/town/`)과 흙(`ground/dirt.png`)을 전에 받은 Codex 원본에서 만든다. 큰 집 둘레의 풀은 게임 풀밭 색으로 물들인다. `mid_pixel.py`는 이제 게임에 남아 있는 그림만 다시 만든다.
- `python tools/art/town_hanok.py` (저장소 루트에서)

## town_life.py (Python, Pillow·numpy·opencv)
배꽃 마을의 새 건물 여섯·살림살이 여덟을 Codex 합본 둘(`ArtConcepts/2027-01-02_배꽃마을울타리와포탈/원본/`)에서 잘라 한 칸 2px로 만들고, 나무 울타리의 말뚝·가로대(`town/post.png`·`rail.png`)를 그린다.
- `python tools/art/town_life.py` (저장소 루트에서)

## gate_sheet.py (Python, Pillow·numpy·opencv)
걸어서 건너가는 포탈: VfxSmith `portal`(MIT)의 열두 장면을 1.4배 칸으로 키워 `assets/art/fx/gate.png`로 모으고, 마지막 칸에 꺼진 모습(회색 + 쇠사슬 + 자물쇠)을 그린다.
- `python tools/art/gate_sheet.py` (저장소 루트에서)
