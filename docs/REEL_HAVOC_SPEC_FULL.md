# Reel Havoc
### Roblox Physics Fishing Co-op Game
**Working Title / Development Specification**

---

# 1. 프로젝트 목표

`How to Fish`에서 느껴지는 다음 핵심 경험을 Roblox 환경에 맞게 재해석한다.

> 낚시 → 물리적인 몸싸움 → 획득 → 판매 → 장비 강화 → 더 위험한 지역 → 보스

단순한 낚시 시뮬레이터가 아니라 **물리 기반 코미디 액션 어드벤처**를 목표로 한다.

게임의 가장 중요한 재미는 다음 세 가지다.

1. 물고기를 낚는 순간부터 예상하지 못한 일이 벌어진다.
2. 친구와 플레이하면 계획대로 되지 않는다.
3. 더 강한 장비를 얻으면서 점점 터무니없는 생물을 상대하게 된다.

---

# 2. IP 차별화 원칙

원작에서 참고할 것:

- 1인칭 낚시
- 물리 기반 물고기
- 낚시 + 액션
- 물고기 판매
- 장비 성장
- 희귀 개체
- 지역 진행
- 보스
- 협동 플레이
- 트릭 플레이에 대한 보상

직접 복제하지 않을 것:

- 원작 게임명
- 원작 캐릭터
- 원작 물고기 디자인
- 원작 섬 구조
- 원작 NPC
- 원작 퀘스트
- 원작 UI
- 원작 대사
- 원작 장비 모델
- 원작 텍스처
- 원작 고유 아이콘
- 원작 사운드
- 원작 스토리

---

# 3. 장르

**1인칭 물리 낚시 + 코옵 액션 + 수집 + 성장**

지원 인원:

- Solo
- 2~8 Player Co-op

초기 MVP 테스트:

- 1~4명

최종 서버:

- MaxPlayers = 8

---

# 4. 플랫폼

우선순위:

1. PC
2. 모바일
3. 게임패드

PC 조작을 먼저 완성하고 이후 ContextActionService를 통해 모바일/패드를 대응한다.

---

# 5. 세계관

플레이어들은 소형 해양조사선 **Minnow**를 타고 미지의 군도를 조사하던 중 폭풍으로 항로를 잃는다.

통신 장비가 파손되어 육지로 바로 돌아갈 수 없다.

각 섬에서 생물과 자원을 확보하여 돈과 부품을 얻고 배를 수리하면서 다음 해역으로 이동한다.

그러나 섬을 이동할수록 일반적인 해양 생물과 다른 이상한 생물들이 등장한다.

톤은 심각하지 않다.

전체적으로:

- 황당함
- 코미디
- 발견
- 친구와 난장판
- 예상 밖의 물리현상

이 중심이다.

---

# 6. 핵심 게임 루프

```text
탐색
 ↓
물고기 발견
 ↓
캐스팅
 ↓
입질
 ↓
릴링 / 물리 싸움
 ↓
물고기를 육지로 끌어냄
 ↓
물고기 제압
 ↓
획득
 ↓
판매 / 수집 / 퀘스트
 ↓
돈 획득
 ↓
낚싯대 / 장비 / 가방 강화
 ↓
새로운 생물 사냥
 ↓
지역 퀘스트
 ↓
보스
 ↓
다음 섬
```

한 사이클은 일반 물고기 기준 약:

**30초~2분**

을 목표로 한다.

---

# 7. First 10 Minutes

## 0:00~1:00

플레이어가 해변에서 시작.

NPC가 설명하지 않고 환경으로 목표를 알려준다.

화면:

```text
Find something useful.
```

부서진 보트 근처에서 Basic Rod 발견.

---

## 1:00~3:00

바닷속에 작은 물고기가 보인다.

조준하면:

```text
SMALL FINFISH
```

정도의 이름만 노출.

낚싯대를 사용한다.

---

## 3:00~5:00

첫 물고기를 육지로 끌어낸다.

물고기가 땅에서 격렬하게 퍼덕인다.

플레이어가 직접 잡거나 밀거나 도구로 기절시킨다.

첫 판매:

```text
+$14
```

---

## 5:00~8:00

첫 장비 구매.

예:

- Better Reel
- Fish Bag
- Wooden Paddle

---

## 8:00~10:00

