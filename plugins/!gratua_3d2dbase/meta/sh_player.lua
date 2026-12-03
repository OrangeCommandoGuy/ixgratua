local PLAYER = FindMetaTable("Player")

function PLAYER:Set3D2DInteraction(ent)
	if (self:GetNetVar("ix3D2DEnt") == ent) then return end

	if (CLIENT and !ent) then
		netstream.Start("ix3D2DStopInteraction")
		return
	end

	local entityToSend = !IsValid(ent) and self:GetNetVar("ix3D2DEnt") or ent

	if ((!ent or !IsValid(entityToSend)) and IsValid(entityToSend)) then
		if (entityToSend:GetCurrentShot() != entityToSend.startingShot) then
			entityToSend:SetCurrentShot(entityToSend.startingShot)
		end
	end

	self:SetNetVar("ix3D2DEnt", ent)

	if (SERVER) then
		netstream.Start(
			self,
			(IsValid(ent) and "ix3D2DInteractionStart" or "ix3D2DInteractionEnd"),
			IsValid(entityToSend) and entityToSend or false
		)
	end
end

function PLAYER:Get3D2DInteraction()
	return self:GetNetVar("ix3D2DEnt")
end

if (CLIENT) then
	function PLAYER:Disable3D2DParallax(bool)
		self.ixDisableParallax = bool
	end

	function PLAYER:Disable3D2DMouseTracking(bool)
		self.ixDisable3D2DMouseEvents = bool
	end
end
