--!strict
-- 상점 품목. 가격은 서버만 신뢰한다 — 클라이언트는 표시용으로만 읽는다.

export type ShopEntry = {
	Id: string, -- ToolDefinitions의 Id
	Price: number,
	Description: string,
}

local ShopDefinitions: { ShopEntry } = {
	{
		Id = "HeavyRod",
		-- 스펙 §7은 첫 장비 구매가 5~8분에 일어나길 요구한다.
		-- 한 사이클(캐스트~판매)이 약 40초이고 Tiny Fin이 8 Shells이므로 80이면 8분을 넘긴다.
		-- 60이면 7~8마리, 대략 5~6분으로 리듬에 맞는다.
		Price = 60,
		Description = "더 멀리 던지고 더 강하게 감는다. 대신 캐스트가 느리다.",
	},
}

local byId: { [string]: ShopEntry } = {}
for _, entry in ipairs(ShopDefinitions) do
	byId[entry.Id] = entry
end

return {
	Entries = ShopDefinitions,
	ById = byId,
}
