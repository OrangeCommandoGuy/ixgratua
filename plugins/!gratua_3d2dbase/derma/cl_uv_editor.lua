local CANVAS = {}
CANVAS.HANDLE_SIZE = 8
CANVAS.ZOOM_STEP = 1.2

function CANVAS:Init()
	self.selection = assert(ix.meta.worldPanelUVSelection:New())
	self:SetMouseInputEnabled(true)
	self:SetCursor("crosshair")
end

function CANVAS:SetTexture(texture)
	self.texture = texture
	self:ResetView()
	self:InvalidateLayout(true)
end

function CANVAS:PerformLayout(width, height)
	if (!self.texture) then return end

	self.selection:SetFrame(width, height, self.texture:Width(), self.texture:Height())
end

function CANVAS:OnMousePressed(code)
	if (code == MOUSE_RIGHT) then
		self.selection:Cancel()
		self.pan = nil
		self:MouseCapture(false)
		self:SetCursor("crosshair")
		self.selection:SetUV(nil)
		self:OnSelectionChanged()
		return
	end

	if (code == MOUSE_MIDDLE) then
		if (self.selection.drag or self.pan) then return end

		local x, y = self:CursorPos()
		self.pan = {x = x, y = y}
		self:MouseCapture(true)
		self:SetCursor("sizeall")

		return
	end

	if (code != MOUSE_LEFT or self.pan) then return end

	local x, y = self:CursorPos()
	local kind = self.selection:HandleAt(x, y, ix.gratua.Scale(self.HANDLE_SIZE))
	if (!kind and (input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT))) then
		kind = "move"
	end

	if (self.selection:Begin(x, y, kind)) then
		self:MouseCapture(true)
	end
end

function CANVAS:OnCursorMoved(x, y)
	if (self.pan) then
		self.selection:Pan(x - self.pan.x, y - self.pan.y)
		self.pan.x, self.pan.y = x, y

		return
	end

	if (self.selection.drag and self.selection:Drag(x, y)) then
		self:OnSelectionChanged()
	end
end

function CANVAS:OnMouseWheeled(delta)
	if (!self.pan) then
		local x, y = self:CursorPos()
		if (self.selection:ZoomAt(x, y, self.ZOOM_STEP ^ delta)) then
			self:OnViewChanged()
		end
	end

	return true
end

function CANVAS:OnMouseReleased(code)
	if (code == MOUSE_MIDDLE and self.pan) then
		self.pan = nil
		self:MouseCapture(false)
		self:SetCursor("crosshair")

		return
	end

	if (code != MOUSE_LEFT or self.pan) then return end

	self.selection:Finish()
	self:MouseCapture(false)
end

function CANVAS:ResetView()
	self.selection:Finish()
	self.pan = nil
	self:MouseCapture(false)
	self:SetCursor("crosshair")
	self.selection:ResetView()
	self:OnViewChanged()
end

function CANVAS:CancelInput()
	self.selection:Cancel()
	self.pan = nil
	self:MouseCapture(false)
end

function CANVAS:OnRemove()
	self:CancelInput()
end

function CANVAS:OnSelectionChanged()
end

function CANVAS:OnViewChanged()
end

function CANVAS:Paint(width, height)
	local GC = ix.gratua
	local frame = self.selection.frame

	surface.SetDrawColor(GC.colors.bg)
	surface.DrawRect(0, 0, width, height)

	if (!self.texture or !frame) then return end

	local target = self.target
	local output = target and !target.removed and target.initialized and target.outputResource
	local texture = output and output == target.compositionResource and output.inUse and output.texture or self.texture

	ix.worldPanel.uvPreviewMaterial = ix.worldPanel.uvPreviewMaterial or CreateMaterial("ixWorldPanelUVPreview", "UnlitGeneric", {
		["$basetexture"] = texture:GetName(),
		["$vertexcolor"] = 1,
		["$vertexalpha"] = 1,
		["$ignorez"] = 1
	})

	local material = ix.worldPanel.uvPreviewMaterial
	if (material:GetTexture("$basetexture") != texture) then
		material:SetTexture("$basetexture", texture)
	end

	surface.SetMaterial(material)
	surface.SetDrawColor(color_white)
	surface.DrawTexturedRect(frame.x, frame.y, frame.width, frame.height)

	local uv = self.selection.uv
	local x, y = frame.x + uv.left * frame.width, frame.y + uv.top * frame.height
	local w, h = (uv.right - uv.left) * frame.width, (uv.bottom - uv.top) * frame.height

	surface.SetDrawColor(0, 0, 0, 170)
	surface.DrawRect(frame.x, frame.y, frame.width, y - frame.y)
	surface.DrawRect(frame.x, y + h, frame.width, frame.y + frame.height - y - h)
	surface.DrawRect(frame.x, y, x - frame.x, h)
	surface.DrawRect(x + w, y, frame.x + frame.width - x - w, h)

	surface.SetDrawColor(color_white)
	surface.DrawOutlinedRect(x, y, w, h, math.max(1, GC.Scale(2)))

	surface.SetDrawColor(GC.colors.red)
	local size = GC.Scale(self.HANDLE_SIZE)
	for _, corner in ipairs({{x, y}, {x + w, y}, {x, y + h}, {x + w, y + h}}) do
		surface.DrawRect(corner[1] - size * 0.5, corner[2] - size * 0.5, size, size)
	end
