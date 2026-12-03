local SCENE_PRIORITY = 100
local FADE_IN = 0.75
local FADE_OUT = 0.5

local silhouetteMaterial = CreateMaterial("ixCSceneRedscapeTerminalBlack", "UnlitGeneric", {
	["$basetexture"] = "color/white",
	["$model"] = "1"
})

CSCENE.bHideWorld = false

function CSCENE:OnStart()
	local id = self:GetUniqueID()
	timer.Remove(id)

	ix.shader.redscape.Push(id, "terminal", {silhouette = 0}, {
		priority = SCENE_PRIORITY,
		fadeIn = FADE_IN,
		fadeOut = FADE_OUT,
		mask = false
	})

	hook.Add("PostDrawEffects", id, function()
		self:DrawPlayerSilhouette()
	end)
end

function CSCENE:DrawPlayerModels(client)
	client:DrawModel()

	for _, child in ipairs(client:GetChildren()) do
		if (IsValid(child) and !child:GetNoDraw()) then
			child:DrawModel()
		end
	end
end

function CSCENE:DrawPlayerSilhouette()
	if (render.GetRenderTarget()) then return end
	if (ix.shadermask and ix.shadermask.Suppressed()) then return end

	local client = LocalPlayer()
	if (!IsValid(client) or client:GetNoDraw() or !client:ShouldDrawLocalPlayer()) then return end
	if (ix.camera and ix.camera.IsFirstPerson()) then return end

	local red, green, blue = render.GetColorModulation()

	cam.Start3D()
	cam.IgnoreZ(true)
	render.OverrideDepthEnable(true, false)
	render.OverrideAlphaWriteEnable(true, false)
	render.MaterialOverride(silhouetteMaterial)
	render.SetColorModulation(0, 0, 0)

	local success, err = pcall(self.DrawPlayerModels, self, client)

	render.SetColorModulation(red, green, blue)
	render.MaterialOverride(nil)
	render.OverrideAlphaWriteEnable(false, false)
	render.OverrideDepthEnable(false, false)
	cam.IgnoreZ(false)
	cam.End3D()

	if (!success) then
		ErrorNoHalt("[GratuaClientScenes] "..tostring(err).."\n")
	end
end

function CSCENE:OnEnd()
	local id = self:GetUniqueID()
	ix.shader.redscape.Pop(id)

	timer.Create(id, FADE_OUT, 1, function()
		hook.Remove("PostDrawEffects", id)
	end)
end
