# Reel Havoc

1인칭 물리 기반 낚시 코옵 게임 (Roblox).

> Catch → Fight → Grab → Throw → Sell → Upgrade → Explore → Boss

정교한 낚시 시뮬레이션이 아니라 **물리 상호작용에서 발생하는 예상하지 못한 이야기**를 만드는 게임.

## 문서

| 문서 | 내용 |
|---|---|
| [SPEC.md](SPEC.md) | 게임 아키텍처 및 요약 명세 |
| [docs/REEL_HAVOC_SPEC_FULL.md](docs/REEL_HAVOC_SPEC_FULL.md) | 전체 개발 명세서 원본 |
| [TASKS.md](TASKS.md) | 현재 개발 상태와 다음 작업 |
| [DEVLOG.md](DEVLOG.md) | 구현/검증 기록 |
| [TESTS.md](TESTS.md) | 회귀 테스트 체크리스트 |
| [BACKLOG.md](BACKLOG.md) | MVP 범위 밖 아이디어 보관소 |

## 저장소 구조

```
src/
├── ReplicatedStorage/
│   └── Shared/          -- Config, Types, Utils, Definitions (ModuleScript)
├── ServerScriptService/
│   ├── Bootstrap.server.lua
│   └── Services/        -- 서버 서비스 ModuleScript
└── StarterPlayer/
    └── StarterPlayerScripts/
        ├── Bootstrap.client.lua
        └── Controllers/ -- 클라이언트 컨트롤러 ModuleScript
```

`src/` 아래 경로는 Roblox DataModel 경로와 1:1로 대응한다.
개발은 Roblox Studio MCP로 Studio 인스턴스에 직접 반영하고, 같은 내용을 이 저장소에 미러링한다.
Rojo는 사용하지 않는다 (미설치 환경).

## 개발 규칙

- 브랜치: GitHub Flow — `main`은 항상 동작 상태, 기능은 `feature/*` 브랜치에서 작업 후 병합.
- 서버 권위: 보상·돈·인벤토리·데미지·상태 전이는 전부 서버가 결정한다.
- 각 Phase는 구현 → 정적 검증 → 플레이테스트 → 회귀 테스트 → 문서화 후에만 다음으로 진행.
