local PLUGIN = PLUGIN

function PLUGIN:CharacterLoaded(character)
	ix.hudManager:AddObject("notify", "ixGCNotify", Vector(10, 20, 30), Angle(0, -110, 90), false, true)
end

function PLUGIN:UpdateCharHUD()
	ix.hudManager:RemoveObject("notify")
	ix.hudManager:AddObject("notify", "ixGCNotify", Vector(10, 20, 30), Angle(0, -110, 90), false, true)
end

local function GetOperatedFabricator()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local station = client:Get3D2DInteraction()
	if (!IsValid(station) or !station.GetFabricatorScreen) then return end

	return station
end

function PLUGIN:CreateMove(cmd)
	if (!GetOperatedFabricator()) then return end

	cmd:RemoveKey(IN_ATTACK)
	cmd:RemoveKey(IN_ATTACK2)
	cmd:ClearMovement()
end

local function GetOperatedFabricatorPanel()
	local station = GetOperatedFabricator()
	if (!station) then return end

	return station:GetFabricatorScreen()
end

function PLUGIN:VGUIMousePressed(target, code)
	if (code != MOUSE_LEFT and code != MOUSE_RIGHT) then return end

	local panel = GetOperatedFabricatorPanel()
	if (IsValid(panel) and panel.IsBackgroundPointerPanel
		and target != panel.pointerReceiver and !panel:IsBackgroundPointerPanel(target)) then
		panel:ResetScreenPointer()
	end
end

local function QueueFabricatorBackgroundButton(code, down)
	if (code != MOUSE_LEFT and code != MOUSE_RIGHT) then return end

	local panel = GetOperatedFabricatorPanel()
	if (IsValid(panel) and panel.QueueBackgroundButton) then
		panel:QueueBackgroundButton(code, down)
	end
end

function PLUGIN:GUIMousePressed(code)
	QueueFabricatorBackgroundButton(code, true)
end

PLUGIN.GUIMouseDoublePressed = PLUGIN.GUIMousePressed

function PLUGIN:GUIMouseReleased(code)
	QueueFabricatorBackgroundButton(code, false)
end

function PLUGIN:PostRender()
	if (render.GetRenderTarget()) then return end
	local panel = GetOperatedFabricatorPanel()
	if (IsValid(panel) and panel.UpdateScreenPointer) then
		panel:UpdateScreenPointer()
	end
end

netstream.Hook("ixGCNotify", function(text, category)
	if (IsValid(ix.gui.gcNotify)) then
		ix.gui.gcNotify:AddLine(text, category)
	end
end)

local function ReconcileDepotCart(id, items)
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	if (!character or character:GetCrew() != id or !istable(client.ixCrewItemCart)) then return end

	local cart = {}
	items = istable(items) and items or {}

	for cartID, quantity in pairs(client.ixCrewItemCart) do
		local itemID = (isnumber(cartID) or isstring(cartID)) and tonumber(cartID)
		if (!itemID or itemID <= 0 or itemID != math.floor(itemID)) then continue end

		local key = tostring(math.floor(itemID))
		if (isstring(cartID) and cartID != key) then continue end

		local entry = items[key] or items[itemID]
		if (istable(entry) and entry.id == itemID and isnumber(quantity) and quantity > 0) then
			cart[key] = 1
		end
	end

	client.ixCrewItemCart = cart
end

local crewChunkCache = ""
local pendingCrewPolicy

netstream.Hook("ixCrewInitialSync", function(chunk, bLastChunk, bFirstChunk)
	if (bFirstChunk) then
		crewChunkCache = ""
		pendingCrewPolicy = {}
	end

	crewChunkCache = crewChunkCache..(chunk or "")

	if (!bLastChunk) then return end

	local payload = util.JSONToTable(crewChunkCache)
	local latestPolicy = pendingCrewPolicy
	crewChunkCache = ""
	pendingCrewPolicy = nil

	if (!istable(payload)) then return end

	if (istable(payload.crewData) and payload.crewData.id) then
		local snapshot = table.Copy(payload.crewData)
		for key, data in pairs(latestPolicy and latestPolicy[snapshot.id] or {}) do
			snapshot[key] = data
		end
		ix.crew.list[snapshot.id] = snapshot
	end

	if (istable(payload.depotData) and payload.depotData.id) then
		ix.crew.depotList[payload.depotData.id] = table.Copy(payload.depotData)
		ReconcileDepotCart(payload.depotData.id, payload.depotData.items)
	end
end)

