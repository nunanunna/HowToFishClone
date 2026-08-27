--!strict
-- 퀘스트 데이터. 스펙 §33은 "퀘스트마다 커스텀 스크립트를 만들지 말 것"을 명시한다.
-- 새 퀘스트는 여기에 한 줄 추가하는 것으로 끝나야 하고, QuestService는 건드리지 않는다.
--
-- Type: 어떤 이벤트를 세는가. Target이 nil이면 종을 가리지 않는다.
--   Catch   — 물고기를 육지로 끌어올림
--   Defeat  — 물고기를 제압
--   Sell    — 물고기를 판매
-- (스펙의 Discover / Deliver / Explore / Trick / Boss는 해당 시스템이 생길 때 추가한다)

export type QuestType = "Catch" | "Defeat" | "Sell"

export type QuestDefinition = {
	Id: string,
	Order: number, -- HUD에 다음 목표를 고를 때의 순서
	DisplayName: string,
	Objective: string, -- HUD 한 줄
	Type: QuestType,
	Target: string?, -- 종 Id. nil이면 아무 물고기
	Amount: number,
	Reward: { Cash: number?, Tool: string? },
}

local QuestDefinitions: { QuestDefinition } = {
	{
		Id = "FirstCatch",
		Order = 1,
		DisplayName = "첫 수확",
		Objective = "물고기를 한 마리 낚아 올려라",
		Type = "Catch",
		Target = nil,
		Amount = 1,
		Reward = { Cash = 20 },
	},
	{
		Id = "Bruiser",
		Order = 2,
		DisplayName = "제압",
		Objective = "물고기 3마리를 제압하라",
		Type = "Defeat",
		Target = nil,
		Amount = 3,
		Reward = { Cash = 30 },
	},
	{
		Id = "Fishmonger",
		Order = 3,
		DisplayName = "생선 장수",
		Objective = "물고기 5마리를 팔아라",
		Type = "Sell",
		Target = nil,
		Amount = 5,
		Reward = { Cash = 40 },
	},
}

local byId: { [string]: QuestDefinition } = {}
for _, quest in ipairs(QuestDefinitions) do
	byId[quest.Id] = quest
end

return {
	Quests = QuestDefinitions,
	ById = byId,
}
