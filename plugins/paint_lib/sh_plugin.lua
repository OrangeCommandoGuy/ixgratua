PLUGIN.name = "Paint Lib"
PLUGIN.author = "Jaffies / plugin integration by naast"
PLUGIN.description = "Integrates Jaffies's paint lib."

local function load(path)
	AddCSLuaFile(path)
	if CLIENT then
		include(path)
	end
end

if CLIENT and BRANCH ~= 'x86-64' then
	print('paint library detoured mesh.Position to support (x, y, z) overload because gmod hasn\'t updated yet on non x64-86')
	local vec = Vector()
	local vecSetUnpacked = vec.SetUnpacked


	mesh.OldPosition = mesh.OldPosition or mesh.Position
	---@param x number|Vector
	---@param y? number
	---@param z? number
	---@overload fun(x: Vector)
	function mesh.Position(x, y, z)
		if y == nil then
			---@cast x Vector
			mesh.OldPosition(x)
			return
		end
		---@cast y number
		---@cast z number
		---@cast x number
		vecSetUnpacked(vec, x, y, z)
		mesh.OldPosition(vec)
	end
end

load('paint/cl_main.lua')
load('paint/cl_batch.lua')
load('paint/cl_lines.lua')
load('paint/cl_rects.lua')
load('paint/cl_rounded_boxes.lua')
load('paint/cl_outlines.lua')
load('paint/cl_blur.lua')
load('paint/cl_circles.lua')