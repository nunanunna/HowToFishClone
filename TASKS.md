# Current Phase

Phase 10 — Equipment Shop (다음 작업)

# Current Goal

Shells로 장비를 산다. 스펙 §30, §49의 MVP 범위는 Heavy Rod 하나면 충분하다.

1. `RodDefinitions`에 HeavyRod 추가 (CastPower/MaxLineDistance 상향), `ToolDefinitions`에도 등록
2. `ShopDefinitions` — 판매 품목과 가격 (Heavy Rod, 그리고 여유가 되면 Fish Bag 확장)
3. Economy 리모트에 PurchaseRequest / PurchaseResult 추가
4. ShopService (또는 EconomyService 확장) — **원자적 구매**:
   가격 검증 → 잔액 확인 → 이미 소유 확인 → 차감 → 소유 목록 추가.
   차감과 지급 순서가 뒤바뀌면 안 된다 (판매와 같은 원칙)
5. LoadoutService에 `Grant(player, toolId)` 추가. 구매는 이 API로만 소유 목록을 바꾼다
6. Shop Station을 WorldDefinitions에 추가하고 근접 시 구매 힌트

함께 처리할 것:
- Phase 8~9에서 미검증으로 남긴 **가방 4칸 초과 거부**를 이 단계에서 검증할 것
  (물고기를 여러 마리 모으는 흐름이 자연스럽게 생긴다)

검증: 잔액 부족 시 거부, 중복 구매 거부, 구매 후 장착 가능,
Heavy Rod로 캐스트 시 실제로 더 멀리 날아가는지, 리모트 스팸.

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
- Phase 8 — Inventory (2026-08-27 검증·푸시)
- Phase 9 — Sell and Economy (2026-08-27 검증·푸시)

**스펙 §50 수용 루트는 보스 이전 구간까지 완주 확인됨** (TESTS.md 상단 참조).

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조.
  특히 (1) 브리지 입력 후 서버 상태를 기다릴 것, (2) exec VM에서 서비스 모듈을 require해 상태를 조회하지 말 것.
- **인스턴스로 만들지 말 것**: UI는 UIController가, 월드 배치물은 WorldDefinitions+WorldService가
  코드로 만든다. .rbxl은 git에 없으므로 인스턴스로 두면 저장소에서 재현되지 않는다.
- **좌클릭 라우팅 규칙** — 우선순위대로: 운반 중이면 던지기 → 낚싯대면 낚시 → 그 외 무기면 공격.
- 서비스 경계: 세션=FishingService, 물고기 상태·소유권=FishService(단일 진실),
  운반=CarryService, 공격=CombatService, 소유·장착=LoadoutService, 가방=InventoryService,
  통화·판매=EconomyService, 월드 배치=WorldService.
  물고기의 생성·파괴는 오직 FishService만 한다. 다른 서비스는 공개 API로만 소유권을 옮긴다.
- **가치가 오가는 경로는 항상 "소비 먼저, 지급 나중"** — 판매(TakeSlot → 현금)와
  회수(fishes 테이블 제거 → 파트 파괴)가 같은 원칙을 쓴다. 구매도 이 순서를 지킬 것.
- **조준 완화 원칙**: 퍼덕이는 작은 물고기에 정밀 조준을 요구하지 않는다.
  잡기·근접 공격은 근접 시 조준 무관, 원거리는 좁은 원뿔. 검증은 항상 서버가 다시 한다.
- 조작: WASD 이동 / 마우스 시점 / 좌클릭 상황별 / E 잡기·놓기 / F 가방에 넣기 / R 판매 / 1~4 장착.
