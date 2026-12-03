local PLUGIN = PLUGIN

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	local wep = IsValid(client) and client:GetActiveWeapon()

	if (IsValid(wep) and wep.scope and ix.scope and ix.scope.Draw) then
		ix.scope.Draw(wep)
	end

	if (ix.suppress and ix.suppress.Paint) then
		ix.suppress.Paint()
	end

	if (ix.wepDebug and ix.wepDebug.DrawHUD) then
		ix.wepDebug.DrawHUD()
	end

	if (ix.melee and ix.melee.DrawTargetBar) then
		ix.melee.DrawTargetBar()
	end

	if (ix.wepStatus and ix.wepStatus.DrawTargetBar) then
		ix.wepStatus.DrawTargetBar()
	end

	if (ix.lockon) then
		ix.lockon.Think()
		ix.lockon.Draw()
	end

	if (ix.wepCustom and ix.wepCustom.Draw) then
		ix.wepCustom:Draw()
	end
end

function PLUGIN:Think()
	if (ix.wepCustom and ix.wepCustom.Think) then
		ix.wepCustom:Think()
	end
end

function PLUGIN:PlayerButtonDown(client, button)
	if (!IsFirstTimePredicted()) then return end
	if (!ix.wepCustom or !ix.wepCustom.OnButtonDown) then return end
	if (ix.gratua.IsInputBlocked() and !ix.wepCustom:IsOpen()) then return end

	ix.wepCustom:OnButtonDown(button)
end

function PLUGIN:CreateMove(cmd)
	if (ix.wepCustom and ix.wepCustom.FreezeCommand) then
		ix.wepCustom:FreezeCommand(cmd)
	end
end

function PLUGIN:CalcView(client, pos, angles, fov)
	if (ix.wepCustom and ix.wepCustom:IsActive()) then
		return ix.wepCustom:GetView(client)
	end
end

function PLUGIN:ShouldHide3D2DHUD()
	if (ix.wepCustom and ix.wepCustom:IsActive()) then
		return true
	end
end

function PLUGIN:PostDrawTranslucentRenderables(bDepth, bSky, _)
	if (ix.lockon and ix.lockon.Draw3D) then
		ix.lockon.Draw3D(bDepth, bSky)
	end

	if (ix.projectile and ix.projectile.DrawBeams) then
		ix.projectile.DrawBeams(bDepth, bSky)
	end

	if (ix.projectile and ix.projectile.DrawRings) then
		ix.projectile.DrawRings(bDepth, bSky)
	end

	if (ix.wepDebug and ix.wepDebug.Draw3D) then
		ix.wepDebug.Draw3D(bDepth, bSky)
	end

	if (ix.melee and ix.melee.DrawTrails) then
		ix.melee.DrawTrails(bDepth, bSky)
	end

	if (ix.wepCustom and ix.wepCustom.Draw3D2D) then
		ix.wepCustom:Draw3D2D(bDepth, bSky)
	end
end
