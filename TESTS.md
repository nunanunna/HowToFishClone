# Core Regression

상태 표기: `[x]` = 플레이테스트로 검증됨. 코드가 맞아 보인다는 이유로 체크하지 않는다.
마지막 전체 실행: 2026-08-27 (Phase 14)

## 수용 테스트 — 스펙 §50 루트 (보스 이전 구간)

2026-08-27 통과. 새 서버에서 무중단으로 완주:

Spawn → Rod 장착 → Cast → Bite → Hook → Reel → Land → Flop → **Grab** → Defeat → Store → Sell → Cash 증가

- [x] 전 구간 무중단 완주 (3회 반복, 마지막은 2마리 연속)
- [x] 판매액 정확: Tiny Fin 8 Shells × 2마리 = 8 → 24 Shells
- [x] **Heavy Rod 구매**: 물고기 7마리를 실제로 낚아 62 Shells를 벌고 60에 구매 (잔액 2),
      장착 후 캐스트 거리 36.6 → 70.7스터드로 실측 차이 확인
- [x] **퀘스트 진행**: 3개 전부 완료 (FirstCatch → Bruiser → Fishmonger),
      목표 자동 전환과 보상 20/30/40 Shells 지급 확인
- [x] **보스 해금·처치**: 퀘스트 3개 완료로 Shellback 등장,
      바위 유도 → 기절 → 우회 접근 → 타격으로 300 HP 처치, 보상 250 Shells

## Phase 0 — Architecture

- [x] 서버 Bootstrap 실행, 에러 0
- [x] Remotes 폴더 + 6개 카테고리(Fishing/Combat/Inventory/Economy/Quest/Interaction) 생성 (서버·클라이언트 양쪽 확인)
- [x] 클라이언트 Bootstrap 실행, 에러 0
- [x] Services/Controllers 로더 정상 (컨트롤러 3개 기동 확인)

## Phase 1 — Movement + First Person + Input

- [x] 캐릭터 스폰
- [x] 1인칭 카메라: 눈 위치 오차 0.000, FOV 80, Scriptable 유지
- [x] 시점 회전: LookDelta +349px → 정확히 90.0도 회전, 몸통-카메라 정렬도 1.000
- [x] 카메라 기준 이동: 전진 정렬도 1.000 (회전 전/후 모두), 1초 12.6스터드
- [x] 점프: 최대 상승 7.3스터드
- [x] 액션 시그널 파이프라인: Interact/Jump Began·Ended dispatch 로그 확인
- [x] 로컬 캐릭터 숨김: 17/17 파트
- [ ] 실물 마우스/키보드 입력 — NOT TESTED (헤드리스 세션에서 합성 입력 미전달, 실기기/포커스된 Studio에서 확인 필요)

## Phase 2 — Casting

- [x] 캐스트 전체 경로: PrimaryAction 홀드(차지) → 릴리스 → 찌 스폰 → 포물선 비행 → 연못 착수(수면 y 정확히 고정)
- [x] 상태 머신: Idle → Charging → BobberFlying → BobberFloating 전이 로그 (서버·클라 양쪽)
- [x] 부유 타임아웃 15초 → 회수 → Idle
- [x] 재캐스트: 기존 찌 회수 후 새 찌 (동시 2개 불가)
- [x] 악용 — 차지 없이 CastRelease 스팸 ×5: 무시
- [x] 악용 — 잘못된 인자 (문자열/영벡터/NaN/nil): 전부 거부, 에러 0
- [x] 악용 — ChargeStart 연타 ×10: 단일 차지만 성립
- [x] 쿨다운: 캐스트 직후 ChargeStart는 찌 회수 없이 완전 거부 (수정 후 검증)
- [ ] 라인 최대거리(150) 초과 회수 — NOT TESTED (연못이 사거리 안, Phase 4 릴링에서 검증)
- [ ] 낚시 중 사망/퇴장 엣지 — NOT TESTED (Phase 13 멀티플레이 하드닝에서 일괄)

## Phase 3 — Fish AI

