# DEVLOG

## 2026-08-27 — 프로젝트 초기 조사

Inspected:
- Roblox Studio "Place1": 순정 Baseplate (Workspace: Camera/Baseplate/Terrain/SpawnLocation만 존재).
  ReplicatedStorage / ServerScriptService / ServerStorage / StarterGui / StarterPack / StarterPlayerScripts 전부 비어 있음.
- GitHub 원격 `nunanunna/HowToFishClone`: 존재하지만 빈 저장소 (ref 없음).
- 로컬 `C:\Users\SSAFY\HowToFishClone`: 빈 디렉토리였음.
- 기존 게임플레이 시스템 / RemoteEvent / UI / 개발 문서: 없음. 완전 신규 시작.
- 툴체인: Roblox Studio MCP 사용 가능, Rojo/gh CLI 미설치 → src/ 수동 미러링 + git CLI 직접 사용.

Decision:
- Phase 0 최소 작업 = 부트스트랩 골격 (Shared 구조 + Remotes 런타임 생성 + 2단계 서비스/컨트롤러 로더).

## 2026-08-27 — Phase 0: Architecture

Implemented:
- ReplicatedStorage/Shared/{Config, Types, Utils, Definitions} 폴더 구조
- Shared/Config/GameConfig — 버전·디버그 설정
- Shared/Config/RemoteManifest — Remote 선언부 (카테고리 6개, 아직 빈 목록)
- Shared/Utils/Log — 태그·레벨 기반 공용 로거
- ServerScriptService/Bootstrap (Script) — Remotes 런타임 생성 + Services 이름순 Init→Start 2단계 로더 (개별 실패 pcall 격리)
- StarterPlayerScripts/Bootstrap (LocalScript) — Remotes 대기 + Controllers 2단계 로더
- Workspace 조직 폴더: Map / FishingZones / Fish / NPCs / Interactables / Runtime

Verified (Studio Play 모드, 2026-08-27):
- 정적 검증: ModuleScript 3개 require OK, Script/LocalScript loadstring 문법 OK
- 서버 부트: "[Bootstrap.Server] Reel Havoc 서버 준비 완료 v0.1.0 — 서비스 0개" 출력, 에러 0
- 클라이언트 부트: "[Bootstrap.Client] Reel Havoc 클라이언트 준비 완료 v0.1.0 — 컨트롤러 0개" 출력, 에러 0
- 서버 데이터모델: Remotes 아래 6개 카테고리 폴더 전부 존재
- 클라이언트 데이터모델: Remotes 6개 카테고리 복제 확인, Controllers 폴더 PlayerScripts 복제 확인

Known Issues:
- 없음

Next:
- Phase 1 — CameraController(LockFirstPerson, FOV 80) + InputController 골격

## 2026-08-27 — Phase 1: Movement + First Person + Input

환경 조사에서 발견된 제약 (이후 모든 Phase에 적용):
- 이 Studio/MCP 세션은 뷰포트가 렌더링되지 않음 → RenderStepped 0회/초 (Heartbeat는 60회/초 정상)
- 기본 PlayerModule(카메라/컨트롤 스크립트)이 PlayerScripts에 주입되지 않음 → Player.CameraMode, 줌 속성 전부 무시됨, WASD 기본 이동도 없음
- user_mouse_input 타임아웃, user_keyboard_input 미전달 (엔진에는 도달 안 함) → 합성 입력 불가
- Humanoid:Move()는 정상 작동 (물리 파이프라인은 건재)

Implemented:
- CameraController — 자체 1인칭 카메라 (Scriptable, Heartbeat 구동, 눈높이 1.5, pitch ±80도 클램프, FOV 80, 캐릭터 로컬 숨김, AutoRotate 해제 후 yaw 소유)
- MovementController — InputController.GetMoveVector() → 카메라 yaw 기준 Humanoid:Move, Jump 액션 → Humanoid.Jump
- InputController 확장 — 액션(Primary/Secondary/Interact/Jump) + 이동 벡터(WASD) + LookDelta 시그널로 모든 입력 일원화
- DebugInputBridge — Debug.Enabled일 때 PlayerScripts에 BindableEvent 생성, exec VM에서 추상 입력 주입 가능 (실입력과 동일한 dispatch 경로 → 입력 계층 자체가 테스트됨)
- Shared/Utils/Signal — 경량 시그널
- GameConfig.Camera — FOV 80 / SprintFOV 86 / MouseSensitivityRadPerPixel 0.0045

Verified (Play 모드, DebugInputBridge 사용, 2026-08-27):
- 1인칭: 카메라 눈 위치 오차 0.000, FOV 80, Scriptable 유지
- 시점: +349px 델타 → 정확히 90.0도 회전, 몸통 정렬도 1.000
- 이동: 전진 1초 12.6스터드, 카메라 전방 정렬도 1.000 (회전 후에도 1.000)
- 점프: 7.3스터드 상승
- 액션 로그: Interact/Jump Began·Ended 정상
- 회귀: Phase 0 전 항목 PASS (Remotes 6개, 부트 에러 0)

Known Issues:
- 실물 장치 입력은 이 환경에서 검증 불가 (NOT TESTED) — 실기기 확인 필요. 코드 경로는 브리지와 동일 dispatch라 위험도 낮음.
- 카메라가 Heartbeat 구동이라 렌더링 환경에서 1프레임 지연 가능 — Phase 15에서 PreRender 전환 검토.

Next:
- Phase 2 — 캐스팅 (RodDefinitions, FishingService 상태머신, Bobber 물리, 서버 검증)

## 2026-08-27 — Phase 2: Fishing Casting

Implemented:
- Shared/Definitions/RodDefinitions — Basic Rod (Forward 80, Vertical 40, MaxCharge 1.2s, 쿨다운 1s, 라인 150)
- RemoteManifest.Fishing — ChargeStart / CastRelease / StateChanged
- FishingService (서버) — 세션별 상태머신(Idle→Charging→BobberFlying→BobberFloating),
  차지 시간 서버 계측(클라 파워값 불신), 방향 인자 검증(타입/NaN/영벡터), 캐스트 쿨다운,
  찌 서버 소유(SetNetworkOwner nil), FishingZones AABB 수역 판정 + 수면 부유,
  부유 15초 타임아웃/킬플레인/최대 라인 거리 회수, PlayerRemoving 정리