end

vgui.Register("ixGCWorldPanelUVCanvas", CANVAS, "EditablePanel")

local PANEL = {}
PANEL.WIDTH = 1080
PANEL.HEIGHT = 820
PANEL.SIDEBAR_WIDTH = 230
PANEL.BOUND_KEYS = {"left", "top", "right", "bottom"}
PANEL.BOUND_PHRASES = {
	left = "gcRTUVLeft",
	top = "gcRTUVTop",
	right = "gcRTUVRight",
	bottom = "gcRTUVBottom"
}

function PANEL:AddLabel(parent, text, height)
	local GC = ix.gratua
	local label = parent:Add("DLabel")
	label:Dock(TOP)
	label:SetTall(GC.Scale(height))
	label:SetFont(GC.GetFont("cond", 20))
	label:SetTextColor(GC.colors.tx)
	label:SetWrap(true)
	label:SetText(text)

	return label
end

function PANEL:AddAction(parent, phrase, callback)
	local button = parent:Add("ixGratuaButton")
	button:Dock(TOP)
	button:DockMargin(0, ix.gratua.Scale(12), 0, 0)
	button:SetTall(ix.gratua.Scale(44))
	button:SetTextSizeRef(20)
	button:SetButtonStyle("outline")
	button:SetActiveText(L(phrase))
	button.DoClick = callback

	return button
end

function PANEL:Init()
	ix.worldPanel.uvEditorPending = self
	self:SetVisible(false)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	local GC = ix.gratua
	self:SetSize(
		math.min(ScrW() - GC.Scale(32), GC.Scale(self.WIDTH)),
		math.min(ScrH() - GC.Scale(32), GC.Scale(self.HEIGHT))
	)
	self:SetTitle(L("gcRTUVEditorTitle"))
	self:SetFX("clean")

	self.materialLabel = self:AddLabel(self, "", 44)

	self.status = self:Add("DLabel")
	self.status:Dock(BOTTOM)
	self.status:SetTall(GC.Scale(60))
	self.status:SetFont(GC.GetFont("cond", 20))
	self.status:SetTextColor(GC.colors.txDim)
	self.status:SetWrap(true)

	local body = self:Add("EditablePanel")
	body:SetMouseInputEnabled(true)
	body:Dock(FILL)

	local sidebar = body:Add("DScrollPanel")
	sidebar:Dock(RIGHT)
	sidebar:SetWide(GC.Scale(self.SIDEBAR_WIDTH))
	sidebar:DockMargin(GC.Scale(20), 0, 0, 0)
	self:AddLabel(sidebar, L("gcRTUVEditorHint"), 104)
	self:AddLabel(sidebar, L("gcRTUVZoomHint"), 64)
	self.zoomLabel = self:AddLabel(sidebar, L("gcRTUVZoom", 100), 24)
	self.fitButton = self:AddAction(sidebar, "gcRTUVFit", function() self.canvas:ResetView() end)

	self.bounds = {}
	for _, key in ipairs(self.BOUND_KEYS) do
		self:AddLabel(sidebar, L(self.BOUND_PHRASES[key]), 24)
		local entry = sidebar:Add("ixGratuaEntry")
		entry:Dock(TOP)
		entry:DockMargin(0, 0, 0, GC.Scale(8))
		entry:SetTall(GC.Scale(36))
		entry:SetUpdateOnType(true)
		entry.OnValueChange = function() self:ReadBounds() end
		self.bounds[key] = entry
	end

	self.flipXButton = self:AddAction(sidebar, "gcRTUVFlipX", function() self:ToggleFlip("x") end)
	self.flipYButton = self:AddAction(sidebar, "gcRTUVFlipY", function() self:ToggleFlip("y") end)
	self.previewButton = self:AddAction(sidebar, "gcRTUVPreview", function() self:Preview() end)
	self.copyButton = self:AddAction(sidebar, "gcRTUVCopy", function() self:CopyUV() end)

	self:AddAction(sidebar, "gcRTUVFull", function()
		self.canvas.selection:SetUV(nil)
		self:RefreshBounds()
	end)
	self:AddAction(sidebar, "gcRTUVRestore", function() self:Restore() end)

	self.canvas = body:Add("ixGCWorldPanelUVCanvas")
	self.canvas:Dock(FILL)
	self.canvas.OnSelectionChanged = function() self:RefreshBounds() end
	self.canvas.OnViewChanged = function() self:RefreshZoom() end

	self.uvEditorReady = true