- [x] 스폰: TestPond에 8마리 (FishPopulation 어트리뷰트), 가중치 종 분포
- [x] 배회: 3초 관측 이동 확인, 존 이탈 0 (스폰 직후·3초 후·세션 말 전부 8/8 존 안)
- [x] LOD/성능: 물리 시뮬레이션 물고기 0 (전부 Anchored CFrame 갱신)
- [x] 입질 사이클: 부유 찌 → 가중치 물고기 선택 → MinWait~MaxWait 후 관심 → 접근 → 입질(0.4~1.2초 창) → 도주 → 재입질
- [x] FishingService 연동: 세션 Biting ↔ BobberFloating 전이가 물고기 상태와 일치 (서버·클라 로그)
- [x] 엣지 — 입질 중 찌 회수: 물고기 Swimming 복귀, 에러 0
- [x] 엣지 — 부유 타임아웃 시 입질 예약 정리
- [ ] 재입질 쿨다운(5초) 정밀 측정 — NOT TESTED (로그상 동작 확인만)

## Phase 4 — Hook and Reel

- [x] 후킹: 입질 창(0.4~1.2초) 안에 PrimaryAction → Hooked 전이 (여러 회 재현)
- [x] 릴링: 홀드 시 물고기가 플레이어 쪽으로 견인, 텐션 상승 (2초에 58)
- [x] 텐션 감소: 릴 정지 1초에 58 → 21
- [x] 텐션 밴드 통지: Safe / Warning(50+) / Danger(80+) 전환 로그
- [x] 착지: 물고기가 물 밖 지면(y=1.5, 플레이어 2.5스터드)에 놓이고 찌 회수, 세션 Idle, 물고기 Landed 유지
- [x] 라인 끊김: 릴링하며 후퇴 → 텐션 100 → LineSnap, 물고기 Swimming 복귀, 찌 회수
- [x] 슬랙 도주: 릴을 놓고 12초 방치 → 물고기가 라인 끊고 도주, 세션 Idle (무한 Hooked 갇힘 방지)
- [x] 입질 창 밖 후킹 스팸 5회 → 무시, 찌 유지, 캐스트 취소 안 됨
- [x] 육지 캐스트(MissedWater): 6초 후 자동 회수 → Idle
- [x] 낚시 중 사망: 세션 종료 사유=PlayerDown, 찌 회수, 물고기 전원 Swimming 복귀
- [x] 리스폰 후 풀 루프 재현 (캐스트→후킹→릴링→착지)
- [x] 악용 — HookAttempt/ReelStart/ReelStop 32회 스팸 + 잘못된 인자: 전부 무시, 에러 0
- [ ] 라인 최대거리(150) 초과 회수 — 부분 검증 (후퇴 테스트 중 LineTooLong 발동 관측, 전용 케이스 미작성)

## Phase 4.5 — 최소 HUD

- [x] GameUI 생성: Reticle / BitePrompt / Hint / TensionBar(+Fill), ResetOnSpawn=false
- [x] 상태별 힌트 전환: Idle / Charging / BobberFloating / Biting("지금 클릭!") / Hooked
- [x] 입질 프롬프트: Biting 동안 표시 후 자동 숨김 (스케일 펄스 포함)
- [x] 텐션 바: Hooked일 때만 표시, Fill 0 → 0.95까지 추종, 세션 종료 시 숨김·리셋
- [x] 텐션 색 밴드: Safe(90,200,120) → Warning(235,195,70) → Danger(235,80,70) 전부 관측
- [x] 리스폰 후 HUD 유지 (하위 4개 그대로, 힌트 정상)
- [x] 한글 문자열 무결성 (Studio 소스 원문 대조)
- [ ] 실제 화면 렌더링 확인 — NOT TESTED (이 환경은 뷰포트 렌더링이 없음).
      레이아웃·폰트·가독성은 실기기에서 눈으로 확인 필요.

## Phase 5 — Landed fish physics

- [x] Landed 전이 시 물리 활성화: Anchored=false, CanCollide=true, CanQuery=true, NetworkOwner=nil(서버)
- [x] 질량 정확도: 밀도 역산으로 정의된 Mass와 실제 AssemblyMass 일치 (Rockfish 2.50, TinyFin 1.00)
- [x] 플로핑: 10초간 이동 8.6~13.6스터드, 점프 1.41~2.28스터드, 회전 171~178도
- [x] 속도 클램프: 선속도 최대 28.9 (한계 60), 각속도 대부분 한계 60 이내
- [x] 맵 관통 없음: 최종 Y 0.23~0.25 (지면 위), 킬플레인 -50 도달 없음
- [x] 동시 2마리 플로핑 정상, 물리 시뮬레이션 물고기 2 / 예산 40, 나머지 6마리는 Anchored 유지
- [~] 각속도 한계 초과: 600프레임 중 1프레임(0.17%). 클램프가 물리 스텝 직후 값을 교정하는 구조라
      1프레임 지연이 원리적으로 불가피하다. 다음 프레임에 즉시 교정되며 관통·폭주로 이어지지 않음.