평범하지 않은 생물 등장.

예:

**Angry Crab**

플레이어가 처음으로 물리 액션 + 낚시를 동시에 경험한다.

---

# 8. 플레이어 카메라

기본:

**First Person**

목표:

- 높은 몰입감
- 물고기가 카메라 앞에서 날아가는 재미
- 친구가 사고 치는 장면 강조
- 물리적 혼란을 가까이서 체험

설정:

```text
CameraMode = LockFirstPerson
FOV = 80
Sprint FOV = 86
```

다만 모바일 사용성을 고려해 추후 옵션으로 3인칭 허용 가능.

---

# 9. 그래픽 스타일

## 목표

Stylized Low-Poly 3D.

특징:

- 단순한 지오메트리
- 굵고 명확한 실루엣
- 작은 텍스처
- 재질보다 색상 중심
- 과장된 비율
- 지나치게 매끈하지 않은 모델
- 현실적인 PBR 최소화

피해야 할 것:

- Roblox 기본 블록 느낌
- 지나치게 깔끔한 simulator UI
- 사실적인 AAA 그래픽
- 과도한 네온
- anime UI
- 지나친 셀 셰이딩 외곽선

---

# 10. Environment Art

각 섬은 작은 샌드박스다.

약:

```text
220 × 220 studs
~
500 × 500 studs
```

정도로 구성한다.

모든 지역을 거대한 하나의 맵으로 만들 필요는 없다.

섬마다:

- Landmark 1개
- Fishing Area 2~4개
- Shop
- NPC 2~4명
- Secret 2개 이상
- Boss Area
- Boat Dock

구조를 가진다.

---

# 11. Island Progression

## Region 1 — Pinehook Island

분위기:

- 침엽수
- 작은 나무 오두막
- 돌 해변
- 낡은 부두

생물:

- Tiny Fin
- Rockfish
- Blue Claw
- Long Eel
- Rare Gold Fin

Boss:

**Shellback**

거대한 갑각류.

---

## Region 2 — Sunken Cove

분위기:

- 난파선
- 얕은 바다
- 동굴
- 모래섬

신규 요소:

- 수중 생물
- 독
- 공격적 물고기

Boss:

**Jawfish**

---

## Region 3 — Fog Marsh

분위기:

- 안개
- 늪
- 녹색 물
- 오래된 연구시설

신규:

- 야간 생물
- 미끼 종류
- 희귀 개체 증가

Boss:

**Balloon Fish**

---

## Region 4 — Blackwater

분위기:

- 거친 파도
- 절벽
- 깊은 바다

신규:

- 대형 낚싯대
- 배 낚시
- 초대형 생물

Boss:

**The Deep One**

---

# 12. Fishing System

낚시는 4단계로 구현한다.

## State 1 — AIM

플레이어가 낚싯대를 들고 있다.

카메라 중앙에 작은 reticle.

---

## State 2 — CAST

Mouse1 Hold:

```text
CastPower += dt
```

범위:

```text
0 ~ 1
```

Release:

```text
Velocity =
Camera.LookVector * ForwardPower
+ Vector3.yAxis * VerticalPower
```

미끼가 실제 포물선으로 날아간다.

---

# 13. Bobber System

찌는 실제 Physics Part를 사용하되 모든 게임 판정을 찌의 위치만으로 결정하지 않는다.

Server는 다음을 검증한다.

- Player와 찌 거리
- FishingZone 여부
- 사용중인 Rod
- Cast cooldown
- 최대 LineDistance

---

# 14. Bite System

서버가 낚시 구역의 FishTable을 기준으로 후보를 선택한다.

예:

```lua
{
    Id = "TinyFin",
    Weight = 55,
    MinWait = 2,
    MaxWait = 6
}
```

입질이 발생하면:

```text
FishState = Biting
```

UI:

```text
!
```

또는 낚싯대가 강하게 움직인다.

---

# 15. Hook Timing

입질 후:

```text
0.4 ~ 1.2초
```

사이에 입력.

성공:

```text
Hooked
```

실패:

```text
Escaped
```

---

# 16. Reel Physics

물고기와 낚싯대 사이에 RopeConstraint를 직접 게임 판정의 전부로 사용하지 않는다.

게임 로직:

```text
FishPosition
PlayerPosition
FishPullVector
RodStrength
ReelPower
LineTension
```

