local PLUGIN = PLUGIN

function PLUGIN:PreRender()
	ix.worldPanel.Update()
end

function PLUGIN:PreDrawOpaqueRenderables(drawingDepth, drawingSkybox, drawing3DSkybox)
	if (drawingDepth or drawingSkybox or drawing3DSkybox) then return end

	ix.worldPanel.UpdateView(true)
end

function PLUGIN:NotifyShouldTransmit(entity, shouldTransmit)
	for panelSurface in pairs(ix.worldPanel.surfaces) do
		if (panelSurface.entity == entity) then
			panelSurface:NotifyShouldTransmit(shouldTransmit)
		end
	end
end

function PLUGIN:InputMouseApply(cmd, x, y)
	local focused = ix.worldPanel.GetFocused()
	if (!focused) then return end

	focused:MoveCursor(x, y)

	return true
end

function PLUGIN:WorldPanelButtonDown(client, code)
	if (client != LocalPlayer() or !IsFirstTimePredicted()) then return end
	if (code != MOUSE_LEFT and code != MOUSE_RIGHT and code != MOUSE_MIDDLE) then return end

	local focused = ix.worldPanel.GetFocused()

	if (focused) then
		focused:Press(code)
	end
end

function PLUGIN:PlayerButtonUp(client, code)
	if (client != LocalPlayer() or !IsFirstTimePredicted()) then return end

	local focused = ix.worldPanel.GetFocused()

	if (focused) then
		focused.cursor:Release(code)
	end
end

function PLUGIN:CreateMove(cmd)
	local focused = ix.worldPanel.GetFocused()
	local client = LocalPlayer()
	if (!IsValid(client)) then return end
	if (!focused and !IsValid(client:Get3D2DInteraction())) then return end

	local weapon = client:GetActiveWeapon()
	if (IsValid(weapon)) then
		cmd:SelectWeapon(weapon)
	end

	if (!focused) then return end

	cmd:RemoveKey(IN_ATTACK)
	cmd:RemoveKey(IN_ATTACK2)
	cmd:ClearMovement()
	local wheel = cmd:GetMouseWheel()

	if (wheel != 0) then
		focused:Scroll(wheel)
	end
end

function PLUGIN:PlayerBindPress(client, bind)
	if (client != LocalPlayer()) then return end

	if ((bind == "invnext" or bind == "invprev") and IsValid(client:Get3D2DInteraction())) then
		return true
	end

	if (!ix.worldPanel.GetFocused()) then return end

	if (bind == "+attack" or bind == "+attack2" or bind == "invnext" or bind == "invprev") then
		return true
	end
end