- [ ] 40마리 규모 동시 플로핑 성능 — NOT TESTED (인벤토리로 물고기를 월드에서 회수하는 Phase 8 이후 재평가)

## Phase 6 — Grab and Throw

- [x] 잡기: E → Carried 전이, AlignPosition/AlignOrientation 생성, CanCollide 해제, 손 앞 3.1스터드
- [x] 운반 추종: 이동 후에도 손 앞 유지 (2.0스터드)
- [x] 손 안 버둥거림: 0.5초에 1.26스터드 흔들림 (제약과 플로핑 임펄스가 싸우는 결과, 스펙 §21)
- [x] 던지기: 풀차지(파워 1.00, 속도 95) → Thrown → 26.5스터드 비행 → 0.7초 후 Landed 복귀
- [x] 던진 후 CanCollide 복원, 제약·어태치먼트 제거
- [x] HUD: 운반 중 힌트 전환("E 놓기 · 클릭 유지로 던지기") 후 복귀
- [x] 입력 라우팅: 운반 중 좌클릭이 캐스트가 아니라 던지기로 감 (낚시와 충돌 없음)
- [x] 악용 — 잘못된 인자(문자열/nil/숫자/비물고기 파트/모델) 5종: 전부 거부
- [x] 악용 — 79스터드 원거리 잡기 5회: 전부 거부 (대상 Swimming 유지)
- [x] 악용 — 빈손 던지기/놓기 리모트 40회: 전부 무시
- [x] 악용 — 이미 들고 있는데 중복 잡기 20회: Carried 1개, AlignPosition 1개만 유지 (중복 보상 차단)
- [x] 사망 시 자동 해제: Carried 0, 제약·어태치먼트 누수 0, 캐릭터에 CarryAnchor 잔존 0
- [ ] 두 플레이어가 같은 물고기를 동시에 잡기 — NOT TESTED (멀티클라이언트 불가 환경).
      서버가 fish.carrier 단일 소유로 막고 단일 클라이언트 중복 요청은 차단됨을 확인했으나,
      실제 동시 요청은 Phase 13에서 검증 필요.

## Phase 7 — Loadout and Combat

### 7a 장착
- [x] 숫자키 1~4로 전환: Basic Rod / Wooden Paddle / Spring Glove / Harpoon, HUD 보유 아이템 갱신
- [x] 힌트 전환: 낚싯대일 때 낚시 안내, 무기일 때 "클릭으로 공격 · 1번 낚싯대"
- [x] 악용 — 존재하지 않는 도구/미보유 도구/숫자/nil 장착 시도 4종: 전부 거부 (BasicRod 유지)
- [x] 낚싯대 없이 캐스트 시도: 서버 거부
- [x] 낚시 중 도구 전환: 세션 종료 사유=Unequipped, 찌 회수, 이후 낚싯대 복귀 시 정상 캐스트

### 7b 전투
- [x] Paddle 근접: 1타 명중, 넉백 5.1스터드, TinyFin(HP 20) 1타 제압(데미지 22)
- [x] Spring Glove: 1타 명중, 1초에 31.8스터드 이동 — Paddle 대비 6배 넉백 (도구 정체성 확인)
- [x] Harpoon 원거리: 31.7스터드 거리 명중, 1타 제압(데미지 45)
- [x] 제압: 상태 Defeated 전이, 색 45% 어둡게, 퍼덕임 정지
- [x] 피격 스턴: 0.8초간 퍼덕임 중지
- [x] 쿨다운: 즉시 재공격 무시 (서버 시계 기준)
- [x] 악용 — 공격 리모트 20회 스팸: 응답 0
- [x] 악용 — 잘못된 인자(문자열/nil/영벡터/NaN) 4종: 전부 거부
- [x] 악용 — 조작된 origin(캐릭터에서 멀리 떨어진 좌표): 서버 거부
- [x] 악용 — 낚싯대 장착 중 공격 리모트 직접 호출: 거부
- [ ] 벽 너머 공격 차단 — NOT TESTED (테스트 맵에 가림막이 없음. LOS 코드는 있으나 Phase 12 보스 지형에서 확인 필요)
- [ ] 물속 물고기 공격 불가 — 코드상 ATTACKABLE_STATES로 차단되나 전용 케이스 미작성

