CAMI.RegisterPrivilege({
	Name = "Helix - Manage Dialogues",
	MinAccess = "admin"
})

local function CanManageDialogueProperty(client)
	client = client or LocalPlayer()

	if (!IsValid(client) or !client:IsSuperAdmin()) then return false end

	return CAMI.PlayerHasAccess(client, "Helix - Manage Dialogues")
end

properties.Add("ixDialogueAssign", {
	MenuLabel = "#dlgxAssignMenu",
	Order = 850,
	MenuIcon = "icon16/comment_edit.png",
	PrependSpacer = true,

	Filter = function(self, entity, client)
		if (!IsValid(entity) or entity:IsPlayer() or entity:IsWorld()) then return false end

		return CanManageDialogueProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!IsValid(entity) or !self:Filter(entity, client)) then return end

		ix.dialogues:SendAssignMenu(client, entity)
	end
})

properties.Add("ixDialogueClear", {
	MenuLabel = "#dlgxUnassignMenu",
	Order = 851,
	MenuIcon = "icon16/comment_delete.png",

	Filter = function(self, entity, client)
		if (!IsValid(entity) or !entity:GetNetVar("ixDialogue")) then return false end

		return CanManageDialogueProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!IsValid(entity) or !self:Filter(entity, client)) then return end

		ix.dialogues:AssignEntity(entity, "")
		client:NotifyLocalized("dlgxUnassigned")
	end
})

ix.command.Add("DialogueEditor", {
	description = "Open the node-based dialogue graph editor.",
	adminOnly = true,
	privilege = "Manage Dialogues",
	OnRun = function(self, client)
		if (SERVER) then
			ix.dialogues:GrantEditor(client)
		end
	end
})

ix.command.Add("DialogueAssign", {
	description = "Tag the entity you are looking at with a dialogue (USE to start it). No id clears the tag.",
	adminOnly = true,
	privilege = "Manage Dialogues",
	arguments = bit.bor(ix.type.string, ix.type.optional),
	OnRun = function(self, client, id)
		local target = client:GetEyeTrace().Entity
		if (!IsValid(target) or target:IsWorld()) then
			return "Look at an entity first."
		end

		id = id and string.Trim(id) or ""
		if (id == "" or id == "-" or id == "none") then
			ix.dialogues:AssignEntity(target, "")

			return "Cleared the dialogue tag from that entity."
		end

		if (!ix.dialogues:Has(id)) then
			return "Unknown dialogue: "..id
		end

		ix.dialogues:AssignEntity(target, id)

		return "Assigned '"..id.."' — USE the entity to start it."
	end
})

ix.command.Add("DialogueStart", {
	description = "Start a solo dialogue (by id) with the entity you are looking at.",
	adminOnly = true,
	privilege = "Manage Dialogues",
	arguments = ix.type.string,
	OnRun = function(self, client, id)
		if (!ix.dialogues:Has(id)) then
			return "Unknown dialogue: "..id
		end

		local target = client:GetEyeTrace().Entity
		local result = ix.dialogues:Start(id, IsValid(target) and target or client, client)

		if (isstring(result)) then
			return "Failed: "..result
		end
	end
})

ix.command.Add("DialogueStartGroup", {
	description = "Start a SWTOR-style group dialogue (by id), pulling in nearby players.",
	adminOnly = true,
	privilege = "Manage Dialogues",
	arguments = ix.type.string,
	OnRun = function(self, client, id)
		if (!ix.dialogues:Has(id)) then
			return "Unknown dialogue: "..id
		end

		local target = client:GetEyeTrace().Entity
		local result = ix.dialogues:StartGroup(id, IsValid(target) and target or client, client)

		if (isstring(result)) then
			return "Failed: "..result
		end
	end
})

ix.command.Add("DialogueStartAll", {
	description = "@dlgcStartAll",
	adminOnly = true,
	privilege = "Manage Dialogues",
	arguments = ix.type.string,
	OnRun = function(self, client, id)
		if (SERVER) then
			if (!ix.dialogues:Has(id)) then
				return "@dlgxUnknownDialogue", id
			end

			local started, skipped = 0, 0

			for _, target in ipairs(player.GetAll()) do
				local bReady = IsValid(target) and target:GetCharacter() != nil
					and !target.ixCurrentDialogue

				if (bReady and !isstring(ix.dialogues:Start(id, target, target))) then
					started = started + 1
				else
					skipped = skipped + 1
				end
			end

			return "@dlgxStartedAll", id, started, skipped
		end
	end
})