- FishingController (클라) — PrimaryAction 홀드→ChargeStart, 릴리스→CastRelease(카메라 방향), 상태 로그
- Workspace.FishingZones.TestPond — 테스트 수역 (120×6×80, 수면 y=2, 스폰 남쪽)

Fixed during verification:
- ChargeStart가 쿨다운 검사 전에 찌를 회수해 "쿨다운 중 재차지 시도가 찌만 날리는" 사고 →
  쿨다운 검사를 최우선으로 이동 (수정 후 재검증 PASS)
- Studio측 FishingController 로그 문자열 오타(냚시→낚시)

Verified (Play 모드, 2026-08-27):
- 풀 캐스트 경로 2회: 조준(브리지 Look) → 차지 → 릴리스 → 비행 → 착수 (찌 위치 y=2.00 정확)
- 상태 전이 서버/클라 로그 일치, 런타임 에러 0
- 악용 거부: CastRelease 스팸, 문자열/영벡터/NaN/nil 인자, ChargeStart 연타 — 찌 중복 생성 0
- 부유 타임아웃 15초 회수 확인
- 회귀: Phase 0 (Remotes 6+3), Phase 1 (눈 오차 0.000, 이동 8.1스터드) PASS

Known Issues:
- 라인 최대거리 회수는 사거리 문제로 미검증 (Phase 4에서)
- 낚싯대 시각 모델/뷰모델 없음 (의도적 — 게임필 우선, 아트는 후순위)

Next:
- Phase 3 — Fish AI (FishDefinitions, 서버 스폰/스티어링, 상태머신 Swimming/Interested/Biting)

## 2026-08-27 — Phase 3: Fish AI

Implemented:
- Shared/Definitions/FishDefinitions — MVP 5종 (TinyFin/Rockfish/BlueClaw/LongEel + GoldenTinyFin 희귀),
  spec 데이터 형태(BaseValue, SpawnWeight, Bite MinWait/MaxWait, Movement, Fishing, Physics, Appearance)
- FishService (서버) — 존 어트리뷰트(FishPopulation) 기반 스폰, GUID FishId,
  상태머신 Swimming(랜덤워크 스티어링+깊이 선호+경계 선회)/Interested(찌 접근 1.6배속)/Biting(0.4~1.2초 창),
  찌별 입질 예약(가중치 후보 선택 + 종별 MinWait~MaxWait), 도주 후 5초 재입질 쿨다운
- FishingService 연동 API — GetFloatingBobbers / NotifyBiteStart / NotifyBiteEnd, 세션에 "Biting" 상태 추가
- LOD: 물고기는 전부 Anchored + CFrame 갱신만 (물리 시뮬레이션 0마리, 성능 예산 <40 충족)

Verified (Play 모드, 2026-08-27):
- 스폰 8마리 전부 존 안, 3초 배회 후에도 존 이탈 0
- 캐스트 4초 만에 풀 사이클: 관심 → 접근 → 입질 시작(세션 Biting) → 창 만료 도주(세션 BobberFloating) → 재입질 → 15초 타임아웃 회수
- 입질 중 찌 회수 엣지: 물고기 Swimming 복귀, no-op NotifyBiteEnd 안전
- 서버·클라 상태 로그 완전 일치, 런타임 에러 0
- 회귀: Phase 0/1/2 PASS (부트, 캐스팅, 이동/카메라)

Known Issues:
- LongEel(MaxWait 11초) 선택 시 입질 전에 15초 부유 타임아웃과 겹칠 수 있음 — Phase 4에서 타임아웃/대기 밸런스 조정
- 물고기 시각은 단색 블록 플레이스홀더 (아트는 후순위)

Next:
- Phase 4 — Hook/Reel (입질 창 내 PrimaryAction=후킹, Hooked 상태, 릴링/텐션, 물고기 육지 끌어내기)

## 2026-08-27 — Phase 4: Hook and Reel

Implemented:
- Fishing 리모트 4종 추가: HookAttempt / ReelStart / ReelStop (C→S), TensionChanged (S→C)
- FishingService — Hooked 세션 상태, 후킹 판정(Biting 창 안에서만), 릴 입력, 텐션 0~100 누적·전송(0.1초 간격),
  100 도달 시 LineSnap 세션 정리, 사망(PlayerDown)·라인 초과·캐스트 실패(MissedWater) 자동 회수
- FishService — Hooked 몸싸움: 릴링 시 견인(REEL_SPEED × (1-ReelResistance)), 미릴링 시 도주(Speed × FightStrength),
  주기적 서지(릴 25% 감속 + 텐션 2.2배)로 밀당 리듬, 착지 판정(플레이어 7스터드 이내 또는 존 이탈) 후 지면 레이캐스트 배치
- 순환 require 회피: FishService가 FishingService에 핸들러 등록(SetHookHandler/SetFishReleaseHandler),
  역방향 통지는 IsReeling/AddTension/NotifyLanded/NotifyFishEscaped 공개 API로만
- FishingController — 상태별 입력 라우팅(Idle=캐스트 / Biting·Floating=후킹 / Hooked=릴링),
  누른 시점의 의도를 기억해 뗄 때 처리(서버 상태 통지 지연에도 차지·릴링이 끊기지 않음),
  후킹 성공 시 버튼을 계속 쥐고 있으면 자동으로 릴링 시작, 텐션 밴드 로그

Fixed during verification (테스트가 잡아낸 실제 버그 2건):
1. 육지에 떨어진 찌가 BobberFlying에 영원히 머물러 세션이 갇힘 → CAST_FLIGHT_TIMEOUT 6초 자동 회수(MissedWater)
2. Hooked 상태에서 릴을 놓으면 탈출 수단이 없어 세션이 영구히 갇힘 → HOOK_SLACK_LIMIT 12초 슬랙 누적 시
   물고기가 라인을 끊고 도주. 무한 갇힘을 막으면서 "포기하려면 릴을 놓고 기다린다"는 자연스러운 규칙도 됨
- 부수: 입질 대기 최댓값(LongEel 11초)과 겹치던 부유 타임아웃 15초 → 30초로 상향 (Phase 3 Known Issue 해소)

