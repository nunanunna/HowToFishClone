# Current Phase

Phase 4.5 — 최소 HUD (다음 작업)

# Current Goal

낚시 피드백을 화면에 올린다. 텐션은 게임 필의 핵심인데 현재 로그로만 존재해서
사람이 실제로 플레이할 수 없다. Phase 5(플로핑)보다 먼저 처리한다.

1. StarterGui에 GameUI ScreenGui + UIController
2. 텐션 바: Hooked일 때만 표시, 0~100, Safe(초록)/Warning(노랑)/Danger(빨강)
3. 입질 프롬프트: Biting일 때 화면 중앙에 짧게 `!`
4. 기본 HUD: 현재 상태 텍스트 (Cash/아이템은 Phase 8~9에서)
5. UI는 최소로. 스펙 §40 금지 요소(버튼 도배, 시뮬레이터 스타일) 피할 것

주의: 이 환경은 렌더링이 없어 UI를 눈으로 확인할 수 없다.
검증은 인스턴스 트리 + 속성값(Visible, Size.Scale, BackgroundColor3)으로 하고,
"실제 화면 확인"은 TESTS.md에 NOT TESTED로 정직하게 남길 것.

# 그 다음

Phase 5 — 착지 물고기 플로핑 물리 (FishDefinitions.Physics의 FlopPower/FlopInterval 사용,
Landed 물고기를 Unanchored로 전환하고 주기적 impulse, 속도 클램프로 서버 폭주 방지)

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증·푸시)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증·푸시)
- Phase 2 — Fishing Casting (2026-08-27 검증·푸시)
- Phase 3 — Fish AI (2026-08-27 검증·푸시)
- Phase 4 — Hook and Reel (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히 브리지 입력 후 서버 상태를 기다릴 것.
- 입력은 InputController만 사용. 낚시 입력은 상태별로 의미가 다르다
  (Idle=캐스트 / Biting·Floating=후킹 / Hooked=릴링).
- 세션 상태는 FishingService, 물고기 상태는 FishService가 각각 단일 진실.
  두 서비스는 핸들러 등록 + 공개 Notify API로만 연결한다 (순환 require 금지).
- 물고기는 Workspace.Fish 아래 Anchored 파트, 어트리뷰트 FishId/SpeciesId/State.
  Landed 물고기는 현재 지면에 고정 상태로 남는다 — Phase 5가 여기를 이어받는다.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
