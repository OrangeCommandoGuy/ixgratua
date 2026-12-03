if (!ix.camera or !ix.camera.RegisterStage) then return end

local WR_TIME_LIMIT = 3

local cvarFX = CreateClientConVar(
	"ix_movement_camerafx",
	"1",
	true,
	false,
	"gratua_movement camera lean/bob/tilt FX (0 to isolate camera-caused jitter)"
)

local function Predicted(client, id, name, fallback)
	local get = client["GetixMove_"..id.."_"..name]
	if (get) then
		return get(client)
	end

	return fallback
end

ix.camera.RegisterStage("ixMovementFX", {
	Apply = function(self, rig, state, frame)
		local client = state.client
		if (!IsValid(client) or !client:Alive()) then return end
		if (!cvarFX:GetBool()) then return end

		local ft = state.ft

		rig.ixMoveRoll = rig.ixMoveRoll or 0
		rig.ixMovePitch = rig.ixMovePitch or 0
		rig.ixMoveBob = rig.ixMoveBob or 0

		local targetRoll, targetPitch, targetBob = 0, 0, 0

		if (Predicted(client, "wallrun", "WallRunning", client.ixWallRunning)) then
			local slipping = (CurTime() - (client.ixWallRunStart or 0)) > WR_TIME_LIMIT
			local lean = slipping and 6 or 14
			local right = Predicted(client, "wallrun", "SideRight", client.ixWallRunSide == "right")

			targetRoll = right and -lean or lean
			targetBob = math.sin(CurTime() * 9) * 1.2
		elseif (Predicted(client, "slide", "Sliding", client.ixSliding)) then
			targetRoll = -4
			targetPitch = 3
		elseif (Predicted(client, "jumppack", "Thrusting", client.ixThrusting)) then
			if (client:KeyDown(IN_MOVERIGHT)) then
				targetRoll = 7
			elseif (client:KeyDown(IN_MOVELEFT)) then
				targetRoll = -7
			end

			if (client:KeyDown(IN_FORWARD)) then
				targetPitch = 7
			elseif (client:KeyDown(IN_BACK)) then
				targetPitch = -7
			end
		elseif (isvector(client.ixDodge)) then
			local ang = client:EyeAngles()
			local dir = client.ixDodge

			targetPitch = dir:Dot(ang:Forward()) * 6
			targetRoll = dir:Dot(ang:Right()) * 9
			targetBob = -2
		end

		rig.ixMoveRoll = ix.movement.Damp(rig.ixMoveRoll, targetRoll, 6, ft)
		rig.ixMovePitch = ix.movement.Damp(rig.ixMovePitch, targetPitch, 4, ft)
		rig.ixMoveBob = ix.movement.Damp(rig.ixMoveBob, targetBob, 4, ft)

		frame.angles = frame.angles + Angle(rig.ixMovePitch, 0, rig.ixMoveRoll)

		if (client.ixTraversal) then
			local duration = client.ixTraversalDuration or 0.5
			local progress = math.Clamp((CurTime() - (client.ixTraversalTime or 0)) / duration, 0, 1)

			if (progress < 1) then
				local side = client.ixTraversalSide or "forward"
				local curve, pitchAmt, rollAmt

				if (client.ixTraversal == "vault") then
					curve, pitchAmt, rollAmt = math.sin(progress * math.pi), 3, 4
				else
					curve, pitchAmt, rollAmt = math.sin(progress * math.pi) ^ 2, 2, 5
				end

				local roll = curve * (rollAmt * 0.375)

				if (side == "left") then
					roll = -curve * rollAmt
				elseif (side == "right") then
					roll = curve * rollAmt
				end

				frame.angles = frame.angles + Angle(curve * pitchAmt, 0, roll)
			end
		end

		if (math.abs(rig.ixMoveBob) > 0.01) then
			frame.origin = frame.origin + frame.angles:Up() * rig.ixMoveBob
		end
	end
})
