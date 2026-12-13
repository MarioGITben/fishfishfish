--!strict

-- Fair, non-pay-to-win Bot Monetization & Cash Sink Config:
-- Paste numeric Creator Dashboard IDs into CallVipProductId / ExtraCounterGamePassId before publishing.
-- Robux items never pay more per fish than natural gameplay and never skip core progression!

return {
	-- Developer Product: "Call a VIP Buyer" (spawns 1 guaranteed VIP bot with same +25% best-fish tip!)
	CallVipProductId = 0, -- Replace with Roblox Developer Product ID from Creator Dashboard
	-- High-premium in-game Cash option (breakeven at $6,000+ trophy fish -> zero infinite-money exploit!)
	CallVipCashPrice = 1500,
	CallVipCooldownSeconds = 120,
	VipTipMultiplier = 1.25, -- +25% bonus tip on highest-value stocked fish (same for natural & called VIPs!)
	NaturalVipChance = 0.10, -- 10% natural chance on normal stall customers

	-- Game Pass: "Extra Counter Slot" (adds a 4th non-overlapping customer counter slot on your plot!)
	ExtraCounterGamePassId = 0, -- Replace with Roblox Game Pass ID from Creator Dashboard
	BaseCounterSlots = 3,
	PassCounterSlots = 4,

	-- Developer Product: "12-Hour Auto-Idle Boost" (Quartermaster-only, repeatable, Lv.12+ gate)
	AutoCollect12hProductId = 3744924209, -- Replace with Creator Dashboard Developer Product ID
	AutoCollect12hRobuxDisplay = 49,
	AutoCollect12hDurationSeconds = 12 * 3600,

	-- Game Pass: "Permanent 2x Cash Pass" (Quartermaster-only, one-time infinite 2x fish sales)
	DoubleCashGamePassId = 2122091476, -- Replace with Creator Dashboard Game Pass ID
	DoubleCashRobuxDisplay = 299,
	DoubleCashMultiplier = 2.0,

	-- Game Pass: "Permanent 2x EXP Pass" (Quartermaster-only, Robux-only, one-time infinite 2x XP)
	DoubleXpGamePassId = 2122085732, -- Replace with Creator Dashboard Game Pass ID
	DoubleXpRobuxDisplay = 199,
	DoubleXpMultiplier = 2.0,
}
