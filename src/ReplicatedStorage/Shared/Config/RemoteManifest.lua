--!strict
-- ReplicatedStorage.Remotes 아래에 서버 Bootstrap이 생성할 Remote 선언.
-- 클라이언트도 같은 매니페스트를 참조하므로 이름 불일치가 구조적으로 불가능하다.
-- 형식: [카테고리] = { [리모트 이름] = "RemoteEvent" | "RemoteFunction" }

export type RemoteClassName = "RemoteEvent" | "RemoteFunction"

local RemoteManifest: { [string]: { [string]: RemoteClassName } } = {
	Fishing = {
		-- C→S: 차지 시작 요청 (파워는 서버가 홀드 시간으로 계측)
		ChargeStart = "RemoteEvent",
		-- C→S: 캐스트 릴리스 (인자: 조준 방향 Vector3)
		CastRelease = "RemoteEvent",
		-- S→C: 낚시 상태 전이 통지 (인자: 상태 문자열)
		StateChanged = "RemoteEvent",
		-- C→S: 후킹 시도 (입질 창 안인지는 서버가 판정)
		HookAttempt = "RemoteEvent",
		-- C→S: 릴링 시작/중지
		ReelStart = "RemoteEvent",
		ReelStop = "RemoteEvent",
		-- S→C: 라인 텐션 0~100
		TensionChanged = "RemoteEvent",
	},
	Combat = {
		-- C→S: 공격 요청. 데미지는 절대 클라이언트가 보내지 않는다 (스펙 §24).
		-- 인자: origin(Vector3), direction(Vector3). 도구는 서버가 장착 상태에서 읽는다.
		RequestAttack = "RemoteEvent",
		-- S→C: 공격 결과 (FX/피드백용). 인자: hit(boolean), 대상 위치 Vector3?
		AttackResult = "RemoteEvent",
		-- S→C: 보스 상태 (없으면 nil). 인자: { Name, Health, MaxHealth, State }
		BossChanged = "RemoteEvent",
	},
	Inventory = {
		-- C→S: 장착 요청 (인자: 도구 Id). 소유 여부는 서버가 검증
		Equip = "RemoteEvent",
		-- S→C: 현재 장착 통지 (인자: 도구 Id)
		EquipChanged = "RemoteEvent",
		-- C→S: 근처/들고 있는 제압된 물고기를 가방에 넣기
		StoreRequest = "RemoteEvent",
		-- C→S: 슬롯에서 꺼내 월드에 놓기 (인자: 슬롯 번호)
		DropFromInventory = "RemoteEvent",
		-- S→C: 가방 상태 통지 (인자: 슬롯 배열)
		InventoryChanged = "RemoteEvent",
	},
	Economy = {
		-- C→S: 판매 요청 (인자: 슬롯 번호, 없으면 전부). 가치는 서버가 계산한다.
		SellRequest = "RemoteEvent",
		-- S→C: 판매 결과 (인자: 판매 항목 배열, 합계)
		SellResult = "RemoteEvent",
		-- S→C: 보유 통화 통지
		CashChanged = "RemoteEvent",
		-- C→S: 구매 요청 (인자: 품목 Id). 가격·잔액은 서버가 확인한다.
		PurchaseRequest = "RemoteEvent",
		-- S→C: 구매 결과 (인자: 성공 여부, 품목 Id, 사유)
		PurchaseResult = "RemoteEvent",
	},
	Quest = {
		-- S→C: 퀘스트 상태 전체 (진행도·완료 여부)
		QuestChanged = "RemoteEvent",
		-- S→C: 방금 완료된 퀘스트 (인자: 퀘스트 Id, 보상 요약)
		QuestCompleted = "RemoteEvent",
	},
	Interaction = {
		-- C→S: 잡기 요청 (인자: 대상 BasePart). 거리·시야·상태는 서버가 검증
		GrabRequest = "RemoteEvent",
		-- C→S: 놓기
		DropRequest = "RemoteEvent",
		-- C→S: 던지기 차지 시작 / 릴리스(인자: 조준 방향 Vector3)
		ThrowCharge = "RemoteEvent",
		ThrowRelease = "RemoteEvent",
		-- S→C: 들고 있는 대상 통지 (인자: 표시명 또는 nil)
		CarryChanged = "RemoteEvent",
	},
}

return RemoteManifest