netstream.Hook("ixCrewSync", function(id, key, data, bJSON)
	data = bJSON and util.JSONToTable(data) or data

	if (pendingCrewPolicy and (key == "ranks" or key == "members" or key == "ranksReady")) then
		pendingCrewPolicy[id] = pendingCrewPolicy[id] or {}
		pendingCrewPolicy[id][key] = data
	end

	ix.crew.list[id] = ix.crew.list[id] or {}
	ix.crew.list[id][key] = data
end)

netstream.Hook("ixCrewDepotSync", function(id, key, data, bJSON)
	data = bJSON and util.JSONToTable(data) or data

	if (key == "items") then
		ReconcileDepotCart(id, data)
	end

	ix.crew.depotList[id] = ix.crew.depotList[id] or {}
	ix.crew.depotList[id][key] = data
end)

netstream.Hook("ixCrewEmptyCart", function()
	LocalPlayer().ixCrewItemCart = nil
end)

hook.Add("CreateWheelOptions", "ixCrewItemRequest", function(wheel)
	if (LocalPlayer().ixCrewItemCart and !table.IsEmpty(LocalPlayer().ixCrewItemCart)) then
		wheel.options[#wheel.options + 1] = {
			id = "crewItemRequest",
			text = L("crewThrowTransponder"),
			clickFunc = function(s)
				netstream.Start("ixCrewItemRequest", LocalPlayer().ixCrewItemCart)

				s.parent:Close()
			end
		}
	end
end)

hook.Add("CreateWheelOptions", "ixCrewSupport", function(wheel)
	local client = LocalPlayer()
	if (!client.GetCharacter or !client:GetCharacter()) then return end

	local order = (ix.crew and ix.crew.orbitalOrder) or {}
	if (#order == 0) then return end

	if (!ix.crew:IsSupportAvailable()) then return end

	local colors = ix.gratua.colors
	local items = {}

	for i = 1, #order do
		local def = order[i]

		local item = {
			id = def.id,
			text = L(def.name:sub(2)),
			sub = def.aur,
			accent = colors[def.accent] or colors.red,
			statusFunc = function()
				local ch = LocalPlayer().GetCharacter and LocalPlayer():GetCharacter()
				local cid = ch and ch.GetCrew and ch:GetCrew()
				local cr = cid and ix.crew.list and ix.crew.list[cid]
				local cd = cr and ix.crew:GetOrbitalCooldown(cr, def.id) or 0
				local can, reason = false

				if (ch) then
					can, reason = ix.crew:CanCallOrbital(ch, def.id)
				end

				if (cd > 0) then
					local s = math.ceil(cd)

					return string.format("%d:%02d", math.floor(s / 60), s % 60), colors.amber, false
				elseif (can) then
					return L("gcReady"), colors.green, true
				elseif (reason == "orbitalLevelLocked") then
					return L("gcLevelReq", def.minLevel or 1), colors.redMid, false
				elseif (reason == "orbitalLeaderOnly") then
					return L("gcLeader"), colors.redMid, false
				end

				return L("gcUnavailable"), colors.redMid, false
			end,
			clickFunc = function(item)
				netstream.Start("ixCrewOrbitalRequest", def.id)
				item.parent:Close()
			end
		}

		item.status, item.statusColor = item.statusFunc()
		items[i] = item
	end

	wheel.options[#wheel.options + 1] = {
		id = "crewSupport",
		text = L("crewSupportWheel"),
		desc = "SUPPORT",
		accent = colors.red,
		items = items
	}
end)
