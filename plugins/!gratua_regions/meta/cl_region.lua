local REGION = ix.meta.region or {}

local geo = ix.region.geo
local surface = surface
local cam = cam
local render = render

local function Project(x, y, z)
	local v = Vector(x, y, z):ToScreen()

	return v.x, v.y, v.visible
end

function REGION:DrawGround(color)
	local verts = self.verts
	if (!verts or #verts < 3) then return end

	local poly = {}

	for i = 1, #verts do
		local sx, sy, vis = Project(verts[i].x, verts[i].y, self.zMin)
		if (!vis) then return end

		poly[i] = {x = sx, y = sy}
	end

	surface.SetDrawColor(color.r, color.g, color.b, color.a or 40)
	draw.NoTexture()
	surface.DrawPoly(poly)

	surface.SetDrawColor(color.r, color.g, color.b, 255)

	for i = 1, #poly do
		local a = poly[i]
		local b = poly[(i % #poly) + 1]
		surface.DrawLine(a.x, a.y, b.x, b.y)
	end
end

function REGION:DrawEditorHandles(color)
	local verts = self.verts
	if (!verts) then return end

	for i = 1, #verts do
		local v = verts[i]
		local bx, by, bvis = Project(v.x, v.y, self.zMin)
		local tx, ty, tvis = Project(v.x, v.y, self.zMax)

		if (bvis) then
			surface.SetDrawColor(color.r, color.g, color.b, 120)

			if (tvis) then
				surface.DrawLine(bx, by, tx, ty)
			end

			surface.SetDrawColor(color.r, color.g, color.b, 255)
			surface.DrawRect(bx - 3, by - 3, 6, 6)
		end
	end
end

ix.meta.region = REGION