을 계산한다.

시각적으로는 RopeConstraint 또는 Beam을 사용할 수 있다.

---

# 17. Tension

```text
Tension = 0 ~ 100
```

표시:

```text
0-50    Safe
50-80   Warning
80-100  Danger
100+    Snap
```

물고기가 반대 방향으로 빠르게 움직일 때 Tension 증가.

릴을 멈추면 감소.

---

# 18. Fish AI

물고기는 단순한 Pathfinding을 사용하지 않는다.

각 물고기:

```text
Idle
Wander
Interested
Biting
Hooked
Landed
Stunned
Dead
Carried
Sold
```

상태를 가진다.

수중 이동:

```text
TargetDirection
SteeringForce
DepthPreference
Noise
```

기반 Steering 시스템.

---

# 19. 물고기 Personality

FishDefinition에:

```lua
Fight = 0.2
Speed = 0.5
Mass = 0.3
Chaos = 0.8
```

등을 둔다.

따라서 같은 시스템으로 서로 다른 느낌 생성.

---

# 20. 물고기 육지 Physics

Landed 상태가 되면:

- 물리 활성화
- 불규칙 impulse
- 회전
- 점프
- 플레이어와 충돌 가능

예:

```text
FlopInterval = 0.4~1.8 sec
FlopPower = species dependent
```

이 부분이 게임의 핵심 코미디 요소다.

---

# 21. Carry System

플레이어가 물고기를 클릭:

```text
E → Grab
```

손 앞 위치로 물고기를 당긴다.

완전한 Weld 대신:

```text
AlignPosition
AlignOrientation
```

사용을 우선 검토한다.

따라서 물고기가 흔들린다.

---

# 22. Throw System

들고 있는 상태에서:

Mouse1 Hold:

```text
ThrowPower += dt
```

Release:

물고기를 던진다.

물고기로:

- 다른 물고기 공격
- 친구 밀기
- 버튼 활성화
- 상자 파괴

등의 Emergent Gameplay가 가능하도록 설계한다.

---

# 23. Combat System

목표는 FPS가 아니다.

**물고기와 싸우는 물리 코미디 게임**이어야 한다.

장비 예:

### Paddle
근접.

### Spring Glove
강한 knockback.

### Harpoon
원거리 single shot.

### Popgun
물리 projectile.

### Fish Launcher
후반 장비.

실제 무기 디자인을 그대로 사용하지 않고 장난감/해양 장비 스타일로 디자인한다.

---

# 24. Damage

클라이언트:

```text
Attack animation
FX
Camera shake
```

서버:

```text
Range validation
Cooldown validation
Line-of-sight
Target validation
Damage
Death
Reward
```

를 담당한다.

RemoteEvent에서 클라이언트가:

```lua
damage = 99999
```

같은 값을 전달할 수 없게 한다.

클라이언트는 오직:

```lua
RequestAttack(toolId, origin, direction)
```

만 요청한다.

---

# 25. Trick System

이 게임에서 매우 중요한 장기 시스템.

물고기를 제압할 때 상황을 기록한다.

예:

```text
AIRBORNE
LONGSHOT
BOUNCE
SPIN
THROWN
MID-AIR
TEAM COMBO
```

---

## 예

물고기를 공중으로 던짐.

친구가 Harpoon으로 맞춤.

```text
AIRBORNE          x1.25
LONGSHOT          x1.30
TEAM COMBO        x1.40

FINAL VALUE       x2.27
```

---

# 26. TrickScore

```lua
finalValue =
baseValue
* rarityMultiplier
* trickMultiplier
```

트릭 배수는 지나치게 커지지 않게:

```text
Max = 5x
```

정도로 제한.

---

# 27. Rare Variant

모든 일반 생물은 낮은 확률로 변종 등장.

예:

```text
Normal
Large
Albino
Golden
Glitched
```

가장 희귀한 변종은 외형도 변경.

단순 색상만 바꾸지 않는다.

---

# 28. Fish Collection

Fishdex 시스템.

예:

```text
Tiny Fin

Caught       ✓
Largest      3.4 kg
Golden       ✓
Albino       -
Best Trick   x3.15
```

수집률:

```text
32 / 75
```

---

# 29. Economy

통화:

**Shells**

초반 가격 예:

