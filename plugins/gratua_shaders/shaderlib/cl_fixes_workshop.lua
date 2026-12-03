local libname = "shaderlib_fixes"

hook.Add("Initialize", libname,function()
    hook.Remove("NeedsDepthPass", "FAS2_NeedsDepthPass")
end)

