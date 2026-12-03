--[[
	ix.shader.Panel - render-target plumbing for panel-surface units (crt,
	persist, and signal over a panel). A self-drawn panel opts in with one
	line after its Paint is defined:

		ix.shader.Panel(panel, "crt", "terminal_amber")
		ix.shader.Panel(panel, {{"persist", "phosphor"}, {"crt", "terminal_amber"}})

	The wrapper captures what the panel's own Paint draws into a render
	target and redraws it through the unit chain. Children paint on top
	untouched, so a diegetic screen should draw its content in Paint
	(draw.* / surface.*), not through child labels.

	Persist history render targets are keyed by stage + size, so panels of
	the same size REUSE them across opens (no RT leak; the pair is cleared
	when a fresh panel checks out). Two simultaneously visible persist
	panels of identical size would share ghosts - ration persistence to the
	two or three standing diegetic screens the atlas budgeted, not popups.
]]

local RT_FLAGS = bit.bor(4, 8, 256) -- clamp s/t, no depth

local function GetPanelRT(name, w, h, depth)
	return GetRenderTargetEx(name, w, h,
		RT_SIZE_LITERAL, depth or MATERIAL_RT_DEPTH_NONE, RT_FLAGS, 0, IMAGE_FORMAT_BGRA8888)
end

-- The CAPTURE target needs a depth buffer; the intermediate hops do not.
--
-- A panel that paints a child manually - SetPaintedManually + PaintManual from
-- inside its own Paint, which is how ixMenu composites its subpanels - runs
-- that child's drawing INSIDE this render target. A DModelPanel does its work
-- through cam.Start3D, and 3D rendering with nowhere to write depth simply
-- does not appear: the panel's flat layer came through and the model vanished,
-- with no error anywhere. Ordinary children paint after the wrapper and never
-- hit this, which is why it looks like "CRT breaks DModelPanel" rather than
-- "manually painted 3D children need depth".
--
-- The name carries the depth mode because render targets are cached globally
-- by name: asking for an existing name returns the ORIGINAL, flags and all, so
-- reusing the old name would have kept handing back the depthless one.
local CAPTURE_DEPTH = MATERIAL_RT_DEPTH_SEPARATE

local function NormalizeSpec(spec, preset, overrides)
	if (isstring(spec)) then
		return {{unit = spec, preset = preset, overrides = overrides}}
	end

	local stages = {}

	for i, s in ipairs(spec) do
		if (isstring(s)) then
			stages[i] = {unit = s}
		else
			stages[i] = {unit = s[1], preset = s[2], overrides = s[3]}
		end
	end

	return stages
end

-- RT-to-RT hops draw through render.DrawScreenQuad, which is pixel-exact
-- (measured - surface.DrawTexturedRect drifts content ~half a texel per hop
-- and the persist ping-pong ITERATES that into a diagonal smear). Only the
-- final single hop onto the panel goes through the surface path.
local function RunStageToTarget(mat)
	render.SetMaterial(mat)
	render.DrawScreenQuad()
end

local function RunStageToPanel(mat, w, h)
	surface.SetDrawColor(255, 255, 255, 255)
	surface.SetMaterial(mat)
	surface.DrawTexturedRect(0, 0, w, h)
end

-- blit for a chain that ends inside a render target (a trailing persist
-- writes its combined frame into the history, not onto the panel): a fully
-- neutralized crt pass - the unit-material path is the one measured to
-- rasterize reliably from inside the wrapper (an UnlitGeneric blit showed
-- only background here)
local blitParams = {
	grille = 0, barrel = 0, vignette = 0, bloomGain = 0,
	rollStrength = 0, convergence = 0, quantize = 0, rampEnable = 0,
	uvInset = 1 / 64
}

-- Measured live: a screenspace_general material drawn through the vgui
-- surface path receives TEXCOORD0 spanning [1/64, 63/64], while
-- render.DrawScreenQuad receives a true [0, 1]. Left uncorrected the panel's
-- content is magnified 64/62 (~3.2%) and stops lining up with the vgui
-- hit-boxes under it. Units that read uv take the inset per hop.
local SURFACE_UV_INSET = 1 / 64