```text
Tiny Fin        8
Rockfish       15
Blue Claw      30
Long Eel       45
Rare Variant  x5
```

---

# 30. Equipment Progression

낚싯대:

```text
Old Rod
Traveler Rod
Heavy Rod
Deepwater Rod
Experimental Rod
```

스탯:

```text
CastPower
ReelPower
LineStrength
Control
```

---

# 31. Inventory

처음:

```text
4 Fish Slots
3 Tool Slots
```

Fish Bag 강화:

```text
4
8
12
20
```

---

# 32. 판매 시스템

판매 구역에 물고기를 들고 접근.

UI:

```text
ROCKFISH
Base       $20
Large      x1.4
Airborne   x1.2

SELL       $34
```

판매 결과는 서버에서 계산한다.

---

# 33. Quest System

QuestDefinition 기반.

예:

```lua
{
    Id = "FirstCatch",
    Type = "Catch",
    Target = "TinyFin",
    Amount = 1
}
```

종류:

```text
Catch
Kill
Sell
Discover
Deliver
Boss
Explore
Trick
```

---

# 34. Boss Design

Boss는 HP만 높은 물고기가 아니다.

각 보스는 하나의 물리 gimmick을 갖는다.

예: Shellback.

패턴:

```text
Charge
Roll
Jump
Stun
Recovery
```

Charge를 피하면 바위에 부딪혀 기절.

그때 공격.

즉:

```text
Observe
↓
Dodge
↓
Physics accident
↓
Attack opportunity
```

구조.

---

# 35. Co-op

다른 플레이어와 자연스럽게 협력할 수 있어야 한다.

지원:

- 같은 물고기 공격
- 물고기 던져주기
- 동시 보스전
- 플레이어 revive
- 보트 탑승
- Team Trick

---

# 36. Friendly Physics

친구를 완전히 죽이는 PvP는 기본적으로 비활성화.

다만:

- 밀림
- 넘어짐
- 물고기에 맞음
- 물건이 날아옴

등 코믹한 상호작용은 허용.

---

# 37. Death

HP = 0:

Ragdoll.

다른 플레이어:

```text
Hold E
REVIVE
```

Solo:

짧은 respawn.

돈을 전부 잃는 방식은 사용하지 않는다.

---

# 38. Boat

Region 이동 수단.

처음부터 정교한 Vehicle Physics 구현 금지.

MVP:

플레이어가 Dock에서:

```text
Travel
```

선택.

짧은 배 이동 연출 후 다음 지역.

추후 실제 운전 가능한 배 추가.

---

# 39. UI 스타일

화면을 최대한 비운다.

기본 HUD:

```text
Cash
Current Objective
Held Item
```

만 표시.

Fishing 중:

```text
Tension Bar
Hook Prompt
```

추가.

---

# 40. UI 금지 요소

피한다:

- 화면 좌우에 버튼 15개
- PET SIMULATOR 스타일 메뉴
- 거대한 Shop 버튼
- Rainbow Gradient 남발
- 자동 클릭기 느낌
- 숫자만 커지는 Simulator UX

게임 세계 자체가 UI 역할을 하도록 설계.

---

# 41. Roblox 구조

```text
ReplicatedStorage
│
├── Shared
│   ├── Config
│   ├── Types
│   ├── Utils
│   └── Definitions
│       ├── FishDefinitions
│       ├── RodDefinitions
│       ├── ToolDefinitions
│       ├── QuestDefinitions
│       └── RegionDefinitions
│
├── Remotes
│   ├── Fishing
│   ├── Combat
│   ├── Inventory
│   ├── Economy
│   ├── Quest
│   └── Interaction
│
ServerScriptService
│
├── Bootstrap.server.lua
└── Services
    ├── PlayerDataService
    ├── FishingService
    ├── FishService
    ├── CombatService
    ├── InventoryService
    ├── EconomyService
    ├── QuestService
    ├── RegionService
    ├── BossService
    └── AntiExploitService

StarterPlayer
└── StarterPlayerScripts
    ├── Controllers
    │   ├── InputController
    │   ├── CameraController
    │   ├── FishingController
    │   ├── CombatController
    │   ├── InteractionController
    │   └── UIController
    └── Bootstrap.client.lua

StarterGui
└── GameUI

Workspace
│
├── Map
├── FishingZones
├── Fish
├── NPCs
├── Interactables
└── Runtime
```