Verified (Play 모드, 2026-08-27):
- 풀 루프 3회 성공: 캐스트 → 입질 → 후킹 → 릴링 → 착지 (물 밖 지면 y=1.5, 플레이어 2.5스터드, 찌 회수)
- 텐션: 릴링 2초에 58 상승, 정지 1초에 21로 감소, Safe→Warning→Danger 밴드 전환 로그
- 라인 끊김: 릴링하며 후퇴 → 텐션 100 → LineSnap → 물고기 Swimming 복귀
- 슬랙 도주 12초, MissedWater 6초, PlayerDown 즉시 회수 전부 확인
- 악용: 리모트 32회 스팸 + 잘못된 인자(문자열/테이블) → 전부 무시, 에러 0
- 회귀: Phase 0~3 PASS (Remotes 6+7, 눈오차 0.000, 이동 8.1스터드, 물고기 8마리 존 유지)

Known Issues:
- 텐션 HUD 없음. 현재는 로그로만 확인 가능 — 사람이 실제로 플레이하려면 필수라 다음 작업 1순위.
- 물고기 시각은 단색 블록, 낚싯줄(Beam) 없음 (아트/연출 후순위)
- 라인 최대거리 전용 테스트 케이스 미작성 (후퇴 중 발동은 관측)

Next:
- Phase 4.5 — 최소 HUD (텐션 바 + 입질 프롬프트). 텐션은 게임 필의 핵심이라 Phase 5 전에 붙인다.
- Phase 5 — 착지 물고기 플로핑 물리

## 2026-08-27 — Phase 4.5: 최소 HUD

Implemented:
- UIController — GameUI를 코드로 생성한다. .rbxl은 버전 관리 대상이 아니라 인스턴스로 두면
  저장소에 남지 않기 때문. 구성: Reticle(1인칭 조준점), BitePrompt("!" + 스케일 펄스),
  Hint(상태별 한 줄), TensionBar(+Fill)
- 텐션 바: Hooked일 때만 표시, 서버가 0.1초 간격으로 보내는 값을 Heartbeat 보간으로 부드럽게 추종,
  Safe/Warning(50+)/Danger(80+) 색 전환, 세션 종료 시 숨김·리셋
- FishingController에 StateChanged/TensionChanged 시그널 추가 (모듈 스코프 생성이라 기동 순서 무관)
- ResetOnSpawn=false로 리스폰에도 HUD 유지
- Debug 모드일 때 GameUI에 DebugTension 어트리뷰트를 써서 렌더링 없는 환경에서도 값 검증 가능

Verified (Play 모드, 2026-08-27):
- HUD 트리 4요소 생성, 상태별 힌트 전환 전부 확인
- 입질 프롬프트 표시/숨김, 텐션 바 Fill 0 → 0.95, Safe→Warning→Danger 색 전환 전부 관측
- 리스폰 후 HUD 유지, 한글 문자열 무결성 확인
- 회귀: Phase 0(리모트 6+7), 1(눈오차 0.000, 이동 8.3), 3(물고기 8마리), 4(후킹→착지, 후킹→라인끊김) PASS
- 런타임 에러 0

Known Issues:
- 실제 화면 렌더링은 이 환경에서 확인 불가 (NOT TESTED). 레이아웃/가독성은 실기기 확인 필요.
- Cash/보유 아이템 표시는 Phase 8~9에서 인벤토리·경제와 함께 붙인다.
- 낚싯줄(Beam), 낚싯대 뷰모델 없음 (연출 후순위)

Next:
- Phase 5 — 착지 물고기 플로핑 물리

## 2026-08-27 — Phase 5: Landed Fish Physics

Implemented:
- beginFlopping — Landed 전이 시 물리 활성화. 정의된 Mass가 실제 물리 질량이 되도록 부피에서 밀도를 역산
  (Roblox 허용 범위 클램프). CanCollide/CanQuery 활성, 네트워크 소유권은 서버 고정(보상 물체, 스펙 §44)
- stepLanded — FlopIntervalMin~Max 주기로 임펄스(위 + 랜덤 수평 기울기) + 각임펄스,
  선/각속도 클램프, 킬플레인 이하 시 파괴

튜닝 과정 (측정 → 조정 → 재측정 3회):
1차: 이동 0.82스터드, 점프 0.27 — FlopPower를 그대로 delta-v로 쓰니 중력 대비 너무 작아 제자리 진동만 함.
     → FLOP_IMPULSE_SCALE 2.2 도입(종별 차이는 데이터가 그대로 유지), 마찰 0.6→0.3, 탄성 0.35→0.45
2차: 이동 10.7 / 점프 2.67로 개선. 그러나 각속도 46.4가 한계 25 초과.
     스핀 계수를 0.18→0.09로 절반 줄였는데 최대치는 오히려 57로 상승 →
     각속도의 주된 출처가 임펄스가 아니라 지면 충돌임을 확인.
3차: 근거 없이 낮았던 각속도 상한을 25→60으로 재설정. 클램프는 폭주 방지용이지 움직임 억제용이 아니라는
     원칙을 주석에 명시. 결과: 600프레임 중 초과 1프레임(0.17%)만 남음.

Verified (Play 모드, 2026-08-27):
- 2마리 연속 포획 후 동시 플로핑: 이동 8.6/13.6, 점프 1.41/2.28, 회전 171/178도
- 질량 정확도 (Rockfish 2.50, TinyFin 1.00), 서버 소유권 유지
- 맵 관통·킬플레인 도달 없음, 물리 물고기 2 / 예산 40, 나머지 Anchored 유지
- 회귀: Phase 0(리모트 6+7), 1(눈오차 0.000, 이동 8.1), 3(Swimming 6마리 전원 존 안),
  4(후킹→착지 2회), 4.5(HUD 정상) PASS, 런타임 에러 0

Known Issues:
- 각속도 클램프의 1프레임 지연 (원리적 한계, 관통·폭주로 이어지지 않음)
- 퍼덕이던 물고기가 수역 XZ 영역까지 굴러갈 수 있다. 지금은 아래가 Baseplate라 회수 가능하지만,
  실제 지형이 들어오면 물에 빠져 회수 불가가 될 수 있다 → Phase 6(잡기) 또는 아트 단계에서 재평가.
- 40마리 규모 동시 플로핑 성능 미검증 (Phase 8에서 월드 회수 로직이 생긴 뒤 재평가)
- 물고기 시각은 단색 블록 (아트 후순위)

