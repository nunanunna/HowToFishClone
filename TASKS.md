# Current Phase

Phase 8 — Inventory (다음 작업)

# Current Goal

잡은 물고기를 월드에서 회수해 소지품으로 만든다. 스펙 §31, §49.

1. Inventory 리모트 추가: StoreRequest, DropFromInventory, InventoryChanged
2. InventoryService (서버) — 물고기 4칸. 각 항목은 FishService가 발급한 서버 고유 FishId를 유지한다
3. **핵심 불변식**: 한 물고기는 월드 또는 인벤토리 중 정확히 한 곳에만 존재한다 (스펙이 명시적으로 요구).
   저장 시 월드 파트를 파괴하고, 꺼낼 때 새로 스폰하되 같은 FishId를 유지할 것
4. 저장 조건: Carried 또는 Defeated 상태이고 가까이 있을 것. 슬롯이 꽉 차면 거부
5. 저장 시 함께 보존할 값: 종, 상태(제압 여부), 나중에 트릭 배수/크기 등이 붙을 자리를 남길 것
6. UIController에 인벤토리 슬롯 표시 (최소한으로)

주의:
- 보상 복제가 가장 위험한 지점이다. 저장 요청은 원자적으로 처리하고,
  같은 FishId에 대한 중복 저장 요청을 반드시 막을 것.
- CarryService가 들고 있는 물고기를 저장할 때 제약 해제와 파트 파괴 순서를 주의할 것.

검증: 저장/꺼내기, 4칸 초과 거부, 같은 물고기 중복 저장 시도, 리모트 스팸,
월드+인벤토리 동시 존재 여부(가장 중요), 사망/퇴장 시 처리.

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
- Phase 7 — Loadout and Combat (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히 브리지 입력 후 서버 상태를 기다릴 것.
- UI는 인스턴스로 만들지 말고 UIController에서 코드로 생성할 것 (.rbxl은 git에 없음).
- **좌클릭 라우팅 규칙** — 우선순위대로: 운반 중이면 던지기 → 낚싯대면 낚시 → 그 외 무기면 공격.
  새 소비처를 추가하면 기존 컨트롤러가 양보하는 조건을 반드시 명시할 것.
- 서비스 경계: 세션=FishingService, 물고기 상태·소유권=FishService(단일 진실),
  운반 제약=CarryService, 공격 판정=CombatService, 소유·장착=LoadoutService.
  다른 서비스는 FishService의 공개 API로만 물고기 상태를 바꾼다. 순환 require 금지.
- 물고기 상태: Swimming / Interested / Biting / Hooked / Landed / Carried / Thrown / Defeated.
  어트리뷰트 FishId/SpeciesId/State로 클라이언트에도 노출된다.
- **조준 완화 원칙**: 퍼덕이는 작은 물고기에 정밀 조준을 요구하지 않는다.
  잡기·근접 공격은 근접 시 조준 무관, 원거리는 좁은 원뿔. 검증은 항상 서버가 다시 한다.
- 물리·전투 튜닝 상수는 각 서비스 상단에 모여 있고 근거가 주석에 있다. 만지기 전에 읽을 것.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