## Phase 8 — Inventory

- [x] 저장(F): 제압된 물고기 → 슬롯 1/4, 월드 물고기 8→7, HUD "가방 1/4 · Rockfish"
- [x] **핵심 불변식**: 저장 후 해당 FishId가 월드에 0개 (월드+가방 동시 존재 없음)
- [x] 꺼내기: 같은 FishId로 월드에 정확히 1개 복귀, 슬롯 비워짐
- [x] 악용 — 중복 저장 10회: 슬롯 증가 없음 (같은 물고기 두 번 회수 불가)
- [x] 악용 — 빈 슬롯/잘못된 인덱스(0, 99, -5, 문자열, nil) 꺼내기 8회: 인스턴스 1개 유지, 복제 없음
- [x] 저장 범위 검증: 거리 20.8에서 거부, 5.4로 접근 후 성공
- [x] 사망·리스폰 후 가방 유지 (1/4)
- [x] 제압되지 않은 물고기는 저장 불가 (ConsumeForInventory가 Defeated만 허용)
- [ ] 가방 4칸 초과 거부 — NOT TESTED (물고기 4마리 포획에 시간이 오래 걸림).
      findFreeSlot 로직은 단순하나 Phase 9 판매에서 여러 마리를 다룰 때 함께 검증할 것.
- [ ] 두 플레이어가 같은 물고기를 동시에 저장 — NOT TESTED (멀티클라이언트 불가).
      ConsumeForInventory가 fishes 테이블을 먼저 비우므로 원자적이지만 Phase 13에서 확인 필요.

## Phase 9 — Sell and Economy

- [x] WorldService: SellStation 생성, 기존 TestPond는 중복 생성 안 함 (멱등)
- [x] 저장 → 판매대 접근 → R 판매 → 현금 8 Shells (Tiny Fin BaseValue 정확), 가방 비워짐
- [x] 다중 슬롯: 2마리 저장 후 일괄 판매 → 8 → 24 Shells (8×2 정확), 가방 2/4 → 0/4
- [x] HUD: 좌상단 Cash, 판매대 근접 시 힌트 "R 판매" (가방이 비면 사라짐)
- [x] 거리 검증: 21스터드에서 판매 시도 거부, 9.5스터드에서 성공
- [x] 악용 — 빈 가방 판매 리모트 15회 스팸: 현금 증가 없음
- [x] 악용 — 잘못된 슬롯 인자(0, 99, -3, 1.7, 문자열) 5종: 현금 증가 없음
- [x] 원자성: 슬롯을 먼저 비우고 현금을 지급하므로 중복 판매 불가 (TakeSlot 구조로 보장)
- [ ] 가방 4칸 초과 거부 — NOT TESTED (물고기 4마리 포획 시간 문제).
      findFreeSlot이 ConsumeForInventory보다 먼저 검사되므로 물고기 손실 위험은 없다. Phase 10에서 확인.
- [ ] 두 플레이어 동시 판매 경합 — NOT TESTED (멀티클라이언트 불가) — Phase 13

## Phase 10 — Equipment Shop

- [x] WorldService가 ShopStation 생성, 근접 시 힌트 "G HeavyRod 구매 · 60 Shells"
- [x] 잔액 0에서 구매 시도 거부
- [x] 미소유 Heavy Rod 슬롯5 장착 시도 거부 (Basic Rod 유지)
- [x] 실제 구매: 62 → 2 Shells, 소유 목록에 추가, 슬롯5로 장착 가능
- [x] 성능 차이 실측: 풀차지 캐스트 거리 Basic 36.6 → Heavy 70.7스터드
- [x] 악용 — 구매 리모트 스팸 10회 + 비판매 품목/미정의/숫자/nil 4종: 전부 거부
- [x] 악용 — 중복 구매 9회: 현금 변화 없음 (AlreadyOwned)
- [x] **가방 4칸 초과 거부** (Phase 8~9 미검증 항목 해소):
      4/4 상태에서 5번째 저장 시도 → 거부되고 물고기는 월드에 그대로 남음 (손실 없음)
