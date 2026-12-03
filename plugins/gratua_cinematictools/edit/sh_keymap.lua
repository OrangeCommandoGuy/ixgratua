local ipairs = ipairs

ix.cinematic = ix.cinematic or {}

ix.cinematic.keymap = ix.cinematic.keymap or {}

ix.cinematic.keymap.CONTEXTS = {edit = true, fly = true}

ix.cinematic.keymap.BINDINGS = {
	{
		id = "undo",
		key = "Z",
		ctrl = true,
		shift = false,
		label = "Undo"
	},
	{
		id = "redo",
		key = "Z",
		ctrl = true,
		shift = true,
		label = "Redo"
	},
	{
		id = "redo",
		key = "Y",
		ctrl = true,
		label = "Redo"
	},
	{
		id = "save",
		key = "S",
		ctrl = true,
		label = "Save scene"
	},
	{
		id = "copyActor",
		key = "C",
		ctrl = true,
		context = "edit",
		labelKey = "cineCopyActor"
	},
	{
		id = "pasteActor",
		key = "V",
		ctrl = true,
		context = "edit",
		labelKey = "cinePasteActor"
	},

	{
		id = "play",
		key = "SPACE",
		ctrl = false,
		label = "Play / pause"
	},
	{
		id = "delete",
		key = "DELETE",
		ctrl = false,
		label = "Delete selection"
	},
	{
		id = "nudgeLeft",
		key = "LEFT",
		ctrl = false,
		label = "Nudge earlier"
	},
	{
		id = "nudgeRight",
		key = "RIGHT",
		ctrl = false,
		label = "Nudge later"
	},

	{
		id = "gizmoMove",
		key = "W",
		ctrl = false,
		context = "edit",
		label = "Move gizmo"
	},
	{
		id = "gizmoRotate",
		key = "E",
		ctrl = false,
		context = "edit",
		label = "Rotate gizmo"
	},

	{
		id = "fovWiden",
		key = "LBRACKET",
		hold = true,
		context = "fly",
		label = "FOV wider"
	},
	{
		id = "fovNarrow",
		key = "RBRACKET",
		hold = true,
		context = "fly",
		label = "FOV narrower"
	},

	{
		id = "keyCamera",
		key = "J",
		ctrl = false,
		label = "Key camera from view"
	},
	{
		id = "keyPose",
		key = "K",
		ctrl = false,
		label = "Key selected object"
	},
	{
		id = "frameSel",
		key = "F",
		ctrl = false,
		context = "edit",
		label = "Frame selection"
	},
	{
		id = "toggleFly",
		key = "O",
		ctrl = false,
		label = "Toggle flycam"
	},
	{
		id = "toggleOnion",
		key = "G",
		ctrl = false,
		label = "Onion skin"
	},
	{
		id = "toggleCam",
		key = "C",
		ctrl = false,
		context = "edit",
		label = "Toggle CAM monitor"
	},
	{
		id = "help",
		key = "F1",
		label = "Shortcuts"
	}
}

function ix.cinematic.keymap.NewState()
	return {down = {}}
end

local function ModOK(required, actual)
	if (required == nil) then return true end

	return required == (actual and true or false)
end

function ix.cinematic.keymap.Matches(binding, ctx)
	if (binding.context and binding.context != (ctx.mode or "edit")) then return false end
	if (!ModOK(binding.ctrl, ctx.ctrl)) then return false end
	if (!ModOK(binding.shift, ctx.shift)) then return false end

	return true
end

function ix.cinematic.keymap.Poll(state, isDown, ctx, bindings)
	bindings = bindings or ix.cinematic.keymap.BINDINGS
	ctx = ctx or {}

	local fired = {}

	if (ctx.typing) then
		for _, b in ipairs(bindings) do
			state.down[b.id..b.key] = isDown(b.key)
		end

		return fired
	end

	for _, b in ipairs(bindings) do
		local latch = b.id..b.key
		local now = isDown(b.key) and true or false

		if (now and (b.hold or !state.down[latch]) and ix.cinematic.keymap.Matches(b, ctx)) then
			fired[#fired + 1] = b.id
		end

		state.down[latch] = now
	end

	return fired
end

function ix.cinematic.keymap.Describe(bindings)
	bindings = bindings or ix.cinematic.keymap.BINDINGS

	local order, byID = {}, {}

	for _, b in ipairs(bindings) do
		local combo = (b.ctrl and "Ctrl+" or "")..(b.shift and "Shift+" or "")..b.key

		if (!byID[b.id]) then
			byID[b.id] = {
				id = b.id,
				label = b.label,
				labelKey = b.labelKey,
				keys = {combo},
				context = b.context
			}
			order[#order + 1] = byID[b.id]
		else
			local e = byID[b.id]
			e.keys[#e.keys + 1] = combo
		end
	end

	return order
end
