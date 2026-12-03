--!strict

export type WeightedEntry<T> = {
	item: T,
	weight: number,
}

local WeightedRandom = {}

function WeightedRandom.pick<T>(entries: { WeightedEntry<T> }, rng: Random): T
	local total = 0
	for _, entry in ipairs(entries) do
		if entry.weight > 0 then
			total += entry.weight
		end
	end

	assert(total > 0, "WeightedRandom.pick requires positive total weight")

	local roll = rng:NextNumber() * total
	local cumulative = 0
	for _, entry in ipairs(entries) do
		if entry.weight > 0 then
			cumulative += entry.weight
			if roll <= cumulative then
				return entry.item
			end
		end
	end

	return entries[#entries].item
end

function WeightedRandom.uniform<T>(items: { T }, rng: Random): T
	assert(#items > 0, "WeightedRandom.uniform requires at least one item")
	return items[rng:NextInteger(1, #items)]
end

return WeightedRandom
