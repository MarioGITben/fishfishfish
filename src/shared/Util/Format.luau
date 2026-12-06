--!strict

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T" }

function Format.money(amount: number): string
	local absVal = math.abs(amount)
	local sign = if amount < 0 then "-" else ""

	if absVal < 1000 then
		return string.format("%s$%d", sign, math.floor(absVal + 0.5))
	end

	local tier = math.floor(math.log10(absVal) / 3)
	tier = math.clamp(tier, 1, #SUFFIXES - 1)
	local scaled = absVal / (10 ^ (tier * 3))
	if scaled >= 100 then
		return string.format("%s$%.0f%s", sign, scaled, SUFFIXES[tier + 1])
	elseif scaled >= 10 then
		return string.format("%s$%.1f%s", sign, scaled, SUFFIXES[tier + 1])
	else
		return string.format("%s$%.2f%s", sign, scaled, SUFFIXES[tier + 1])
	end
end

function Format.weight(kg: number): string
	if kg < 1000 then
		return string.format("%.1f kg", kg)
	end
	-- Giants: thousands separators, no decimals ("4,512 kg")
	local whole = tostring(math.floor(kg + 0.5))
	local out = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out .. " kg"
end

function Format.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local hours = math.floor(s / 3600)
	local mins = math.floor((s % 3600) / 60)
	local secs = s % 60
	if hours > 0 then
		return string.format("%dh %dm", hours, mins)
	elseif mins > 0 then
		return string.format("%dm %ds", mins, secs)
	else
		return string.format("%ds", secs)
	end
end

return Format
