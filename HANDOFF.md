# HANDOFF

- 날짜: 2026-12-29
- 작업한 도구: Claude (데스크톱)
- 한 일: 전부 픽셀풍. 명식판은 부품을 한 칸 2px로 바꿔(`tools/art/board_pixel.py` → `ui/myeongsik-pixel/`) 작은 캔버스에 그려 2배, 글자는 Galmuri11·Neo둥근모. 리롤을 다 써도 판이 흐려지지 않고 "다이아 부족".
- 한 일: Codex 합본 3장(10마리 새끼·성체·왕)을 `tools/art/split_blobs.py`로 나눠 `pixel_grid.py --area`로 연결. 영수 10·신수 5는 손그림을 임시로 픽셀 변환.
- 한 일: 명식판 리롤은 무료 2회 뒤 다이아 1, 음양 전환 무료, 확정 단추(확정 없이 닫으면 되돌림), 칸 하나 리롤. 신수·계절 동물 조각 교환.
- 확인: 시험 450개 통과, `--shot` 픽셀 아닌 그림 0개. 화면 `ArtConcepts/2026-12-29_픽셀풍-임시변환/`·`2026-12-29_명식판-픽셀풍/`.
- 다음 할 일(Codex): 10마리 영수 합본(`docs/CODEX-십이지-아이콘.md` 4번째), 우편·상점·VIP 아이콘. 신수 픽셀 그림.
- 다음 할 일(Claude): 영수 합본이 오면 split_blobs → --area 3274로 바꾸기.
- 사용자 결정 기다림: 돌리기 값·성장 속도, 신수·계절 동물 레벨 효과·황룡 교환, 상점·우편·VIP 내용, 안 쓰는 그림(아래) 지우기.
- 알려진 문제: 안 쓰는 그림 `ui/myeongsik/`·`myeongsik-reference/`·`myeongsik-glyphs/`·`myeongsik-hangul/`·`myeongsik-gold/`·`four-pillars/`·`myeongsik-badges/`·`animals/`·`kings/` 시트 3장(약 20MB). 면적 ±1% 밖 몇 마리(최대 3%).
- 알려진 문제: `view.lua` 지역 변수가 200개 한계에 가까움. 노트북(AMD 22.20)은 스크린샷 불가.
