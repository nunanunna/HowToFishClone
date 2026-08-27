# Current Phase

Phase 9 — Sell and Economy (다음 작업)

# Current Goal

물고기를 팔아 Shells를 얻는다. 스펙 §29, §32.

1. Economy 리모트: SellRequest, SellResult, CashChanged
2. EconomyService (서버) — 통화 Shells 보유량. 판매는 **원자적**이어야 한다 (스펙 §32 순서 그대로):
   검증 → 잠금 → 가치 계산 → 아이템 제거 → 현금 지급 → 거래 기록.
   **현금을 먼저 주고 아이템을 나중에 지우면 안 된다.**
3. Workspace에 Sell Station 배치 + 근접 판정 (거리 검증은 서버)
4. 가치 계산: BaseValue × 희귀도 배수 × (Phase 후반의 트릭 배수 자리)
5. HUD에 Cash 표시 (스펙 §39의 기본 HUD 3요소 중 마지막)

주의:
- 판매 복제가 경제 시스템의 최대 위험이다. 같은 슬롯에 대한 중복 SellRequest,
  판매 중 꺼내기 시도, 리모트 스팸을 반드시 막을 것.
- Phase 8에서 미검증으로 남긴 "가방 4칸 초과 거부"를 이 단계에서 함께 검증할 것
  (판매로 슬롯을 비우는 흐름이 생기므로 자연스럽다).

검증: 판매 후 현금 증가와 슬롯 비워짐이 정확히 1:1인지, 중복 판매 시도,
Sell Station 거리 밖 판매 거부, 빈 슬롯 판매, 리모트 스팸.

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

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조.
  특히 (1) 브리지 입력 후 서버 상태를 기다릴 것, (2) exec VM에서 서비스 모듈을 require해 상태를 조회하지 말 것.
- UI는 인스턴스로 만들지 말고 UIController에서 코드로 생성할 것 (.rbxl은 git에 없음).
- **좌클릭 라우팅 규칙** — 우선순위대로: 운반 중이면 던지기 → 낚싯대면 낚시 → 그 외 무기면 공격.
- 서비스 경계: 세션=FishingService, 물고기 상태·소유권=FishService(단일 진실),
  운반=CarryService, 공격=CombatService, 소유·장착=LoadoutService, 가방=InventoryService.
  물고기의 생성·파괴는 오직 FishService만 한다. 다른 서비스는 공개 API로만 소유권을 옮긴다.
- 물고기 상태: Swimming / Interested / Biting / Hooked / Landed / Carried / Thrown / Defeated.
- **조준 완화 원칙**: 퍼덕이는 작은 물고기에 정밀 조준을 요구하지 않는다.
  잡기·근접 공격은 근접 시 조준 무관, 원거리는 좁은 원뿔. 검증은 항상 서버가 다시 한다.
- 물리·전투 튜닝 상수는 각 서비스 상단에 모여 있고 근거가 주석에 있다. 만지기 전에 읽을 것.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
- 조작 요약: WASD 이동 / 마우스 시점 / 좌클릭 상황별 / E 잡기·놓기 / F 가방에 넣기 / 1~4 장착 전환.
