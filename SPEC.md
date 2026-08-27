# Reel Havoc — 아키텍처 및 요약 명세

전체 명세서: [docs/REEL_HAVOC_SPEC_FULL.md](docs/REEL_HAVOC_SPEC_FULL.md)

## 1. 게임 개요

- 장르: 1인칭 물리 낚시 + 코옵 액션 + 수집 + 성장
- 인원: Solo ~ 8인 (MVP 테스트 1~4인)
- 카메라: LockFirstPerson, FOV 80
- 톤: 황당함 / 코미디 / 물리 난장판
- 핵심 루프: 탐색 → 캐스팅 → 입질 → 릴링 → 물고기 육지로 → 제압 → 획득 → 판매 → 강화 → 보스 → 다음 섬
- 사이클 목표: 일반 물고기 기준 30초~2분

## 2. Roblox DataModel 구조

```
ReplicatedStorage
├── Shared
│   ├── Config          -- GameConfig, RemoteManifest
│   ├── Types           -- Luau 타입 정의
│   ├── Utils           -- Log 등 공용 유틸
│   └── Definitions     -- Fish/Rod/Tool/Quest/Region 데이터
└── Remotes             -- 서버 Bootstrap이 RemoteManifest 기준으로 런타임 생성
    ├── Fishing / Combat / Inventory / Economy / Quest / Interaction

ServerScriptService
├── Bootstrap.server.lua -- Remotes 생성 + Services 2단계(Init→Start) 기동
└── Services             -- PlayerData, Fishing, Fish, Combat, Inventory,
                            Economy, Quest, Boss, AntiExploit (ModuleScript)

StarterPlayer/StarterPlayerScripts
├── Bootstrap.client.lua -- Remotes 대기 + Controllers 2단계 기동
└── Controllers          -- Input, Camera, Interaction, Fishing, Combat, UI

Workspace
├── Map / FishingZones / Fish / NPCs / Interactables / Runtime
```

### 서비스/컨트롤러 규약

- ModuleScript는 테이블을 반환하고, 선택적으로 `Init(self)` / `Start(self)`를 가진다.
- `Init`: 자기 상태 초기화. 다른 서비스 참조 금지.
- `Start`: 다른 서비스 사용 가능. 이벤트 연결은 여기서.
- 로드 순서는 이름 오름차순으로 결정적(deterministic)이다.
- Bootstrap은 개별 서비스 실패를 pcall로 격리하고 경고를 남긴다.

## 3. 서버 권위 (Server Authority)

서버가 최종 결정: 물고기 스폰/희귀도, 캐치 판정, 데미지/사망, 보상, 현금, 인벤토리, 판매, 장비 소유, 퀘스트, 보스 보상, 진행도.

클라이언트: 입력, 카메라, 애니메이션, FX, 예측, UI만.

Remote 규칙:
- 클라이언트는 요청만 (`RequestAttack(toolId, origin, direction)`).
- 수치(damage 등)를 클라이언트가 보내는 패턴 금지.
- 서버 검증 항목: 거리, 속도(rate), 쿨다운, 상태, 소유권, 시야(LoS), 도구 소유, 대상 유효성.

물리(Hooked/Carried 물고기) 추가 검증: 최대 위치 변화량, 최대 속도, 플레이어와의 최대 거리, 유효 상태/소유권/전이 이력.

## 4. 물고기 상태 머신

```
Swimming → Interested → Biting → Hooked → Landed → Stunned → Defeated
                                              ↓        ↓
                                          Carried → Thrown
Defeated → Stored → Sold
(모든 상태) → Despawning
```

정의되지 않은 전이는 서버가 거부한다 (예: Sold → Hooked 불가).
물고기는 서버 고유 ID를 가지며 동시에 단 하나의 소유/위치 상태만 갖는다.

## 5. 데이터 주도 설계

물고기/낚싯대/도구/퀘스트는 전부 `Shared/Definitions`의 데이터 테이블로 정의한다.
게임플레이 스크립트에 개별 상수를 흩뿌리지 않는다.

## 6. MVP 범위 (버티컬 슬라이스)

| 항목 | 내용 |
|---|---|
| 맵 | Pinehook Island 1개 |
| 물고기 | Tiny Fin, Rockfish, Blue Claw, Long Eel + Golden Tiny Fin(희귀) |
| 낚싯대 | Basic Rod, Heavy Rod |
| 도구 | Paddle, Spring Glove, Harpoon |
| 경제 | Sell Station 1개, 통화 Shells |
| 퀘스트 | 3개 |
| 보스 | Shellback (돌진→지형 충돌→기절→공격 기회) |
| 인벤토리 | 물고기 4칸 / 장비 3칸 |

수용 테스트: Join → Rod 획득 → Cast → Hook → Reel → Land → Flop → Grab → Defeat → Store → Sell → 돈 → Heavy Rod 구매 → 퀘스트 → 보스 해금 → Shellback 처치 → 보상. 새 서버에서 전 구간 무중단으로 통과해야 MVP.

## 7. 개발 Phase

| Phase | 내용 | 상태 |
|---|---|---|
| 0 | 아키텍처 | 진행 중 |
| 1 | 1인칭 이동 + 상호작용 | 대기 |
| 2 | 캐스팅 | 대기 |
| 3 | 물고기 AI | 대기 |
| 4 | 후킹/릴링 | 대기 |
| 5 | 착지 물고기 물리 | 대기 |
| 6 | 잡기/던지기 | 대기 |
| 7 | 전투 | 대기 |
| 8 | 인벤토리 | 대기 |
| 9 | 판매/경제 | 대기 |
| 10 | 장비 강화 | 대기 |
| 11 | 퀘스트 | 대기 |
| 12 | 첫 보스 | 대기 |
| 13 | 멀티플레이 하드닝 | 대기 |
| 14 | 데이터 저장 | 대기 |
| 15 | 폴리시/최적화 | 대기 |

각 Phase: INSPECT → PLAN → IMPLEMENT(최소) → STATIC CHECK → PLAYTEST → VERIFY → FIX → RETEST → REGRESSION → DOCUMENT.

## 8. 성능 예산

- 8인 서버, 동시 물리 시뮬레이션 물고기 < 40
- LOD: 원거리=간이 이동 / 근거리=고충실도 / Hooked·Landed=완전 물리
- 반복 생성 객체(물고기, projectile, FX)는 풀링 고려

## 9. 저장 (Phase 14)

- PlayerDataService만 DataStore 접근
- 버전 스키마 + 마이그레이션, UpdateAsync, pcall+retry, autosave, BindToClose
- 저장 필드: Version, Cash, Inventory, Equipment, Fishdex, Quests, Regions, Stats
