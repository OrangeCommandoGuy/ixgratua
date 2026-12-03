local SELECTION = ix.meta.worldPanelUVSelection or {}
SELECTION.__index = SELECTION
SELECTION.zoom = 1
SELECTION.centerU = 0.5
SELECTION.centerV = 0.5
SELECTION.MIN_ZOOM = 0.25
SELECTION.MAX_ZOOM = 16
SELECTION.MIN_VIEW_OVERLAP = 1

local CORNERS = {
	{
		kind = "tl",
		x = "left",
		y = "top",
		oppositeX = "right",
		oppositeY = "bottom"
	},
	{
		kind = "tr",
		x = "right",
		y = "top",
		oppositeX = "left",
		oppositeY = "bottom"
	},
	{
		kind = "bl",
		x = "left",
		y = "bottom",
		oppositeX = "right",
		oppositeY = "top"
	},
	{
		kind = "br",
		x = "right",
		y = "bottom",
		oppositeX = "left",
		oppositeY = "top"
	}
}

function SELECTION:New(value)
	local uv, err = ix.worldPanel.ResolveUV(value)
	if (!uv) then return nil, err end

	return setmetatable({uv = uv}, self)
end

function SELECTION:GetUV()
	local uv = self.uv

	return {left = uv.left, top = uv.top, right = uv.right, bottom = uv.bottom}
end

function SELECTION:SetUV(value)
	local uv, err = ix.worldPanel.ResolveUV(value)
	if (!uv) then return false, err end

	self.uv = uv

	return true
end

function SELECTION:SetFrame(width, height, textureWidth, textureHeight)
	if (!ix.worldPanel.IsFiniteNumber(width) or !ix.worldPanel.IsFiniteNumber(height)
		or !ix.worldPanel.IsFiniteNumber(textureWidth) or !ix.worldPanel.IsFiniteNumber(textureHeight)
		or width <= 0 or height <= 0 or textureWidth <= 0 or textureHeight <= 0) then
		self.frame = nil
		self.viewport = nil

		return false
	end

	self.viewport = {
		width = width,
		height = height,
		textureWidth = textureWidth,
		textureHeight = textureHeight
	}
	local scale = math.min(width / textureWidth, height / textureHeight) * self.zoom
	local drawWidth, drawHeight = textureWidth * scale, textureHeight * scale
	local overlapX = math.min(width, drawWidth, self.MIN_VIEW_OVERLAP)
	local overlapY = math.min(height, drawHeight, self.MIN_VIEW_OVERLAP)
	self.centerU = math.Clamp(
		self.centerU,
		(overlapX - width * 0.5) / drawWidth,
		1 + (width * 0.5 - overlapX) / drawWidth
	)
	self.centerV = math.Clamp(
		self.centerV,
		(overlapY - height * 0.5) / drawHeight,
		1 + (height * 0.5 - overlapY) / drawHeight
	)

	self.frame = {
		x = width * 0.5 - self.centerU * drawWidth,
		y = height * 0.5 - self.centerV * drawHeight,
		width = drawWidth,
		height = drawHeight
	}

	return true
end

function SELECTION:ZoomAt(x, y, factor)
	local frame, viewport = self.frame, self.viewport
	if (!frame or !viewport or self.drag or !ix.worldPanel.IsFiniteNumber(x)
		or !ix.worldPanel.IsFiniteNumber(y) or !ix.worldPanel.IsFiniteNumber(factor) or factor <= 0) then
		return false
	end

	local zoom = math.Clamp(self.zoom * factor, self.MIN_ZOOM, self.MAX_ZOOM)
	local ratio = zoom / self.zoom
	local u, v = (x - frame.x) / frame.width, (y - frame.y) / frame.height
	self.centerU = u - (x - viewport.width * 0.5) / (frame.width * ratio)
	self.centerV = v - (y - viewport.height * 0.5) / (frame.height * ratio)
	self.zoom = zoom

	return self:SetFrame(viewport.width, viewport.height, viewport.textureWidth, viewport.textureHeight)
end

function SELECTION:Pan(x, y)
	local frame, viewport = self.frame, self.viewport
	if (!frame or !viewport or self.drag or !ix.worldPanel.IsFiniteNumber(x)
		or !ix.worldPanel.IsFiniteNumber(y)) then return false end

	self.centerU = self.centerU - x / frame.width
	self.centerV = self.centerV - y / frame.height

	return self:SetFrame(viewport.width, viewport.height, viewport.textureWidth, viewport.textureHeight)
end

function SELECTION:ResetView()
	if (self.drag) then return false end

	self.zoom = 1
	self.centerU = 0.5
	self.centerV = 0.5

	local viewport = self.viewport
	if (!viewport) then return true end

	return self:SetFrame(viewport.width, viewport.height, viewport.textureWidth, viewport.textureHeight)
end

function SELECTION:UVAt(x, y, clamp)
	local frame = self.frame
	if (!frame) then return end

	local u, v = (x - frame.x) / frame.width, (y - frame.y) / frame.height
	if (!clamp and (u < 0 or u > 1 or v < 0 or v > 1)) then return end

	return math.Clamp(u, 0, 1), math.Clamp(v, 0, 1)
end

function SELECTION:HandleAt(x, y, radius)
	local frame = self.frame
	if (!frame) then return end

	for index = 1, #CORNERS do
		local corner = CORNERS[index]
		local cornerX = frame.x + self.uv[corner.x] * frame.width
		local cornerY = frame.y + self.uv[corner.y] * frame.height

		if (math.abs(x - cornerX) <= radius and math.abs(y - cornerY) <= radius) then
			return corner.kind
		end
	end
end

function SELECTION:Begin(x, y, kind)
	kind = kind or "select"
	local u, v = self:UVAt(x, y, kind != "select" and kind != "move")
	if (!u) then return false end

	local original = self:GetUV()

	if (kind == "move") then
		if (u < original.left or u > original.right or v < original.top or v > original.bottom) then
			return false
		end
	elseif (kind != "select") then
		local found

		for index = 1, #CORNERS do
			local corner = CORNERS[index]

			if (corner.kind == kind) then
				u, v = original[corner.oppositeX], original[corner.oppositeY]
				found = true
				break
			end
		end

		if (!found) then return false end
	end

	self.drag = {u = u, v = v, kind = kind, original = original}

	return true
end

function SELECTION:Drag(x, y)
	local drag = self.drag
	if (!drag) then return false end

	local u, v = self:UVAt(x, y, true)
	if (!u) then return false end

	if (drag.kind == "move") then
		local original = drag.original
		local deltaU = math.Clamp(u - drag.u, -original.left, 1 - original.right)
		local deltaV = math.Clamp(v - drag.v, -original.top, 1 - original.bottom)

		return self:SetUV({
			left = original.left + deltaU,
			top = original.top + deltaV,
			right = original.right + deltaU,
			bottom = original.bottom + deltaV
		})
	end

	return self:SetUV({
		left = math.min(drag.u, u),
		top = math.min(drag.v, v),
		right = math.max(drag.u, u),
		bottom = math.max(drag.v, v)
	})
end

function SELECTION:Finish()
	self.drag = nil

	return self:GetUV()
end

function SELECTION:Cancel()
	if (self.drag) then
		self:SetUV(self.drag.original)
		self.drag = nil
	end
end

function SELECTION:ToLua()
	local uv = self.uv

	return string.format("uv = {\n	left = %.17g,\n	top = %.17g,\n	right = %.17g,\n	bottom = %.17g\n}",
		uv.left, uv.top, uv.right, uv.bottom)
end

ix.meta.worldPanelUVSelection = SELECTION