- [x] 물고기 리스폰: 8마리 중 3마리 제거 → 26초 후 8마리로 자동 복구
- [ ] 벽 너머 구매/판매 차단 — NOT TESTED (테스트 맵에 가림막 없음)

## Phase 11 — Quests

- [x] HUD 목표 표시: 미완료 중 Order가 가장 낮은 퀘스트를 "목표: ... (진행/목표)" 형식으로
- [x] FirstCatch(Catch 1): 낚시 1회 — 제압하지 않아도 완료, 보상 20 Shells, 목표 자동 전환
- [x] Bruiser(Defeat 3): 진행도 1/3 → 2/3 → 완료, 보상 30 Shells (20 → 50)
- [x] Fishmonger(Sell 5): 3/5 → 완료, 보상 40 Shells, 목표 비워짐
- [x] 완료 토스트 표시 후 자동 소멸
- [x] **중복 보상 방지**: 전부 완료 후 추가 사이클을 돌아도 판매액(15)만 증가, 보상 재지급 없음
- [x] 이벤트 구독 구조 검증: FishService/EconomyService는 퀘스트를 전혀 모르고
      QuestService만 Signal을 구독한다 (스펙 §33의 "퀘스트마다 스크립트 금지")
- [x] 리스폰 유지 확인 (물고기 8마리)
- [x] 퀘스트 진행도 저장 — Phase 14에서 구현·검증 (Quests 섹션)

## Phase 12 — Boss: Shellback

- [x] 아레나·바위 3개 생성 (BossRock 어트리뷰트), 보스는 퀘스트 미완료 시 미생성
- [x] 해금: 퀘스트 3개 완료 시 Shellback 생성, HUD 체력바 300/300
- [x] 아레나 밖(감지 범위 초과)에서는 Idle만 유지
- [x] 상태 사이클: Idle → Target → Charge → **Impact → Stunned** → Idle (3사이클 이상 관측)
- [x] 바위 충돌 간격 0.8스터드 (부딪힌 것처럼 보이는 거리)
- [x] **기절 중에만 데미지**: 비기절(Idle) 상태 공격 → 명중 0, 체력 변화 없음
- [x] 기절 중 타격: 12회 전부 명중, 300 → 36 (Paddle 22 정확)
- [x] 처치: 보상 250 Shells 지급, 보스바 숨김, 파트 제거, 폴더 비워짐
- [x] 재생성 시 체력·상태 초기화 (300/300, Idle)
- [x] 플레이어 넉백: 돌진 피격 시 속도 75로 46.5스터드 밀려나되 **HP 100 유지** (스펙 §36)
- [x] HUD: 기절 시 체력바 색·문구 전환("기절! 지금 공격")
- [ ] 여러 플레이어 동시 보스전 — NOT TESTED (멀티클라이언트 불가) — Phase 13
- [x] 보스 진행 플래그 저장 — Phase 14에서 구현·검증 (Boss 섹션)

### 공략 구조 확인 (스펙 §34)
테스트 과정에서 의도된 게임플레이가 실제로 요구된다는 것이 확인됐다:
- 바위 뒤에서 유도해야 보스가 바위에 부딪힌다 (다른 위치면 헛돌진 → Recover)
- 유도한 그 바위가 시야·이동 경로를 막으므로, 기절 후 **우회해서** 접근해야 한다
- 우회 없이 직선 접근하면 바위에 막혀 사거리 안에 들어가지 못한다
즉 "관찰 → 회피 → 물리 사고 → 공격 기회"가 위치 선정을 실제로 요구한다.

## Phase 14 — Data Persistence

백엔드: **인메모리 폴백**. 이 place는 발행되지 않아 PlaceId=0이고 DataStore 접근이 거부된다.
재시도·마이그레이션·세션 잠금·autosave·BindToClose는 백엔드와 무관하게 **같은 코드 경로**를 탄다
(`updateWithRetry` 하나로 모인다). 실제 DataStore 동작은 발행 후 재검증이 필요하다.

- [x] 섹션 5개 등록: Boss / Cash / Inventory / Loadout / Quests
      (각 서비스가 `RegisterSection`으로 등록하고 DataStore를 전혀 모른다 — 스펙 §45)
