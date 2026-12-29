# HANDOFF

- 날짜: 2026-12-29
- 작업한 도구: Claude (데스크톱)
- 한 일: 명식판 다시 그림. 줄인 그림이 글자·태극·단추에서 깨져서, 판 바탕·동물 칸만 남기고 칸·알약·태극(분명한 원)·딱지·나무 단추·아이콘·비용 칸·확정은 `src/view/pixelkit.lua`가 코드로 칠한다. 한자는 Galmuri11 2배, 독음·딱지 Galmuri11, 비용·확정 Neo둥근모를 모두 정수 칸에.
- 한 일(앞서): 전부 픽셀풍(10마리 새끼·성체·왕 Codex 연결, 영수 10·신수 5 임시 변환). 리롤 무료 2회 뒤 다이아 1, 음양 전환 무료, 확정 단추, 칸 하나 리롤, 신수·계절 조각 교환.
- 확인: 시험 450개 통과, `--shot` 픽셀 아닌 그림 0개. 화면 `ArtConcepts/2026-12-29_명식판-코드픽셀/`.
- 다음 할 일(Codex): 10마리 영수 합본(`docs/CODEX-십이지-아이콘.md` 4번째), 우편·상점·VIP 아이콘. 신수 픽셀 그림.
- 다음 할 일(Claude): 영수 합본이 오면 split_blobs → --area 3274로 바꾸기.
- 사용자 결정 기다림: 돌리기 값·성장 속도, 신수·계절 동물 레벨 효과·황룡 교환, 상점·우편·VIP 내용, 안 쓰는 그림(아래) 지우기.
- 알려진 문제: 안 쓰는 그림 `ui/myeongsik/`·`myeongsik-reference/`·`myeongsik-glyphs/`·`myeongsik-hangul/`·`myeongsik-gold/`·`four-pillars/`·`myeongsik-badges/`·`animals/`·`kings/` 시트 3장(약 20MB), `myeongsik-pixel/`의 칸·글자·단추 부품(이제 안 씀). 면적 ±1% 밖 몇 마리(최대 3%).
- 알려진 문제: `view.lua` 지역 변수가 200개 한계에 가까움. 노트북(AMD 22.20)은 스크린샷 불가.
