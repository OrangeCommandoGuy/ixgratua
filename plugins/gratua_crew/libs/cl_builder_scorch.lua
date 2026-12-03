ix.crew = ix.crew or {}

local MAX_CONTACTS = 64
local CONTACT_LIFE = 0.75
local CONTACT_FADE = 0.25
local HEAT_LIFE = 0.6
local HEAT_FADE = 0.3
local MAX_COMPONENT = 65536
local MIN_NORMAL_LENGTH_SQR = 0.000001
local BASIS_PARALLEL_LIMIT = 0.9
local MERGE_DISTANCE_SQR = 1
local MERGE_NORMAL_DOT = 0.98
local contacts = {}
local lastDrawFrame
local upAxis = Vector(0, 0, 1)
local sideAxis = Vector(0, 1, 0)

local function SurfaceMaterial(name, sources, additive)
	for index, path in ipairs(sources) do
		local source = Material(path)
		local texture = !source:IsError() and source:GetTexture("$basetexture")

		if (texture and !texture:IsErrorTexture()) then
			local material = CreateMaterial(name..index, "UnlitGeneric", {
				["$basetexture"] = texture:GetName(),
				["$vertexcolor"] = "1",
				["$vertexalpha"] = "1",
				["$translucent"] = "1",
				["$additive"] = additive and "1" or "0",
				["$ignorez"] = "0",
				["$nocull"] = "0"
			})

			if (!material:IsError()) then return material end
		end
	end
end

local burnMaterial = SurfaceMaterial("ixCrewBuilderScorchBurn", {
	"particle/smokesprites_0001",
	"particle/smokesprites_0002"
}, false)
local heatMaterial = SurfaceMaterial("ixCrewBuilderScorchHeat", {
	"particle/particle_glow_05_addnofog",
	"sprites/light_glow02_add"
}, true)
local layers = {
	{
		width = 12,
		height = 6,
		lift = 0.2,
		material = burnMaterial,
		color = Color(18, 9, 7),
		alpha = 155,
		life = CONTACT_LIFE,
		fade = CONTACT_FADE
	},
	{
		width = 10,
		height = 5,
		lift = 0.22,
		material = heatMaterial,
		color = Color(223, 62, 50),
		alpha = 180,
		life = HEAT_LIFE,
		fade = HEAT_FADE
	},
	{
		width = 6,
		height = 3,
		lift = 0.24,
		material = burnMaterial,
		color = Color(8, 4, 3),
		alpha = 230,
		life = CONTACT_LIFE,
		fade = CONTACT_FADE
	}
}

local function MakeQuad(position, normal, tangent, across, layer)
	local centre = position + normal * layer.lift
	local horizontal = tangent * (layer.width * 0.5)
	local vertical = across * (layer.height * 0.5)

	return {
		centre - horizontal - vertical,
		centre - horizontal + vertical,
		centre + horizontal + vertical,
		centre + horizontal - vertical
	}
end

local function IsFiniteVector(value)
	return isvector(value) and value.x == value.x and value.y == value.y and value.z == value.z
		and math.abs(value.x) <= MAX_COMPONENT and math.abs(value.y) <= MAX_COMPONENT
		and math.abs(value.z) <= MAX_COMPONENT
end

function ix.crew.AddBuilderScorch(position, normal, hitEntity)
	if (!burnMaterial or !heatMaterial or !IsFiniteVector(position) or !IsFiniteVector(normal)
		or normal:LengthSqr() < MIN_NORMAL_LENGTH_SQR) then
		return false
	end

	if (hitEntity != nil) then
		if (!isentity(hitEntity)) then return false end

		if (hitEntity.IsWorld and hitEntity:IsWorld()) then
			hitEntity = nil
		elseif (!IsValid(hitEntity) or !hitEntity.WorldToLocal or !hitEntity.LocalToWorld) then
			return false
		end
	end

	local unitNormal = normal:GetNormalized()
	local storedPosition = hitEntity and hitEntity:WorldToLocal(position)
		or Vector(position.x, position.y, position.z)
	local storedNormal = hitEntity and hitEntity:WorldToLocal(position + unitNormal) - storedPosition
		or unitNormal
	ix.crew.SweepBuilderScorches()

	for index = #contacts, 1, -1 do
		local previous = contacts[index]

		if (previous.entity == hitEntity and previous.position:DistToSqr(storedPosition) <= MERGE_DISTANCE_SQR
			and previous.normal:Dot(storedNormal) >= MERGE_NORMAL_DOT) then
			table.remove(contacts, index)
		end
	end

	local axis = math.abs(unitNormal.z) < BASIS_PARALLEL_LIMIT and upAxis or sideAxis
	local tangent = unitNormal:Cross(axis):GetNormalized()
	local across = unitNormal:Cross(tangent)
	local contact = {
		quads = {},
		entity = hitEntity,
		createdAt = CurTime(),
		position = storedPosition,
		normal = storedNormal
	}

	for index, layer in ipairs(layers) do
		local points = MakeQuad(position, unitNormal, tangent, across, layer)

		if (hitEntity) then
			for vertexIndex, point in ipairs(points) do
				points[vertexIndex] = hitEntity:WorldToLocal(point)
			end
		end

		contact.quads[index] = points
	end

	if (#contacts >= MAX_CONTACTS) then
		table.remove(contacts, 1)
	end

	contacts[#contacts + 1] = contact

	return true
end

function ix.crew.SweepBuilderScorches()
	local now = CurTime()

	for index = #contacts, 1, -1 do
		local contact = contacts[index]

		if (now < contact.createdAt or now - contact.createdAt >= CONTACT_LIFE
			or (contact.entity and !IsValid(contact.entity))) then
			table.remove(contacts, index)
		end
	end

	return #contacts
end

local function DrawContacts(now)
	for _, contact in ipairs(contacts) do
		for index, layer in ipairs(layers) do
			local fade = math.Clamp((layer.life - (now - contact.createdAt)) / layer.fade, 0, 1)

			if (fade > 0) then
				local points = contact.quads[index]
				local entity = contact.entity
				layer.color.a = layer.alpha * fade
				render.SetMaterial(layer.material)

				if (entity) then
					render.DrawQuad(
						entity:LocalToWorld(points[1]),
						entity:LocalToWorld(points[2]),
						entity:LocalToWorld(points[3]),
						entity:LocalToWorld(points[4]),
						layer.color
					)
				else
					render.DrawQuad(points[1], points[2], points[3], points[4], layer.color)
				end
			end
		end
	end

	return true
end

function ix.crew.DrawBuilderScorches(depth, skybox, skybox3D)
	ix.crew.SweepBuilderScorches()

	if (depth == true or skybox3D == true or render.GetRenderTarget()
		or lastDrawFrame == FrameNumber() or #contacts == 0) then
		return false
	end

	lastDrawFrame = FrameNumber()
	local ok, result = xpcall(DrawContacts, debug.traceback, CurTime())

	if (!ok) then
		ErrorNoHalt("[gratua] builder scorch: "..tostring(result).."\n")

		return false
	end

	return result == true
end

hook.Add("Think", "ixCrewBuilderScorches", function()
	ix.crew.SweepBuilderScorches()
end)

hook.Add("PostDrawTranslucentRenderables", "ixCrewBuilderScorches", function(depth, skybox, skybox3D)
	ix.crew.DrawBuilderScorches(depth, skybox, skybox3D)
end)