- [x] 저장 페이로드 정확: `{Version=1, Sections={...}, SessionLock={JobId,At}}`
      실측 예 — Cash 320, Loadout.Owned 5종, Boss.Defeated=["Shellback"], Quests 3개 진행·완료 플래그
- [x] **저장 → 복원**: 저장 후 상태를 바꾸고(28 Shells, 가방 0/4) Reload →
      저장 시점으로 정확히 복귀(20 Shells, 가방 1/4 Tiny Fin, 장착 Paddle)
- [x] **로드 직후 퀘스트 보상 재지급 없음**: 복원 후 현금이 20 유지(40이 아님).
      복원 뒤 물고기를 다시 잡아도 FirstCatch 보상이 재지급되지 않음(28 유지)
- [x] 복원된 가방 기록이 유효: 복원된 Tiny Fin을 실제로 판매해 +8 Shells
- [x] **마이그레이션**: 저장 데이터를 v0으로 낮추고 Quests 섹션을 삭제 → Reload →
      v1로 승격, Quests는 Default로 채워짐(HUD가 FirstCatch 0/1로 되돌아감), 나머지 섹션은 보존
- [x] **재시도**: 실패 2회 주입 → 3번째 시도에서 저장 성공 (경과 1.53s = 0.5+1.0 지수 백오프)
- [x] 재시도 소진: 실패 3회 주입 → 저장 실패로 보고 (조용히 성공하지 않음)
- [x] **로드 실패 시 덮어쓰기 방지**: 로드에 실패하면 기본값으로 진행하되 `ReadOnly`로 표시하고
      이후 저장을 거부한다 → 남아 있는 정상 데이터를 망가뜨리지 않음
- [x] 저장 데이터 없음(신규 플레이어): Wipe → Reload → 전 섹션 Default (0 Shells, 가방 0/4, BasicRod)
- [x] 퇴장 저장: `PlayerRemoving`에서 저장하고 잠금을 해제하며 결과를 로그로 남긴다
- [x] BindToClose 콜백이 종료 시 실행됨 ("종료 저장: 성공 0, 실패 0")
- [ ] BindToClose가 **접속 중인 플레이어를 저장**하는지 — NOT TESTED.
      Studio는 정지 시 플레이어를 먼저 내보내므로 콜백 시점에 대상이 0명이다.
      실제 서버 종료에서 재확인 필요 (같은 `save()`를 호출하므로 경로 자체는 퇴장 저장으로 검증됨)
- [ ] **실제 DataStore 동작** — NOT TESTED. PlaceId=0(미발행)으로 접근 거부.
      발행 후 확인할 것: UpdateAsync 원자성, 쓰기 한도, 재접속 실복원
- [ ] 두 서버 동시 접속 시 세션 잠금 — NOT TESTED (멀티 서버 불가) — Phase 13과 함께

### 이 Phase에서 발견해 고친 버그

- **보스가 재접속마다 부활하고 보상을 다시 줬다 (무한 재화)**.
  데이터 복원 시 Quests 섹션 Apply가 `AllCompleted`를 다시 발화시켜 `spawnBoss`가 호출됐다.
  수정: 생성은 `HasDefeated`로, 보상은 최초 처치 여부로 각각 차단.
  - [x] 이미 처치한 복귀 플레이어(Defeated=["Shellback"]) 주입 → Reload → 보스 미생성
  - [x] 퀘스트만 완료(Defeated=[]) 주입 → Reload → 보스 정상 생성
  - [x] 이미 처치한 플레이어가 강제 생성된 보스를 다시 처치 → 현금 320 유지(+250 없음),
        로그 "이미 처치한 보스라 보상을 주지 않는다"

### Phase 14 이후 회귀 (스펙 §50 전 구간, 저장 붙은 상태)

- [x] 낚시 3사이클 → 판매 → 현금 0 → 66, FirstCatch·Bruiser 완료
- [x] Heavy Rod 구매 (66 → 6), 슬롯5 장착 확인
- [x] Fishmonger 완료 → 모든 퀘스트 완료 → Shellback 자동 생성
- [x] 보스전 완주: 스턴 26회 / 타격 26회로 300 HP 처치, 보상 250 → 현금 320
- [x] 처치 직후 저장 → Reload: 현금 320, Heavy Rod 소유, Boss.Defeated 유지

## 환경 제약 (테스트 시 주의)

