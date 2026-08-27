# Current Phase

Phase 12 — Boss: Shellback (다음 작업)

# Current Goal

첫 보스 Shellback. 스펙 §34가 명시한 대로 **HP만 높은 물고기가 아니라 물리 기믹**이 있어야 한다:
관찰 → 회피 → 물리 사고(지형 충돌) → 공격 기회.

1. `BossDefinitions` — Shellback (HP, 돌진 속도, 상태별 지속시간, 보상)
2. 상태 머신: Idle → Target → Charge → Impact → Stunned → Recover → (반복) → Defeated
   - Charge 중 지형(바위)에 부딪히면 Impact → Stunned
   - **Stunned일 때만 데미지가 들어간다** (스펙의 "공격 기회" 구조)
   - 플레이어를 맞히면 넉백만 주고 Recover (PvP 사망 없음, 스펙 §36)
3. Boss 리모트: BossStateChanged, BossHealthChanged (S→C) — HUD 체력바용
4. 해금 조건: QuestService.AllCompleted 구독 → 보스 아레나 활성화
5. WorldDefinitions에 보스 아레나 + 충돌용 바위 2~3개
6. 처치 보상: Shells + 진행 플래그

주의:
- CombatService의 대상 판정은 현재 물고기(FishService)만 안다.
  보스도 때릴 수 있어야 하므로 "공격 가능한 대상"을 조회하는 경로를 일반화하거나,
  BossService가 CombatService에 핸들러를 등록하는 방식으로 붙일 것 (순환 require 금지).
- 보스는 물리 객체지만 서버 소유를 유지할 것 (보상 대상, 스펙 §44).

검증: 상태 전이 전체, 바위 충돌 시에만 기절, 기절 중에만 데미지,
돌진에 맞은 플레이어가 죽지 않고 밀려나는지, 퀘스트 미완료 시 해금 안 되는지, 처치 보상 1회만.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture
- Phase 1 — Movement + First Person + Input
- Phase 2 — Fishing Casting
- Phase 3 — Fish AI
- Phase 4 — Hook and Reel
- Phase 4.5 — 최소 HUD
- Phase 5 — Landed fish physics
- Phase 6 — Grab and Throw
- Phase 7 — Loadout and Combat
- Phase 8 — Inventory
- Phase 9 — Sell and Economy
- Phase 10 — Equipment Shop
- Phase 11 — Quests

(전부 2026-08-27 검증·푸시. 상세는 DEVLOG.md)

**스펙 §50 수용 루트는 퀘스트 완료 단계까지 완주 확인됨** (TESTS.md 상단).
남은 것: 보스 해금·처치(Phase 12).

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히:
  (1) 브리지 입력 후 서버 상태를 기다릴 것,
  (2) exec VM에서 서비스 모듈을 require해 상태를 조회하지 말 것,
  (3) 자원이 필요한 검증은 실제로 플레이해서 벌 것 (`_G` 헬퍼로 루프를 만들면 편하다).
- **인스턴스로 만들지 말 것**: UI는 UIController가, 월드 배치물은 WorldDefinitions+WorldService가
  코드로 만든다. .rbxl은 git에 없으므로 인스턴스로 두면 저장소에서 재현되지 않는다.
- **좌클릭 라우팅 규칙** — 우선순위대로: 운반 중이면 던지기 → 낚싯대면 낚시 → 그 외 무기면 공격.
- 서비스 경계: 세션=FishingService, 물고기 상태·소유권=FishService(단일 진실),
  운반=CarryService, 공격=CombatService, 소유·장착=LoadoutService, 가방=InventoryService,
  통화·판매·구매=EconomyService, 월드 배치=WorldService.
  물고기의 생성·파괴는 오직 FishService만 한다.
- **가치가 오가는 경로는 항상 "소비 먼저, 지급 나중"**: 판매(TakeSlot→현금),
  회수(fishes 제거→파트 파괴), 구매(차감→Grant, 실패 시 롤백).
- **조준 완화 원칙**: 퍼덕이는 작은 물고기에 정밀 조준을 요구하지 않는다.
- **이벤트 구독 구조**: 새 시스템이 "무슨 일이 일어났는지"만 필요하면, 기존 서비스를 호출하게 만들지 말고
  Signal을 구독하게 할 것. QuestService가 FishService.FishCaught / FishDefeated /
  EconomyService.FishSold를 구독하는 방식이 본보기다. 이벤트를 내는 쪽은 구독자를 몰라야 한다.
- **한글 이스케이프 주의**: Studio에 MCP로 반영할 때 \uXXXX 를 직접 쓰면 잘못된 음절이 들어갈 수 있다
  (Phase 11에서 퀘(U+D018)를 퀵(U+D035)으로 잘못 씀). 반영 후 script_read로 원문을 대조할 것.
- 조작: WASD / 마우스 / 좌클릭(상황별) / E 잡기·놓기 / F 가방 / R 판매 / G 구매 / 1~5 장착.