--- Wraps (or updates) a panel with a unit chain. Calling again on a wrapped
-- panel just replaces the chain, so live preset tweaks are one call.
function ix.shader.Panel(panel, spec, preset, overrides)
	if (!IsValid(panel)) then return false end

	local state = panel.ixShaderPanel

	if (state) then
		state.stages = NormalizeSpec(spec, preset, overrides)
		return true
	end

	state = {stages = NormalizeSpec(spec, preset, overrides), hist = {}}
	panel.ixShaderPanel = state

	local originalPaint = panel.Paint

	panel.Paint = function(self, w, h)
		local pstate = self.ixShaderPanel
		local stages = pstate and pstate.stages

		if (!stages or #stages == 0 or w < 1 or h < 1 or !ix.shader.IsReady()) then
			if (originalPaint) then originalPaint(self, w, h) end
			return
		end

		-- fail open BEFORE capturing: with any unit material missing (pack
		-- not mounted, unknown unit) the panel paints plainly instead
		for k = 1, #stages do
			if (!ix.shader.GetMaterial(stages[k].unit)) then
				if (originalPaint) then originalPaint(self, w, h) end
				return
			end
		end

		-- capture the panel's own paint layer
		local src = GetPanelRT("ixShaderPanelSrcZ_" .. w .. "x" .. h, w, h, CAPTURE_DEPTH)

		render.PushRenderTarget(src)
			render.Clear(0, 0, 0, 0, true, true)
			cam.Start2D()
				if (originalPaint) then originalPaint(self, w, h) end

			cam.End2D()
		render.PopRenderTarget()

		for k = 1, #stages do
			local stage = stages[k]
			local mat = ix.shader.GetMaterial(stage.unit)

			-- per-frame override scratch: the caller's table stays untouched
			local o = stage.scratch or {}
			stage.scratch = o
			table.Empty(o)

			if (stage.overrides) then
				for key, value in pairs(stage.overrides) do
					o[key] = value
				end
			end

			-- only units that declare texel (crt) get the panel's texel size
			if (ix.shader.units[stage.unit].params.texel) then
				o.texel = 1 / w

				-- scanPitch is spacing in PIXELS; resolve it (override first,
				-- then the preset) into the shader's per-height scanDensity so
				-- one preset looks the same on a 300px readout and a 1400px
				-- menu. sin() completes a line every 2 half-cycles.
				local pitch = o.scanPitch

				if (!pitch) then
					local presetTable = ix.shader.GetPreset(stage.unit, stage.preset)
					pitch = presetTable and presetTable.scanPitch
				end

				if (pitch and pitch > 0) then
					o.scanDensity = math.Clamp(2 * h / pitch, 16, 2048)
				end
			end

			local dst

			if (stage.unit == "persist") then
				-- history pair, checked out by stage + size and cleared for
				-- a fresh panel so the previous occupant's ghosts vanish
				local hist = pstate.hist[k]

				if (!hist or hist.w != w or hist.h != h) then
					hist = {
						w = w, h = h, flip = false,
						a = GetPanelRT("ixShaderPersist" .. k .. "a_" .. w .. "x" .. h, w, h),
						b = GetPanelRT("ixShaderPersist" .. k .. "b_" .. w .. "x" .. h, w, h)
					}
					pstate.hist[k] = hist

					for _, rt in ipairs({hist.a, hist.b}) do
						render.PushRenderTarget(rt)
							render.Clear(0, 0, 0, 0, true, true)
						render.PopRenderTarget()
					end
				end

				local prev = hist.flip and hist.a or hist.b
				dst = hist.flip and hist.b or hist.a
				hist.flip = !hist.flip

				mat:SetTexture("$texture2", prev)
			elseif (k < #stages) then
				dst = GetPanelRT("ixShaderPanel" .. (k + 1) .. "_" .. w .. "x" .. h, w, h)
			end

			-- an RT hop rasterizes through render.DrawScreenQuad (true 0..1
			-- uv); only the final hop onto the panel goes through the vgui
			-- surface path and needs the inset undone
			if (ix.shader.units[stage.unit].params.uvInset) then
				o.uvInset = dst and 0 or SURFACE_UV_INSET
			end

			local _spec = ix.shader.SetParams(stage.unit, mat, stage.preset, o)
			mat = _spec.material or mat
			mat:SetTexture("$basetexture", src)

			-- a panel unit's matrix registers are otherwise unused, so the
			-- alpha floor rides there rather than displace a raster parameter
			-- no matrix constants here: measured, they never arrive on the vgui
			-- surface path this unit draws through (see gratua_crt_ps2x.hlsl)

			if (dst) then
				render.PushRenderTarget(dst)
					RunStageToTarget(mat)
				render.PopRenderTarget()

				src = dst

				if (k == #stages) then
					-- the chain ended inside a render target: show it
					local crtMat = ix.shader.GetMaterial("crt")

					if (crtMat) then
						local _spec = ix.shader.SetParams("crt", crtMat, nil, blitParams)
						crtMat = _spec.material or crtMat
						crtMat:SetTexture("$basetexture", src)
						RunStageToPanel(crtMat, w, h)
					end
				end
			else
				RunStageToPanel(mat, w, h)
			end
		end
	end

	return true
end

--- Unwraps a panel; its original Paint returns untouched next frame.
function ix.shader.PanelRemove(panel)
	if (IsValid(panel) and panel.ixShaderPanel) then
		panel.ixShaderPanel.stages = nil
	end
end