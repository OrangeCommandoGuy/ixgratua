local PLUGIN = PLUGIN

ix.surfaceDamage.renderer = ix.meta.surfaceDamageRenderer:New()

function ix.surfaceDamage.UpdateRenderer(...)
	return ix.surfaceDamage.renderer.Update(...)
end

function ix.surfaceDamage.Draw(...)
	return ix.surfaceDamage.renderer.Draw(...)
end

function ix.surfaceDamage.ResetRenderer(...)
	return ix.surfaceDamage.renderer.Reset(...)
end

function ix.surfaceDamage.GetRenderStats(...)
	return ix.surfaceDamage.renderer.GetStats(...)
end

PLUGIN:BindRenderHook("surfaceDamage.enabled", "NeedsDepthPass", "ixShaders.SurfaceDamageDepth", function()
	return ix.surfaceDamage.renderer.NeedsDepthPass()
end)

PLUGIN:BindRenderHook("surfaceDamage.enabled", "PostDrawOpaqueRenderables", "ixShaders.SurfaceDamage", function(...)
	ix.surfaceDamage.Draw(...)
end)

PLUGIN:BindRenderHook("surfaceDamage.enabled", "PreRender", "ixShaders.SurfaceDamageField", function()
	ix.surfaceDamage.UpdateRenderer()
end)