- 이 MCP 세션은 뷰포트 렌더링이 없어 RenderStepped가 발화하지 않는다 → 프레임 로직은 Heartbeat 사용.
- 이 환경에는 기본 PlayerModule이 주입되지 않는다 → 이동/카메라를 자체 컨트롤러가 소유.
- user_mouse_input은 타임아웃, user_keyboard_input은 미전달 → 입력 테스트는 PlayerScripts.DebugInputBridge(BindableEvent) 사용:
  `bridge:Fire("Action", name, "Began"|"Ended")` / `bridge:Fire("Move", Vector3)` / `bridge:Fire("Look", Vector2)`
- 테스트 스크립트 작성 시 주의: 브리지로 입력을 넣은 뒤 **서버 상태가 돌아올 때까지 기다린 다음** 상태 기반 루프에 진입할 것.
  기다리지 않으면 루프 조건이 옛 상태로 평가되어 즉시 빠져나가고, 게임 버그처럼 보이는 오진을 만든다 (Phase 4에서 실제로 겪음).
- exec VM의 `_G`에 담은 RemoteEvent 커넥션은 다른 datamodel(Server/Client) 호출을 끼우면 끊길 수 있다.
  상태 관측 리스너는 그 리스너를 쓰는 호출 안에서 만들고 끝에 Disconnect할 것.
- MCP로 스크립트를 **새로 생성**할 때 일부 한글 음절이 깨질 수 있다(낚→냚, 공격→공공, 피격→피겵 관측).
  생성 후 문자열을 확인하고 multi_edit의 부분 치환으로 교정하면 정상 반영된다. 로컬 `src/` 파일은 영향 없음.
- **서버 상태를 exec VM에서 `require`로 조회하지 말 것.** exec VM은 별도 require 캐시를 쓰므로
  서비스 모듈의 새 인스턴스를 받게 되고, 내부 테이블이 비어 있어 오진한다(Phase 8에서 가방이 0으로 보였다).
  대신 복제되는 것으로 확인할 것: 인스턴스 어트리뷰트, Workspace 상태, HUD 텍스트, 리모트 수신값.
- **Memory 폴백은 DataStore와 한 가지가 다르다**: 인메모리는 로드된 테이블이 저장소의 테이블과
  같은 객체라 로드 후 변경이 저장소에 즉시 보이지만, 실제 DataStore는 역직렬화된 복사본을 준다.
  이 차이가 앨리어싱 버그를 가려 줄 수 있으므로, 발행 후 저장/복원을 다시 확인할 것.
- 데이터 하네스: `ServerStorage.DebugDataBridge`(BindableFunction) — `Save` / `Reload`(load()와 같은 경로) /
  `Dump` / `DumpJson`(지속된 값 원문) / `Wipe` / `FailNext(n)`(다음 n회 갱신 실패 주입) /
  `MakeOldVersion`(버전 0으로 낮추고 마지막 섹션 삭제) / `Inject(json)`(복귀 플레이어 데이터 주입).
- **보스전 하네스는 바위를 우회해야 한다**: 바위 정후방에 서면 기절 뒤 접근 경로가 그 바위에 막혀
  사거리 안에 못 들어간다(실측 16.9스터드에서 헛스윙 10회). 유인 위치를 바위 측후방으로 잡고,
  접근 중 레이캐스트로 바위가 걸리면 측면으로 비켜선 뒤 접근할 것.
- MCP `multi_edit`는 JSON이라 Luau의 유니코드 이스케이프 문법을 쓸 수 없다. 한글이 든 큰 편집은
  `execute_luau`로 `script.Source`를 직접 치환하는 편이 안전하다(Luau 이스케이프 사용 가능).
  이스케이프는 손으로 쓰지 말고 파이썬으로 생성할 것.
- Studio 사본과 로컬 `src/` 파일의 일치는 **주석·빈 줄·비ASCII를 제외한 코드 골격의 체크섬**으로
  대조하면 빠르다(줄 수 / 길이 / 바이트 합). Phase 14에서 이 방법으로 손상된 한글 23곳과
  미사용 require 1건, 포맷 불일치 2건을 찾았다.
- 장시간 루프(보스전 등)는 `execute_luau` 호출 안에서 돌리면 MCP 요청이 타임아웃된다.
  `task.spawn`으로 띄우고 `_G`에 진행 상황을 적어 두었다가 별도 호출로 폴링할 것.
