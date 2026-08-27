# Current Phase

Phase 5 — Landed fish physics (다음 작업)

# Current Goal

착지한 물고기가 물리적으로 퍼덕이게 만든다. 스펙이 "게임의 핵심 코미디 요소"라고 못박은 부분이다.

1. Landed 전이 시 물고기를 Unanchored로 전환 (CustomPhysicalProperties로 Mass 반영)
2. FishDefinitions.Physics의 FlopPower / FlopIntervalMin~Max로 주기적 임펄스 + 회전
3. 속도/각속도 클램프 — 무한 비행, 맵 관통, 서버 폭주 금지 (스펙 §20)
4. 물 위로 다시 들어가면? 일단 육지에 남는 것으로 두고, 존 안으로 떨어지면 도로 헤엄치게 할지는 Phase 6에서 판단
5. 네트워크 소유권: 보상 대상 물체이므로 서버 소유 유지 (SetNetworkOwner(nil))

검증: Landed 물고기가 실제로 위치/회전이 변하는지, 속도가 클램프 안에 있는지,
일정 시간 후에도 맵 밖으로 나가지 않는지, 여러 마리 동시 플로핑 시 성능(물리 물고기 수 < 40).

# 그 다음

Phase 6 — Grab/Throw (AlignPosition/AlignOrientation으로 들고 던지기)

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증·푸시)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증·푸시)
- Phase 2 — Fishing Casting (2026-08-27 검증·푸시)
- Phase 3 — Fish AI (2026-08-27 검증·푸시)
- Phase 4 — Hook and Reel (2026-08-27 검증·푸시)
- Phase 4.5 — 최소 HUD (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히 브리지 입력 후 서버 상태를 기다릴 것.
- UI는 인스턴스로 만들지 말고 UIController에서 코드로 생성할 것 (.rbxl은 git에 없음).
- 입력은 InputController만 사용. 낚시 입력은 상태별로 의미가 다르다
  (Idle=캐스트 / Biting·Floating=후킹 / Hooked=릴링).
- 세션 상태는 FishingService, 물고기 상태는 FishService가 각각 단일 진실.
  두 서비스는 핸들러 등록 + 공개 Notify API로만 연결한다 (순환 require 금지).
- 물고기는 Workspace.Fish 아래 파트, 어트리뷰트 FishId/SpeciesId/State.
  현재 Landed 물고기는 지면에 Anchored로 남는다 — Phase 5가 여기를 이어받는다.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