Next:
- Phase 6 — Grab/Throw (AlignPosition/AlignOrientation으로 들고 던지기)

## 2026-08-27 — Phase 6: Grab and Throw

Implemented:
- Interaction 리모트 5종: GrabRequest / DropRequest / ThrowCharge / ThrowRelease (C→S), CarryChanged (S→C)
- CarryService (신규) — 물리 제약과 입력 검증만 소유. 거리(12)·시야(레이캐스트)·대상 유형·쿨다운 검증,
  AlignPosition + AlignOrientation으로 손 앞에 매달고(완전 Weld 금지, 스펙 §21),
  던지기 파워는 서버가 홀드 시간으로 계측, 사망·퇴장·대상 소멸 시 자동 해제
- FishService — Carried / Thrown 상태 추가. fish.carrier로 단일 소유를 강제해 한 물고기가
  두 명에게 잡히는 것을 원천 차단(중복 보상 방지). TryGrab / ReleaseCarry / GetDisplayName API 제공
- 들려 있는 동안에도 퍼덕임 임펄스를 계속 준다(CARRY_FLOP_SCALE 0.55) — 제약과 싸우면서
  손 안에서 버둥거리는 느낌이 나온다. 측정값 0.5초에 1.26스터드 흔들림.
- InteractionController (신규) — 대상 선택과 입력만. Carrying 상태를 노출해
  FishingController가 운반 중에는 좌클릭을 양보한다(같은 버튼, 다른 의미)
- UIController — 운반 중 힌트 전환

Fixed during verification (테스트가 잡아낸 조작 문제 2건):
1. 발치의 물고기를 못 집음. 눈높이 1.5에서 지면의 물고기를 보는 각도가 5스터드 거리에서도 41도라
   40도 조준 원뿔을 벗어났다 → 원뿔 55도로 확대 + 7스터드 이내는 조준 무관하게 집히도록.
   퍼덕이며 돌아다니는 작은 물체를 픽셀 단위로 조준하게 하는 것 자체가 잘못된 요구였다.
2. 서버 시야 검증이 지면에 붙은 물고기를 가려진 것으로 판정. 비스듬히 보면 바닥이 먼저 맞기 때문 →
   맞은 지점이 대상 2스터드 이내면 통과. 벽 뒤 물체는 여전히 걸러진다.

Verified (Play 모드, 2026-08-27):
- 전체 경로: 캐스트 → 입질 → 후킹 → 릴링 → 착지 → 접근 → E로 잡기 → 던지기(26.5스터드) → Landed 복귀
- 던지기 파워 계측 정확 (풀차지 1.00 → 속도 95)
- 악용 4종(잘못된 인자, 79스터드 원거리, 빈손 리모트 40회, 중복 잡기 20회) 전부 차단
- 사망 시 제약·어태치먼트 누수 0
- 회귀: Phase 0(리모트 6/7/5), 1(눈오차 0.000, 이동 8.2), 3·5(물고기 상태 정상), 4.5(HUD) PASS
- 런타임 에러 0

Known Issues:
- 두 플레이어 동시 잡기 경합은 미검증 (멀티클라이언트 불가). 서버가 단일 carrier로 막고 있으나 Phase 13에서 확인 필요.
- 운반 물체의 네트워크 소유권은 서버 유지. 실기기 지연 환경에서 손 안 물고기가 둔하게 느껴질 수 있다 →
  실기기 체감 후 필요하면 소유권 이양 + 위치/속도 검증 추가 (스펙 §44).
- 낚싯줄·낚싯대 시각 요소 여전히 없음 (아트 후순위)

Next:
- Phase 7 — Combat (Paddle / Spring Glove / Harpoon, 서버 쿨다운·사거리·대상 검증)

## 2026-08-27 — Phase 7: Loadout and Combat

전투 전에 장착 시스템이 필요했다. "낚싯대를 들었는지"를 클라이언트만 알면 서버 권위가 깨지므로
LoadoutService를 먼저 만들고(7a), 그 위에 전투를 올렸다(7b).

Implemented (7a 장착):
- ToolDefinitions — Basic Rod / Paddle / Spring Glove / Harpoon. Kind가 좌클릭의 의미를 결정한다
- LoadoutService — 소유 목록과 장착 상태의 단일 진실. 미소유·미정의 도구 장착 거부.
  Phase 10에서 상점이 소유 목록을 채우고, Phase 14에서 저장 대상이 된다
- Inventory 리모트: Equip / EquipChanged
- FishingService — 캐스트 전 낚싯대 장착 확인, 낚시 중 도구를 바꾸면 세션 포기(Unequipped)
- LoadoutController(숫자키), UIController에 보유 아이템 표시(스펙 §39의 Held Item)

Implemented (7b 전투):
- Combat 리모트: RequestAttack(origin, direction) / AttackResult.
  도구는 서버가 장착 상태에서 읽고 데미지는 정의에서만 읽는다 — 클라이언트 수치는 어디에도 들어오지 않는다
- CombatService — 인자·장착·소유·쿨다운·origin 표류·사거리·대상 상태 검증 후 데미지·넉백 적용
- FishService — Combat.Health, 피격 시 0.8초 스턴(퍼덕임 중지), HP 0에서 Defeated(색 45% 어둡게)
- 넉백은 임펄스로. Spring Glove는 데미지 10에 넉백 115로 "날려 보내는 도구" 정체성을 가진다

Fixed during verification (테스트가 잡은 문제 3건):
1. 근접 공격이 발치의 물고기를 못 맞힘 — 잡기에서 겪은 것과 동일한 각도 문제.
   근접 무기는 사거리의 70% 이내면 조준 무관하게 맞도록 (휘두르는 무기에 정밀 조준을 요구하는 것 자체가 틀렸다)
2. Spring Glove 사거리 7이 실전에서 무용 — 퍼덕이며 도망가는 표적에 닿지 않는다. 8.5로 상향(Paddle 9보다는 짧게)
3. Harpoon이 순수 레이캐스트라 움직이는 작은 물고기를 사실상 못 맞힘 —
   좁은 원뿔(8도) 판정 + 별도 벽 차단 검사로 변경. 조준은 여전히 필요하되 픽셀 단위는 아니게
