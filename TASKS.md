# Current Phase

Phase 7 — Combat (다음 작업)

# Current Goal

물고기를 제압하는 물리 코미디 전투. FPS가 아니다 (스펙 §23).

1. `Shared/Definitions/ToolDefinitions` — Paddle / Spring Glove / Harpoon
   (사거리, 쿨다운, 데미지, 넉백, 근접/원거리 구분)
2. Combat 리모트: RequestAttack(toolId, origin, direction) — 데미지는 절대 클라이언트가 보내지 않는다
3. CombatService (서버) — 쿨다운·사거리·시야·도구 소유·대상 유효성 검증 후 데미지 판정.
   물고기에 HP 부여, 0이 되면 Defeated 상태
4. 물고기 Stunned / Defeated 상태 추가 (스펙의 상태 머신)
5. 넉백은 물리 임펄스로. 때린 물고기가 날아가는 것이 이 게임의 재미

주의:
- 도구 지급 방식이 아직 없다. Phase 10(장비 상점) 전까지는 시작 시 기본 지급으로 두고,
  소유 검증은 서버가 가진 목록으로 할 것.
- 던진 물고기로 다른 물고기를 맞히는 상호작용(스펙 §22)은 Phase 7 이후 트릭 시스템에서.

검증: 각 도구의 쿨다운/사거리/시야 검증, 데미지가 서버 값만 쓰는지,
벽 너머 공격 거부, 리모트 스팸 거부, 물고기 HP 0 → Defeated 전이.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증·푸시)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증·푸시)
- Phase 2 — Fishing Casting (2026-08-27 검증·푸시)
- Phase 3 — Fish AI (2026-08-27 검증·푸시)
- Phase 4 — Hook and Reel (2026-08-27 검증·푸시)
- Phase 4.5 — 최소 HUD (2026-08-27 검증·푸시)
- Phase 5 — Landed fish physics (2026-08-27 검증·푸시)
- Phase 6 — Grab and Throw (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히 브리지 입력 후 서버 상태를 기다릴 것.
- UI는 인스턴스로 만들지 말고 UIController에서 코드로 생성할 것 (.rbxl은 git에 없음).
- 입력은 InputController만 사용. 같은 버튼이 상황에 따라 다른 의미를 갖는다:
  좌클릭 = 운반 중이면 던지기, 아니면 낚시(Idle=캐스트 / Biting·Floating=후킹 / Hooked=릴링).
  새 소비처를 추가할 때는 기존 컨트롤러가 양보하는 조건을 명시적으로 넣을 것.
- 서비스 경계: 세션=FishingService, 물고기 상태·소유권=FishService, 운반 제약=CarryService.
  FishService가 단일 진실이고 다른 서비스는 공개 API로만 상태를 바꾼다. 순환 require 금지.
- 물고기는 Workspace.Fish 아래 파트, 어트리뷰트 FishId/SpeciesId/State
  (Swimming/Interested/Biting/Hooked/Landed/Carried/Thrown).
- 물리 튜닝 상수는 FishService·CarryService 상단에 모여 있고 각각 근거가 주석에 있다. 만지기 전에 읽을 것.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
