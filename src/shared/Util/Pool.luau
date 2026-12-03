--!strict

-- Lightweight generic object pool (doc Part 1 §7: "Use object pooling for fish models, splashes, and floating text")
export type Pool<T> = {
	Get: (self: Pool<T>) -> T,
	Release: (self: Pool<T>, item: T) -> (),
	Size: (self: Pool<T>) -> number,
}

local Pool = {}
Pool.__index = Pool

function Pool.new<T>(createFn: () -> T, resetFn: ((T) -> ())?, prewarmCount: number?): Pool<T>
	local self = setmetatable({
		_createFn = createFn,
		_resetFn = resetFn,
		_available = {} :: { T },
	}, Pool)

	local count = prewarmCount or 0
	for _ = 1, count do
		local item = createFn()
		if resetFn then
			resetFn(item)
		end
		table.insert(self._available, item)
	end

	return (self :: any) :: Pool<T>
end

function Pool:Get(): any
	local available = self._available
	local n = #available
	if n > 0 then
		local item = available[n]
		available[n] = nil
		return item
	end
	return self._createFn()
end

function Pool:Release(item: any)
	if self._resetFn then
		self._resetFn(item)
	end
	table.insert(self._available, item)
end

function Pool:Size(): number
	return #self._available
end

return Pool