- 부수: Studio 반영 시 한글 음절 깨짐 2건 교정("공공"→"공격, "피겵"→"맞음")

Verified (Play 모드, 2026-08-27):
- 장착 전환 4슬롯, 악용 4종 거부, 낚시 중 해제 시 세션 포기 후 복귀 정상
- Paddle 1타 제압 + 넉백 5.1 / Spring Glove 넉백 31.8(6배) / Harpoon 31.7스터드 원거리 1타 제압
- 악용 4종(스팸 20회, 잘못된 인자, 조작 origin, 낚싯대 장착 중 공격) 전부 차단
- 회귀: Phase 0(리모트 6/7/5/2/2), 1(눈오차 0.000), 3~6(물고기 상태·HUD) PASS, 런타임 에러 0

Known Issues:
- 벽 너머 공격 차단은 테스트 맵에 가림막이 없어 미검증 (코드는 있음)
- 도구 시각 모델 없음 — 손에 아무것도 안 들린다 (아트 후순위)
- 제압된 물고기는 월드에 계속 남는다. Phase 8 인벤토리가 회수를 맡는다
- 트릭 시스템(스펙 §25, 던진 물고기로 다른 물고기 맞히기 등)은 미구현 — Phase 9 경제와 함께

Next:
- Phase 8 — Inventory (물고기 4칸, 서버 고유 ID, 월드↔인벤토리 단일 소유 보장)

## 2026-08-27 — Phase 8: Inventory

스펙이 명시적으로 금지하는 것은 "같은 보상 물고기가 월드와 인벤토리에 동시에 존재하는 것"이다.
그래서 InventoryService는 물고기를 직접 만들거나 지우지 않고, FishService의 두 함수만 통해 소유권을 옮긴다.

Implemented:
- Inventory 리모트 3종 추가: StoreRequest / DropFromInventory / InventoryChanged
- FishService.ConsumeForInventory — Defeated 상태이고 남이 들고 있지 않을 때만 회수.
  fishes 테이블에서 먼저 지운 뒤 파트를 파괴해, 같은 프레임의 중복 요청이 같은 물고기를 두 번 가져갈 수 없다
- FishService.SpawnFromRecord — 같은 FishId로 월드에 되돌린다. 이미 월드에 그 Id가 있으면 거부(복제 방지)
- InventoryService — 4칸, 저장은 들고 있는 물고기 우선 → 없으면 12스터드 내 제압된 물고기.
  꺼낼 때는 슬롯을 먼저 비우고 스폰이 실패하면 되돌린다(물고기를 잃지 않게)
- CarryService.GetCarriedFishId / ForceRelease — 파트 파괴 전에 제약을 걷어내기 위한 연동
- 입력 F(Store), InventoryController, HUD 좌하단 가방 한 줄 표시

Verified (Play 모드, 2026-08-27):
- 전체 경로: 낚시 → 착지 → Paddle 제압 → 접근 → F 저장 (슬롯 1/4, 월드 8→7, 해당 Id 월드 0개)
- 꺼내기: 같은 FishId로 정확히 1개 복귀
- 악용: 중복 저장 10회 증가 없음, 잘못된 인덱스 꺼내기 8회 복제 없음
- 저장 범위: 거리 20.8 거부 → 5.4 접근 후 성공 (넉백으로 날아간 물고기를 주우러 가는 것은 의도된 흐름)
- 사망·리스폰 후 가방 유지
- 회귀: Phase 0~7 PASS, 런타임 에러 0

테스트 하네스에서 배운 것:
- exec VM에서 `require(ServerScriptService.Services.X)`로 서버 상태를 조회하면 안 된다.
  별도 require 캐시라 빈 인스턴스를 받아 "가방 0"으로 오진했다. 복제되는 것(어트리뷰트/Workspace/HUD)으로 확인할 것.

Known Issues:
- 가방 4칸 초과 거부 미검증 (물고기 4마리 포획 시간 문제). Phase 9에서 함께 검증
- 저장된 물고기의 크기·트릭 배수 등 가치 계산에 필요한 값은 아직 기록하지 않는다.
  FishRecord에 자리를 남겨 뒀고 Phase 9 판매에서 채운다
- 두 플레이어 동시 저장 경합 미검증 (멀티클라이언트 불가) — Phase 13

Next:
- Phase 9 — Sell/Economy (Sell Station, 원자적 판매, Shells 통화, 트릭 배수 자리)

## 2026-08-27 — Phase 9: Sell and Economy

Implemented:
- WorldDefinitions + WorldService — 월드 배치물을 코드로 정의하고 기동 시 생성.
  기존에 TestPond가 .rbxl에만 있어 저장소에서 재현할 수 없던 문제를 함께 해결했다.
  FishService가 Start에서 존을 읽으므로 WorldService는 Init에서 만든다(이름 오름차순상 Start는 너무 늦다)
- Economy 리모트 3종: SellRequest / SellResult / CashChanged
- EconomyService — 스펙 §32 순서를 그대로: 검증 → 가치 계산 → 아이템 제거 → 현금 지급 → 거래 기록.
  InventoryService.TakeSlot이 슬롯을 먼저 비우므로 같은 물고기를 두 번 팔 수 없다
- computeValue를 한 곳에 모아 트릭 배수·변종 배수가 붙을 자리를 남겨 뒀다 (스펙 §25~26)
- 입력 R(Sell, 전부 판매), EconomyController(판매대 근접 감지), HUD 좌상단 Cash + 판매 힌트

Verified (Play 모드, 2026-08-27):
- **스펙 §50 수용 루트 전 구간 완주** (보스 이전): Spawn → Rod → Cast → Bite → Hook → Reel →
  Land → Flop → Grab → Defeat → Store → Sell → Cash. 3회 반복, 끊김 없음
- 판매액 정확: Tiny Fin 8 × 2마리 = 8 → 24 Shells
- 거리 검증(21 거부 / 9.5 성공), 빈 가방 스팸 15회, 잘못된 슬롯 인자 5종 전부 차단
- WorldService 멱등성: 이미 있는 TestPond는 재생성하지 않음
- 회귀: Phase 0~8 PASS, 런타임 에러 0

Known Issues:
- 트릭 시스템(스펙 §25) 미구현. computeValue에 자리만 있고 배수는 항상 1이다
- 변종(Large/Golden 등, 스펙 §27) 미구현 — GoldenTinyFin은 별도 종으로만 존재
- 가방 4칸 초과 거부 여전히 미검증 (물고기 4마리 포획 시간). Phase 10에서 확인
- 판매 UI가 스펙 §32의 내역 표시(Base/배수/합계) 없이 로그와 합계만 있다

Next:
- Phase 10 — Equipment Shop (Heavy Rod 구매, Shells 소비, 소유 목록 갱신)

## 2026-08-27 — Phase 10: Equipment Shop

Implemented:
- RodDefinitions에 HeavyRod — 더 멀리 던지고(Forward 80→125) 더 강하게 감지만(ReelPower 1→1.35)
  캐스트가 느리다(쿨다운 1.0→1.35). 트레이드오프가 있어야 선택이 의미를 갖는다
- RodDefinition.ReelPower 도입 → FishingService.GetReelPower로 노출, FishService의 릴 속도에 곱한다
- ShopDefinitions — 품목과 가격. 가격은 서버만 신뢰하고 클라이언트는 표시용으로만 읽는다
- Economy 리모트에 PurchaseRequest / PurchaseResult 추가
- EconomyService.onPurchaseRequest — 판매와 같은 원칙으로 **차감 먼저, 지급 나중**.
  Grant가 false(이미 소유)면 차감을 되돌린다
- LoadoutService.Grant — 소유권을 늘리는 유일한 경로. EquipChanged에 소유 목록을 함께 실어
  클라이언트가 상점에서 "이미 가진 것"을 걸러낼 수 있게 했다
- WorldDefinitions에 ShopStation 추가, 입력 G(Buy)와 숫자키 5(슬롯5) 추가

Fixed during verification (테스트가 잡은 실제 결함 1건):
- **물고기 고갈**: 8마리를 다 잡으면 수역이 비어 게임이 멈춘다. 리스폰이 아예 없었다.
  → FishService.restock: 8초 간격으로 수역별 개체수를 확인해 목표(FishPopulation)보다 적으면 한 마리 보충.
  Landed 이후 상태는 "이미 잡힌 것"으로 보고 개체수에 세지 않는다.
- 밸런스: Heavy Rod 가격 80 → 60. 한 사이클 40초, Tiny Fin 8 Shells 기준으로 80이면
  스펙 §7이 요구하는 "5~8분에 첫 장비 구매" 리듬을 넘긴다

Verified (Play 모드, 2026-08-27):
- **스펙 §50 수용 루트에 Buy Heavy Rod 단계 추가 완주**: 물고기 7마리를 실제로 낚아
  62 Shells를 벌고 60에 구매(잔액 2), 장착 후 캐스트 거리 36.6 → 70.7스터드 실측
- 가방 4칸 초과 거부 확인 (Phase 8~9에서 미검증으로 남겼던 항목):
  5번째 저장이 거부되고 물고기는 월드에 그대로 남는다 — 손실 없음
- 물고기 리스폰: 3마리 제거 후 26초 만에 8마리 복구
- 악용: 구매 스팸 10회, 잘못된 품목 4종, 중복 구매 9회, 잔액 부족, 미소유 장착 전부 차단
- 판매액 누적 정확: 39(8×3+15) → 85 → 별도 세션 38 → 54 → 62
- 회귀: Phase 0~9 PASS, 런타임 에러 0

테스트 하네스에서 배운 것:
- 구매처럼 자원 축적이 필요한 검증은 exec VM에서 서버 상태를 조작할 수 없으므로
  실제로 게임을 플레이해 벌어야 한다. 낚시~판매 루프를 `_G` 헬퍼로 만들어 반복 호출했다.
- 저장 단계는 넉백으로 물고기가 멀어져 첫 시도가 실패할 수 있다. 재시도 루프가 필요하다
  (파트가 파괴되었는지로 성공을 판정).

Known Issues:
- 트릭 시스템(스펙 §25) 여전히 미구현. computeValue에 자리만 있다
- 도구·낚싯대 시각 모델 없음 (아트 후순위)
- 상점 UI가 목록이 아니라 "다음 품목 하나"만 제안한다. 품목이 늘면 목록 UI가 필요하다

Next:
- Phase 11 — Quests (스펙 §33의 QuestDefinition 기반 범용 엔진, 퀘스트 3개)

## 2026-08-27 — Phase 11: Quests

스펙 §33은 "퀘스트마다 커스텀 스크립트를 만들지 말 것"을 명시한다.
그래서 다른 서비스가 QuestService를 호출하는 대신, QuestService가 그들의 이벤트를 구독하는 구조로 만들었다.
FishService와 EconomyService는 퀘스트의 존재를 전혀 모른다.

Implemented:
- QuestDefinitions — { Id, Order, DisplayName, Objective, Type, Target, Amount, Reward }.
  새 퀘스트는 여기 한 줄, 새 조건 종류는 QuestService에 구독 한 줄이면 된다
- 게임플레이 이벤트(Signal) 노출:
  FishService.FishCaught / FishService.FishDefeated / EconomyService.FishSold
- FishService.ApplyDamage에 attacker 인자 추가 — 누가 제압했는지 알아야 퀘스트에 반영된다
- EconomyService.AddCash — 판매 외의 경로로 통화를 지급하는 유일한 API (퀘스트 보상)
- QuestService — 진행도 누적, 완료 시 보상. **완료 플래그를 보상보다 먼저 세워** 중복 지급을 구조적으로 막는다.
  전부 완료되면 AllCompleted 시그널을 낸다 (Phase 12 보스 해금이 구독할 자리)
- Quest 리모트 2종(QuestChanged / QuestCompleted), QuestController, HUD 목표 한 줄 + 완료 토스트

MVP 퀘스트 3개: FirstCatch(낚기 1, 20 Shells) → Bruiser(제압 3, 30) → Fishmonger(판매 5, 40)

Verified (Play 모드, 2026-08-27):
- 3개 순차 완료: 목표가 자동으로 다음 퀘스트로 전환, 보상 20 → 50 → 130 Shells 누적
- 진행도 정확: Bruiser 1/3 → 2/3 → 완료, Fishmonger 3/5 → 완료
- FirstCatch는 제압하지 않아도 "낚아 올린" 시점에 완료 (Catch와 Defeat가 별개 이벤트임을 확인)
- **중복 보상 방지**: 전부 완료 후 추가 사이클 — 판매액 15만 증가, 보상 재지급 없음
- 완료 토스트 표시 후 자동 소멸
- 회귀: Phase 0~10 PASS, 런타임 에러 0

Fixed during verification:
- Studio에 반영된 한글이 "퀘스트"가 아니라 "퀵스트"로 들어가 있었다.
  MCP 깨짐이 아니라 내가 이스케이프를 U+D035(퀵)로 잘못 쓴 것이었다 (퀘는 U+D018).
  이후로는 한글 이스케이프를 쓸 때 코드포인트를 확인하거나 script_read로 원문을 대조할 것.

Known Issues:
- 퀘스트 진행도가 저장되지 않는다 (서버 재시작 시 초기화) — Phase 14
- 스펙 §33의 나머지 조건(Discover / Deliver / Explore / Trick / Boss)은 해당 시스템이 없어 미구현.
  추가는 QuestService에 구독 한 줄이면 되도록 설계해 뒀다
- 퀘스트 목록 UI 없음 (현재 목표 한 줄만). 퀘스트가 늘면 필요하다

Next:
- Phase 12 — Boss (Shellback: 돌진 → 지형 충돌 → 기절 → 공격 기회, 스펙 §34)

## 2026-08-27 — Phase 12: Boss (Shellback)

스펙 §34는 보스가 "HP만 높은 물고기가 아니라 하나의 물리 기믹"을 가질 것을 요구한다.
Shellback의 공략은 HP를 깎는 것이 아니라 **돌진을 유도해 바위에 부딪히게 만드는 것**이고,
그래서 Stunned 상태에서만 데미지가 들어간다.

Implemented:
- CombatService를 provider 등록 구조로 일반화 — 물고기든 보스든 "때릴 수 있는 것"을 등록한다.
  CombatService는 무엇이 등록되는지 모르고, FishService/BossService가 각자 자신을 등록한다.
  덕분에 CombatService의 FishService 직접 의존이 사라졌다(순환 require도 함께 해소)
- BossDefinitions — Shellback (HP 300, 아레나 중심·반경, 바위 3개, 상태별 지속시간, 보상 250)
- BossService — 상태 머신 Idle → Target → Charge → Impact → Stunned → Recover → Defeated.
  Target 구간이 회피 준비 시간이고, 돌진 방향은 시작 시점에 고정되어 옆으로 피할 수 있다.
  QuestService.AllCompleted를 구독해 해금하고, 처치 플래그를 보상보다 먼저 세워 중복 지급을 막는다
- Combat.BossChanged 리모트 + BossController + HUD 상단 체력바(기절 시 색·문구 전환)
- Debug 모드 전용 DebugBossBridge — 보스는 퀘스트 3개를 끝내야 생성되므로 반복 검증이 너무 느렸다.
  DebugInputBridge와 같은 패턴으로 강제 생성/제거를 노출했다

Fixed during verification (테스트가 잡은 실제 결함 5건):
1. **플레이어 감지를 아레나 중앙 기준으로 재서**, 보스가 경계까지 돌진해 나온 뒤 바로 옆(7스터드)의
   플레이어를 무시했다 → 보스 자신 기준(DETECT_RANGE 60)으로 변경
2. **보스가 경계에 갇혀 모든 돌진이 즉시 무효화**됐다(기믹 자체가 작동 안 함) →
   Idle 중 중앙으로 복귀하는 로직 + 경계 도달 시 위치 클램프 추가
3. ROCK_HIT_LOOKAHEAD 7이 커서 **보스가 바위에서 6스터드 떨어진 채 멈췄다**(부딪힌 것처럼 보이지 않고
   기절한 보스까지 달려가는 거리도 늘어남) → 1.5로 줄여 간격 0.8스터드
4. **기절 4.5초가 접근 시간에 다 소모되어 공격 기회가 실재하지 않았다** →
   바위 유도 구조상 플레이어는 항상 보스 반대편에 있으므로 이동 시간을 감안해 7초로
5. **근접 무기가 큰 보스에 영원히 닿지 않았다** — 사거리를 파트 중심까지 재면
   보스 반지름 6.5 + 캐릭터 반지름 때문에 표면에 붙어도 Paddle 사거리 9를 넘는다 →
   CombatService의 거리 판정을 **표면 거리**로 변경 (물고기는 작아 영향 없음)
- 부수: nearestPlayerInArena → nearestPlayer 치환이 호출부 2곳을 놓쳐 Heartbeat가 매 프레임 에러.
  replace_all 적용 후에는 script_grep으로 잔여 참조를 확인할 것

Verified (Play 모드, 2026-08-27):
- 해금: 퀘스트 3개 완료 시 생성, 미완료 시 미생성
- 상태 사이클 3회 이상 관측, 바위 충돌 간격 0.8스터드
- 비기절 상태 공격 → 명중 0 / 기절 중 12회 타격 전부 명중 (300 → 36)
- 처치: 보상 250 Shells, 보스바 숨김, 파트 제거, 재생성 시 초기화
- 넉백: 속도 75로 46.5스터드 밀려나되 HP 100 유지 (스펙 §36 friendly physics)
- 회귀: Phase 0~11 PASS, 런타임 에러 0

공략 구조 확인:
테스트 과정 자체가 의도된 게임플레이를 증명했다 — 바위 뒤에서 유도해야 부딪히고,
그 바위가 시야·경로를 막으므로 기절 후 우회해서 접근해야 한다. 직선 접근은 바위에 막힌다.
"관찰 → 회피 → 물리 사고 → 공격 기회"가 실제로 위치 선정을 요구한다.

Known Issues:
- 보스 진행 플래그가 저장되지 않는다 (서버 재시작 시 초기화) — Phase 14
- 여러 플레이어 동시 보스전 미검증 (멀티클라이언트 불가) — Phase 13
- 보스는 단색 블록. 게 형태 모델·돌진 연출·충돌 FX 없음 (아트 후순위)
- 트릭 시스템(스펙 §25)은 여전히 미구현

Next:
- Phase 13 — Multiplayer hardening (스펙 §MULTIPLAYER TESTS의 동시성 시나리오)
- Phase 14 — Data persistence (DataStore, 버전 스키마, autosave, BindToClose)

## 2026-08-27 — Phase 14: Data Persistence

Implemented:
- `Shared/Config/DataSchema` — 저장 형태와 버전.
  `{ Version, Sections = { [섹션명] = 값 }, SessionLock = { JobId, At } }`.
  `Migrate`가 낮은 버전을 순차 적용하고, 없는 섹션은 그 섹션을 등록한 서비스의 Default로 채워진다.
  섹션 기반이라 새 기능이 생겨도 마이그레이션이 거의 필요 없다.
- `PlayerDataService` — **DataStore 직접 호출은 이 서비스에서만** (스펙 §45).
  다른 서비스는 `RegisterSection(name, { Default, Serialize, Apply })`만 부르고
  자기 데이터가 어떻게 저장되는지 모른다. QuestService가 Signal을 구독하는 것과 같은 방향의 의존성 역전이다.
  - 백엔드 추상화: `GetDataStore` + 실제 `GetAsync` 프로브가 모두 통과해야 DataStore를 쓰고,
    아니면 인메모리로 폴백한다. 어느 쪽이든 `updateWithRetry` 한 경로로 모인다.
  - 재시도: `UpdateAsync`를 pcall로 3회, 지수 백오프(0.5 → 1.0).
  - 세션 잠금: `SessionLock.JobId`가 다른 서버이고 90초 안이면 잠금을 빼앗지 않고
    읽기전용으로 진행한다 → 다른 서버의 데이터를 덮어쓰지 않는다.
  - autosave 60초(dirty 표시된 플레이어만), `PlayerRemoving` 저장 + 잠금 해제, `BindToClose` 전원 저장.
- 섹션 등록 5개 — EconomyService(Cash) / LoadoutService(Loadout) / QuestService(Quests) /
  BossService(Boss) / InventoryService(Inventory).
  `MarkDirty`는 각 서비스의 publish 경로에 붙여 두어, 값이 바뀌면 autosave 대상이 된다.
- Quests 섹션 Apply는 **완료 플래그를 먼저 복원한다**. 그러지 않으면 로드 직후의 진행 이벤트가
  이미 끝난 퀘스트를 다시 완료시켜 보상을 두 번 준다.
- Inventory 섹션은 FishId까지 저장한다. `SpawnFromRecord`가 Id로 중복 생성을 막기 때문에
  Id를 잃으면 그 보호가 사라진다.
- 테스트 하네스 `ServerStorage.DebugDataBridge` (Debug 전용):
  Save / Reload / Dump / DumpJson / Wipe / FailNext(n) / MakeOldVersion / Inject(json).
  이 환경에서는 재접속을 만들 수 없어, 저장·복원·마이그레이션·재시도를 확인할 다른 방법이 없다.

Fixed:
- **보스가 재접속마다 부활하고 보상을 다시 줬다 (무한 재화 획득)**.
  데이터 복원 시 Quests 섹션의 Apply가 `QuestService.AllCompleted`를 다시 발화시키고,
  BossService의 핸들러가 조건 없이 `spawnBoss`를 불렀다. 복원 자체는 정상 동작이므로
  버그는 "이미 처치했는지 보지 않은 것"이었다.
  수정: 생성은 `BossService.HasDefeated`로 막고, 보상은 기록을 세우기 **전에** 최초 처치인지 판단해 막는다.
  이 버그는 Phase 14에서 처치 기록을 저장하기 시작해서야 발현했다.
- `Reload` 하네스가 `load()`를 우회해 자체 읽기 로직을 갖고 있었다 → 마이그레이션과 잠금 처리가
  검증되지 않는다. `load(player)`를 그대로 부르게 고쳤다(같은 JobId라 잠금 충돌이 없다).
- 시작 로그가 "섹션 4개"로 잘못 나왔다. `PlayerDataService:Start`는 알파벳 순서상 QuestService보다
  먼저 돌아 그 시점엔 4개였다. 로그를 `task.defer` 안으로 옮겨 최종 개수(5개)를 보고하게 했다.
- Studio 사본의 한글 23곳이 깨져 있었다(서버스/갱습/준버/보룡/밖았지 등). 코드 골격 체크섬으로
  로컬 정본과 대조해 일괄 교정하고, 미사용 `RunService` require 1건과 포맷 불일치 2건도 정리했다.
  이제 6개 모듈 전부 코드 골격이 로컬과 바이트 단위로 일치한다.

Verified (Studio Play 모드, 2026-08-27) — 상세는 TESTS.md:
- 저장 → 상태 변경 → Reload: 저장 시점으로 정확히 복귀 (28 → 20 Shells, 가방 0/4 → 1/4)
- 로드 직후 퀘스트 보상 재지급 없음, 복원 뒤 재포획에도 재지급 없음
- 마이그레이션: v0 + Quests 섹션 삭제 → v1 승격, Quests만 Default로 복구, 나머지 보존
- 재시도: 실패 2회 주입 시 3번째에 성공(1.53s 백오프), 3회 주입 시 실패로 보고
- 로드 실패 → 읽기전용 → 이후 저장 거부 (정상 데이터 보호)
- 신규 플레이어(데이터 없음) → 전 섹션 Default
- 보스 재보상 차단 양방향 확인 (이미 처치 → 미생성·무보상 / 미처치 → 정상 생성)
- 스펙 §50 전 구간 회귀: 현금 0 → 320, Heavy Rod 구매, 퀘스트 3개, Shellback 처치,
  처치 직후 저장·복원까지 유지

Known Issues:
- 실제 DataStore는 미검증. 이 place가 발행되지 않아 PlaceId=0이고 접근이 거부된다(인메모리 폴백).
  발행 후 UpdateAsync 원자성·쓰기 한도·실제 재접속 복원을 확인해야 한다.
- BindToClose가 **접속 중인 플레이어를 저장**하는지는 미검증. Studio는 정지 시 플레이어를 먼저
  내보내므로 콜백 시점에 대상이 0명이다. 같은 `save()`를 호출하므로 경로는 퇴장 저장으로 검증됐다.
- 두 서버 동시 접속 시 세션 잠금은 미검증 (멀티 서버 불가) — Phase 13 항목과 함께 실기기에서.

Next:
- Phase 15 — Polish and optimization. 남은 미검증 항목(실기기 입력·UI, 40마리 퍼덕임 성능,
  벽 뒤 공격 차단)과 스펙 §41~44를 함께 본다.