---

# 42. 코드 구조 원칙

Service:

서버 게임 규칙.

Controller:

클라이언트 입력/표현.

Definition:

데이터.

View:

UI 및 효과.

게임 데이터를 코드에 여기저기 하드코딩하지 않는다.

---

# 43. Server Authority

서버가 최종 결정:

- 물고기 spawn
- 물고기 rarity
- fish catch 성공
- reward
- sell value
- damage
- death
- inventory
- equipment ownership
- quest progress
- boss reward
- player cash

클라이언트 담당:

- input
- camera
- animation
- cosmetic FX
- prediction
- UI

---

# 44. Network Physics

Fish를 무조건 서버 소유로 하면 지연이 심해질 수 있다.

따라서 상태에 따라 소유권 정책을 다르게 한다.

### Swimming

Server controlled / simplified movement.

### Hooked

상황에 따라 플레이어 network ownership 허용 가능.

하지만 서버가:

```text
Maximum distance
Maximum velocity
Valid state
Line length
```

을 지속 검증.

### Valuable / Boss objects

Server authority 강화.

---

# 45. DataStore

저장:

```lua
{
    Version = 1,

    Cash = 0,

    Inventory = {},

    Equipment = {},

    Fishdex = {},

    Quests = {},

    Regions = {},

    Stats = {}
}
```

DataStore 직접 호출은 PlayerDataService에서만 수행한다.

---

# 46. Save Safety

필수:

- pcall
- retry
- UpdateAsync
- session validation
- schema migration
- autosave
- BindToClose

---

# 47. Performance Budget

8명 서버 목표.

동시에 실제 물리 Fish:

```text
< 40
```

권장.

멀리 있는 Fish는 실제 Physics 사용 금지.

LOD:

```text
Far:
Fake swimming / anchored movement

Near:
Physical simulation

Hooked:
Full physics
```

---

# 48. Object Pooling

반복 생성되는:

- 물고기
- projectile
- splash
- hit FX

는 pooling 고려.

---

# 49. MVP 범위

첫 MVP에서는 딱 이것만 만든다.

### Map

- Island 1

### Fish

- Tiny Fin
- Rockfish
- Blue Claw
- Long Eel
- Golden Tiny Fin

### Rod

- Basic Rod
- Heavy Rod

### Combat

- Paddle
- Spring Glove
- Harpoon

### Economy

- Sell Station

### Quest

3개.

### Boss

Shellback.

### Multiplayer

4명 테스트.

---

# 50. MVP 완료 정의

다음 플레이가 처음부터 끝까지 가능해야 한다.

```text
Spawn
↓
Rod 획득
↓
Cast
↓
Fish bite
↓
Hook
↓
Reel
↓
Fish lands
↓
Fish flops
↓
Player grabs fish
↓
Player defeats fish
↓
Fish enters inventory
↓
Sell
↓
Cash increases
↓
Buy Heavy Rod
↓
Quest progresses
↓
Boss unlock
↓
Boss defeat
```

하나라도 끊어지면 MVP가 아니다.

---

# 51. 개발 순서

## Phase 0
Project architecture

## Phase 1
Movement + First Person + Interaction

## Phase 2
Fishing casting

## Phase 3
Fish AI

## Phase 4
Hook/Reel physics

## Phase 5
Landing + Flopping

## Phase 6
Carry/Throw

## Phase 7
Combat

## Phase 8
Inventory

## Phase 9
Sell/Economy

## Phase 10
Equipment Shop

## Phase 11
Quest

## Phase 12
Boss

## Phase 13
Multiplayer verification

## Phase 14
Save system

## Phase 15
Polish

---

# 52. 개발 우선순위

최우선:

```text
Fishing Feel
Fish Physics
Interaction Feel
```

그 다음:

```text
Progression
Content
Graphics
```

Fishing Feel이 재미없다면 콘텐츠를 늘리지 않는다.

---

# 53. Claude Code 개발 규칙

Claude는 각 Phase를 독립적으로 처리한다.

절대로:

```text
Phase 1~15를 한 번에 구현
```

하지 않는다.

각 단계:

