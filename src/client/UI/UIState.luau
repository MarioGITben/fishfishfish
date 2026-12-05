--!strict

-- Central UI Visibility State Coordinator (design.md §12):
-- Guarantees strictly ONE menu open at a time, dims/fades HUD while a menu is open,
-- and tracks fishing / boat / cutscene states across all ScreenGui layers.

export type MenuId = "Bag" | "Index" | "Quests" | "Shop" | "Fusion" | "Aquarium" | "Settings" | "Daily" | "AutoRods" | "Leaderboard" | "Teleport"

export type Snapshot = {
	activeMenu: MenuId?,
	menuDockOpen: boolean,
	isFishing: boolean,
	isInBoat: boolean,
	isCutscene: boolean,
	hudDimmed: boolean,
}

local UIState = {}

local state: Snapshot = {
	activeMenu = nil,
	menuDockOpen = false,
	isFishing = false,
	isInBoat = false,
	isCutscene = false,
	hudDimmed = false,
}

local listeners: { (Snapshot) -> () } = {}

local function notify()
	state.hudDimmed = (state.activeMenu ~= nil) or state.isCutscene
	local snap: Snapshot = {
		activeMenu = state.activeMenu,
		menuDockOpen = state.menuDockOpen,
		isFishing = state.isFishing,
		isInBoat = state.isInBoat,
		isCutscene = state.isCutscene,
		hudDimmed = state.hudDimmed,
	}
	for _, cb in ipairs(listeners) do
		task.spawn(cb, snap)
	end
end

function UIState.get(): Snapshot
	return {
		activeMenu = state.activeMenu,
		menuDockOpen = state.menuDockOpen,
		isFishing = state.isFishing,
		isInBoat = state.isInBoat,
		isCutscene = state.isCutscene,
		hudDimmed = state.hudDimmed,
	}
end

function UIState.openMenu(menuId: MenuId)
	if state.activeMenu == menuId then
		state.activeMenu = nil
	else
		state.activeMenu = menuId
	end
	state.menuDockOpen = false
	notify()
end

function UIState.closeMenu()
	if state.activeMenu ~= nil or state.menuDockOpen then
		state.activeMenu = nil
		state.menuDockOpen = false
		notify()
	end
end

function UIState.toggleMenuDock(force: boolean?)
	local nextOpen = if force ~= nil then force else not state.menuDockOpen
	if nextOpen then
		state.activeMenu = nil
	end
	state.menuDockOpen = nextOpen
	notify()
end

function UIState.setFishing(active: boolean)
	if state.isFishing ~= active then
		state.isFishing = active
		if active then
			state.menuDockOpen = false
		end
		notify()
	end
end

function UIState.setInBoat(inBoat: boolean)
	if state.isInBoat ~= inBoat then
		state.isInBoat = inBoat
		notify()
	end
end

function UIState.setCutscene(active: boolean)
	if state.isCutscene ~= active then
		state.isCutscene = active
		if active then
			state.activeMenu = nil
			state.menuDockOpen = false
		end
		notify()
	end
end

function UIState.isMenuOpen(menuId: MenuId): boolean
	return state.activeMenu == menuId
end

function UIState.onChanged(cb: (Snapshot) -> ())
	table.insert(listeners, cb)
	task.defer(cb, UIState.get())
end

function UIState._resetForTest()
	state.activeMenu = nil
	state.menuDockOpen = false
	state.isFishing = false
	state.isInBoat = false
	state.isCutscene = false
	state.hudDimmed = false
end

return UIState