end

function PANEL:SetTarget(entity, target, texture, materialName)
	self.entity = entity
	self.target = target
	self.originalUV = assert(ix.worldPanel.ResolveUV(target.uv))
	self.originalFlipX = target.flipX == true
	self.originalFlipY = target.flipY == true

	self.materialLabel:SetText(materialName)
	self.canvas.target = target
	self.canvas:SetTexture(texture)
	self.canvas.selection:SetUV(self.originalUV)

	self:RefreshBounds()
end

function PANEL:HasTarget()
	return IsValid(self.entity) and self.target and !self.target.removed
		and (!self.target.model or self.entity:GetModel() == self.target.model)
end

function PANEL:RefreshZoom()
	self.zoomLabel:SetText(L("gcRTUVZoom", self.canvas.selection.zoom * 100))
end

function PANEL:RefreshBounds()
	self.updatingFields = true

	for _, key in ipairs(self.BOUND_KEYS) do
		local entry = self.bounds[key]
		entry:SetValue(string.format("%.17g", self.canvas.selection.uv[key]))
		entry:SetValidity("ok")
	end

	self.updatingFields = false
	self.invalidBounds = false

	self.previewButton:SetEnabled(self:HasTarget())
	self.copyButton:SetEnabled(true)
	self:RefreshFlips()

	self.status:SetText(L("gcRTUVDraft"))
end

function PANEL:RefreshFlips()
	local available = self:HasTarget() and isfunction(self.target.SetFlip)
	self.flipXButton:SetEnabled(available)
	self.flipYButton:SetEnabled(available)
	self.flipXButton:SetButtonStyle(self.target and self.target.flipX and "solid" or "outline")
	self.flipYButton:SetButtonStyle(self.target and self.target.flipY and "solid" or "outline")
end

function PANEL:ToggleFlip(axis)
	if (!self:HasTarget() or !isfunction(self.target.SetFlip)) then return false end
	if (axis != "x" and axis != "y") then return false end

	local flipX, flipY = self.target.flipX == true, self.target.flipY == true
	if (axis == "x") then
		flipX = !flipX
	else
		flipY = !flipY
	end

	if (!self.target:SetFlip(flipX, flipY)) then return false end

	self:RefreshFlips()

	return true
end

function PANEL:ReadBounds()
	if (self.updatingFields) then return end

	local uv = {}

	for _, key in ipairs(self.BOUND_KEYS) do
		uv[key] = tonumber(self.bounds[key]:GetValue())
	end

	local valid = self.canvas.selection:SetUV(uv)
	self.invalidBounds = !valid

	for _, key in ipairs(self.BOUND_KEYS) do
		self.bounds[key]:SetValidity(valid and "ok" or "error")
	end

	self.previewButton:SetEnabled(valid and self:HasTarget())
	self.copyButton:SetEnabled(valid)
	self.status:SetText(L(valid and "gcRTUVDraft" or "gcRTUVInvalid"))
end

function PANEL:Preview()
	if (self.invalidBounds or !self:HasTarget()) then return false end

	local uv = self.canvas.selection:GetUV()
	local success = self.target:SetUV(uv)
	if (!success) then
		self.status:SetText(L("gcRTUVUnavailable"))

		return false
	end

	self.status:SetText(L("gcRTUVPreviewed"))

	return true
end

function PANEL:Restore()
	if (!self:HasTarget()) then return false end

	local success = self.target:SetUV(self.originalUV)
	if (!success) then return false end

	if (isfunction(self.target.SetFlip) and !self.target:SetFlip(self.originalFlipX, self.originalFlipY)) then
		return false
	end

	self.canvas.selection:SetUV(self.originalUV)
	self:RefreshBounds()

	return true
end

function PANEL:GetRegistration()
	local flipX = self.target and self.target.flipX == true or false
	local flipY = self.target and self.target.flipY == true or false

	return self.canvas.selection:ToLua()..",\nflipX = "..tostring(flipX)..",\nflipY = "..tostring(flipY)
end

function PANEL:CopyUV()
	if (self.invalidBounds) then return false end

	SetClipboardText(self:GetRegistration())
	self.status:SetText(L("gcRTUVCopied"))

	return true
end

function PANEL:OnRemove()
	if (IsValid(self.canvas)) then
		self.canvas:CancelInput()
	end

	if (ix.worldPanel.uvEditor == self) then
		ix.worldPanel.uvEditor = nil
	end

	if (ix.worldPanel.uvEditorPending == self) then
		ix.worldPanel.uvEditorPending = nil
	end
end

vgui.Register("ixGCWorldPanelUVEditor", PANEL, "ixGratuaFrame")
