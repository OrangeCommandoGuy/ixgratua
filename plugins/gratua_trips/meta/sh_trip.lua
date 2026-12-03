local TRIP = ix.meta.trip or {}
TRIP.__index = TRIP
TRIP.uniqueID = ""
TRIP.name = ""
TRIP.description = ""
TRIP.duration = 15
TRIP.thinkRate = 0
TRIP.panel = false
TRIP.camera = false
TRIP.startSound = ""
TRIP.endSound = ""

function TRIP:__tostring()
	return "trip["..self.uniqueID.."]"
end

function TRIP:__eq(other)
	return self:GetID() == other:GetID()
end

function TRIP:GetID()
	return self.uniqueID
end

function TRIP:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name
end

function TRIP:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description
end

function TRIP:GetDuration()
	return self.duration
end

function TRIP:GetProgress(info)
	if (!info or !info.startTime or !info.endTime) then return 0 end

	local span = info.endTime - info.startTime
	if (span <= 0) then return 0 end

	return math.Clamp((CurTime() - info.startTime) / span, 0, 1)
end

function TRIP:GetElapsed(info)
	if (!info or !info.startTime) then return 0 end

	return math.max(0, CurTime() - info.startTime)
end

function TRIP:RegisterPanel(name, PANEL, base)
	if (!isstring(name) or name == "") then
		ErrorNoHalt("[trips] RegisterPanel called without a valid panel name\n")
		return
	end

	self.panel = self.panel or name

	if (CLIENT) then
		vgui.Register(name, PANEL or {}, base or "EditablePanel")
	end

	return name
end

function TRIP:OnStart(client, info)
end

function TRIP:OnThink(client, info)
end

function TRIP:OnEnd(client, info)
end

function TRIP:Paint(width, height, info)
end

function TRIP:RenderScreenspaceEffects(info)
end

function TRIP:PostDrawOpaque(info, bDrawingDepth, bDrawingSkybox, bDraw3DSkybox)
end

function TRIP:Think(info)
end

ix.meta.trip = TRIP
