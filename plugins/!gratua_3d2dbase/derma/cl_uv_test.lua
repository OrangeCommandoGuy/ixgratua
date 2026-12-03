local PANEL = {}
PANEL.GRID_CELLS = 10
PANEL.MARKER_FRACTION = 0.12
PANEL.EDGE_THICKNESS = 3

local gridColors = {Color(14, 14, 14), Color(36, 34, 30)}
local lineColor = Color(112, 108, 96)
local textColor = Color(250, 240, 196)
local cornerColors = {
	Color(223, 62, 50),
	Color(100, 198, 128),
	Color(110, 174, 230),
	Color(238, 192, 72)
}
local cornerLabels = {"(0, 0)", "(1, 0)", "(0, 1)", "(1, 1)"}

local function CanvasScale(value)
	return ix.gratua.Scale(value) / ix.gratua.Scale(1)
end

function PANEL:Paint(width, height)
	local cellWidth, cellHeight = width / self.GRID_CELLS, height / self.GRID_CELLS

	for row = 0, self.GRID_CELLS - 1 do
		for column = 0, self.GRID_CELLS - 1 do
			surface.SetDrawColor(gridColors[(row + column) % 2 + 1])
			surface.DrawRect(column * cellWidth, row * cellHeight, cellWidth, cellHeight)
		end
	end

	local markerWidth, markerHeight = width * self.MARKER_FRACTION, height * self.MARKER_FRACTION

	for index = 1, #cornerColors do
		local right = (index - 1) % 2 == 1
		local bottom = index > 2

		surface.SetDrawColor(cornerColors[index])
		surface.DrawRect(
			right and width - markerWidth or 0,
			bottom and height - markerHeight or 0,
			markerWidth,
			markerHeight
		)
	end

	surface.SetDrawColor(lineColor)

	for row = 0, self.GRID_CELLS - 1 do
		for column = 0, self.GRID_CELLS - 1 do
			surface.DrawOutlinedRect(column * cellWidth, row * cellHeight, cellWidth, cellHeight)
		end
	end

	surface.SetDrawColor(textColor)
	surface.DrawOutlinedRect(0, 0, width, height, CanvasScale(self.EDGE_THICKNESS))

	local inset = CanvasScale(16)

	for index = 1, #cornerLabels do
		local right = (index - 1) % 2 == 1
		local bottom = index > 2

		draw.SimpleText(
			cornerLabels[index],
			"GCButtonFont3D2D",
			right and width - inset or inset,
			bottom and height - inset or inset,
			textColor,
			right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT,
			bottom and TEXT_ALIGN_BOTTOM or TEXT_ALIGN_TOP
		)
	end

	draw.SimpleText(
		L("gcRTUVTitle"),
		"GCTitleFont3D2D",
		width * 0.5,
		height * 0.35,
		textColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	draw.SimpleText(
		"(0.5, 0.5)",
		"GCButtonFont3D2D",
		width * 0.5,
		height * 0.5,
		textColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	draw.SimpleText(
		L("gcRTUVAxisU"),
		"GCButtonFont3D2D",
		width * 0.5,
		inset,
		textColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)

	draw.SimpleText(
		L("gcRTUVAxisV"),
		"GCButtonFont3D2D",
		inset,
		height * 0.5,
		textColor,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCWorldPanelUV", PANEL, "ixGC3D2DBase")