```text
IMPLEMENT
↓
STATIC VERIFY
↓
PLAYTEST
↓
CHECK OUTPUT
↓
CHECK GAME STATE
↓
FIX
↓
RETEST
↓
PASS
↓
COMMIT/CHECKPOINT
↓
NEXT PHASE
```

---

# 54. Self Verification Loop

각 기능 작업 뒤 Claude는 반드시 다음 순서를 실행한다.

## A. 코드 검사

확인:

- syntax error
- nil access
- circular require
- invalid Instance path
- incorrect RemoteEvent
- duplicate connection
- memory leak 가능성

---

## B. Studio 검사

가능하면 Roblox Studio MCP를 이용한다.

검증:

```text
Play
Output 확인
Workspace 확인
UI 확인
Character 확인
Runtime object 확인
```

---

## C. 실제 기능 검사

예: 낚시 구현.

테스트:

```text
1. Rod equip
2. Cast
3. Bobber spawned
4. Bobber reaches water
5. Bite starts
6. Hook succeeds
7. Fish attaches
8. Reel works
9. Tension changes
10. Fish lands
```

---

## D. Edge Cases

반드시:

```text
Player dies during fishing
Player unequips rod
Fish despawns
Player leaves
Remote spam
Extreme latency
Two players interact with same fish
```

검사.

---

# 55. 자동 수정 루프

테스트 실패 시 바로 다음 Phase로 넘어가지 않는다.

```text
attempt = 0

while testFailed and attempt < 5:
    analyzeFailure()
    makeSmallestPossibleFix()
    rerunTest()
    attempt += 1
```

5회 실패하면 작업을 확대하지 않는다.

대신:

```text
BLOCKED
Likely cause:
Evidence:
Tried:
Recommended next test:
```

형식으로 보고.

---

# 56. Regression Test

각 Phase 완료 후 이전 기능을 다시 검사한다.

예:

Phase 8 이후에도:

```text
Movement PASS
Fishing PASS
Reeling PASS
Fish Physics PASS
Combat PASS
Inventory PASS
```

를 확인한다.

새 기능 때문에 이전 기능이 깨지면 Phase 완료로 처리하지 않는다.

---

# 57. Definition of Done

기능은 코드를 작성했다고 완료가 아니다.

다음을 모두 만족해야 한다.

```text
[PASS] Implementation
[PASS] No runtime error
[PASS] Primary gameplay test
[PASS] Edge cases
[PASS] Multiplayer implications checked
[PASS] No obvious exploit
[PASS] Regression test
[PASS] Documentation updated
```

---

# 58. 개발 로그

루트에:

```text
DEVLOG.md
```

유지.

각 작업 후:

```markdown
## Phase 4 — Reel System

Implemented:
- ...
- ...

Verified:
- ...
- ...

Known Issues:
- ...

Next:
- ...
```

기록.

---

# 59. TASKS.md

현재 작업 상태:

```markdown
# Current Phase
Phase 4

# Current Goal
Functional reel system

# Blockers
None

# Tests
- [x] cast
- [x] hook
- [ ] reel
- [ ] line break
```

Claude가 항상 최신 상태로 유지한다.

---

# 60. 기술적 성공 기준

8인 서버 기준 목표:

- 정상적인 낚시에서 심각한 물리 떨림 없음
- 다른 플레이어의 물고기가 순간이동하지 않음
- Remote spam으로 돈 획득 불가능
- 판매 복제 불가능
- 동일 물고기 중복 획득 불가능
- 저장 데이터 중복 지급 방지
- 모바일에서도 낚시 가능
- 서버 Output error 0
- 정상 플레이 중 error spam 0

---

# 61. 게임 디자인 성공 기준

첫 5분 안에:

- 낚시 성공
- 물고기 물리 경험
- 첫 판매

첫 15분 안에:

- 장비 구매
- 새로운 종류 발견
- 웃긴 물리 상황 최소 1회

첫 30분 안에:

- 희귀 물고기 기대감
- boss 또는 새로운 지역 목표 제시

가 발생해야 한다.

---

# 62. 최종 목표

플레이어가 게임을 설명할 때:

> "낚시 게임인데 물고기 잡고 친구랑 별짓을 다 할 수 있어."

라고 말하게 만드는 것이 목표다.

정교한 낚시 시뮬레이션보다:

**물리적 상호작용에서 발생하는 예상하지 못한 이야기**

를 우선한다.