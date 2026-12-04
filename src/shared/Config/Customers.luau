--!strict

-- Curated free Roblox official catalog items for real R15 Avatar NPC customers.
-- All IDs verified against Roblox MarketplaceService; server builds PoolSize rigs on startup
-- with a graceful colored-body fallback if any item fails to load.

return {
	PoolSize = 16,
	MaxRenderDistance = 160,

	-- Standard Roblox R15 animations
	Animations = {
		Walk = "rbxassetid://507777826",
		Idle = "rbxassetid://507766388",
	},

	Outfits = {
		shirts = {
			144076358, -- Blue and Black Motorcycle Shirt
			398635081, -- Blue Plaid Shirt
			382538059, -- Green Jersey
			607785314, -- ROBLOX Jacket
			144076436, -- Grey Striped Shirt with Denim Jacket
			4047884046, -- Guitar Tee with Black Jacket
		},
		pants = {
			144076760, -- Dark Green Jeans
			382537569, -- Black Jeans
			382537950, -- Jean Shorts with White Shoes
			398633812, -- Black Jeans with White Shoes
			382538503, -- Black Jeans with Sneakers
			129459077, -- Black Slacks
			398635338, -- Ripped Skater Pants
		},
		hair = {
			63690008, -- Pal Hair
			376524487, -- Blonde Spiked Hair
			451220849, -- Lavender Updo
			451221329, -- True Blue Hair
			376526888, -- Straight Blonde Hair
			62234425, -- Brown Hair
			62724852, -- Chestnut Bun
		},
		hats = {
			0, -- no hat (weighted higher by repeating 0)
			0,
			0,
			4047554959, -- International Fedora
			2646473721, -- Roblox Visor
			48474313, -- Red Roblox Cap
		},
		faces = {
			144075659, -- Smile
			7074764, -- Chill
			7074786, -- Check It
			86487700, -- Man Face
			7074729, -- Glee
		},
		skinTones = {
			Color3.fromRGB(255, 219, 172),
			Color3.fromRGB(241, 194, 125),
			Color3.fromRGB(224, 172, 105),
			Color3.fromRGB(198, 134, 66),
			Color3.fromRGB(141, 85, 36),
			Color3.fromRGB(255, 224, 189),
		},
		fallbackShirtColors = {
			Color3.fromRGB(58, 148, 245),
			Color3.fromRGB(242, 82, 68),
			Color3.fromRGB(76, 204, 102),
			Color3.fromRGB(255, 196, 46),
			Color3.fromRGB(178, 92, 248),
			Color3.fromRGB(44, 204, 196),
		},
	},
}
