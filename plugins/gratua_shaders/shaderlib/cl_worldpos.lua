local PLUGIN = PLUGIN

shaderlib = shaderlib or {}

local shaderName = "Reconstruction"
local mat_smooth = Material("pp/normal_smooth")
local mat_copy = Material("pp/copy_depth")

local function InitReconstruction()
    local wn_formats = {
        [0] = IMAGE_FORMAT_RGBA16161616F;
        [1] = IMAGE_FORMAT_RGBA32323232F;
        [2] = IMAGE_FORMAT_RGB888;
    }

    function shaderlib.GetWorldNormalsImageFormat()
        return wn_formats[PLUGIN:GetOption("shaderlib.wnFormat")]
    end

    shaderlib.rt_WPDepth = GetRenderTargetEx("_rt_WPDepth", ScrW(), ScrH(),
        RT_SIZE_FULL_FRAME_BUFFER,
        MATERIAL_RT_DEPTH_NONE,
        bit.bor(1, 4, 8, 256, 512, 32768, 8388608),
        0,
        IMAGE_FORMAT_RGBA32323232F
    )

    shaderlib.rt_DepthHalf = GetRenderTargetEx("_rt_softwaredepth_half", ScrW() * 0.5, ScrH() * 0.5,
        RT_SIZE_LITERAL,
        MATERIAL_RT_DEPTH_NONE,
        bit.bor(16, 4, 8, 256, 512, 32768, 8388608),
        0,
        IMAGE_FORMAT_R32F
    )

    shaderlib.rt_DepthQuad = GetRenderTargetEx("_rt_softwaredepth_quad", ScrW(), ScrH(),
        RT_SIZE_HDR,
        MATERIAL_RT_DEPTH_NONE,
        bit.bor(16, 4, 8, 256, 512, 32768, 8388608),
        0,
        IMAGE_FORMAT_R32F
    )

    shaderlib.rt_NormalsTangents = GetRenderTargetEx("_rt_NormalsTangents", ScrW(), ScrH(),
        RT_SIZE_FULL_FRAME_BUFFER,
        MATERIAL_RT_DEPTH_NONE,
        bit.bor(1, 4, 8, 256, 512, 32768, 8388608),
        0,
        shaderlib.GetWorldNormalsImageFormat()
    )

    local wp_reconst_mat = Material("pp/wp_reconstruction")
    shaderlib.mat_wpndepth      = shaderlib.mat_wpndepth or Material("pp/wpn_reconstruction_improved")

    local rt_blacklist = {
        ["_rt_waterreflection"] = true,
        ["_rt_waterrefraction"] = true,
        ["arc9_gunscreen"] = true,
        ["arc9_pipscope"] = true,
        ["arc9_rtmat_spare"] = true,
        ["arc9_cammat"] = true,
        ["arc9_pipscope_extra5"] = true,

        ["arccw_rtmat"] = true,
        ["arccw_rtmat_cheap"] = true,
        ["arccw_rtmat_spare"] = true,

        ["arc9_optic_main"] = true,
        ["arc9_optic_shaderpass"] = true,
        ["arc9_optic_legacy_reticle"] = true,
        ["arc9_optic_cheap"] = true,
        ["arc9_optic_cheap_spare"] = true,
    }

    if TFA then
        local qualitySizes = {}

        local function InitTFAScopes()
            local h = ScrH()
            qualitySizes = {
                [0] = h,
                [1] = math.Round(h * 0.5),
                [2] = math.Round(h * 0.25),
                [3] = math.Round(h * 0.125),
            }

            for i = 0,3 do
                rt_blacklist[ "tfa_rt_screeno_"..qualitySizes[i] ] = true
                rt_blacklist[ "tfa_rt_screen_"..qualitySizes[i] ] = true
            end
        end

        hook.Add("OnScreenSizeChanged", shaderName, InitTFAScopes)

        InitTFAScopes()
    end

    local EyePos = EyePos
    local render = render
    local PushRenderTarget = render.PushRenderTarget
    local rClear = render.Clear
    local PopRenderTarget = render.PopRenderTarget
    local SetMaterial = render.SetMaterial
    local SetRenderTargetEx = render.SetRenderTargetEx
    local GetRenderTarget = render.GetRenderTarget
    local GetViewSetup = render.GetViewSetup

    local screentexture = render.GetScreenEffectTexture()

    local t_0001 = {0,   0,   0,   1}

    local mViewAng = Matrix()

    local function get_view_proj_matrix(viewSetup)
        local F = -viewSetup.angles:Forward()
        local R =  viewSetup.angles:Right()
        local U = -viewSetup.angles:Up()

        local mViewAng = Matrix({
            {R.x, R.y, R.z, 0},
            {U.x, U.y, U.z, 0},
            {F.x, F.y, F.z, 0},
            t_0001,
        })

        local mProj = shaderlib.GetProjMatrix(viewSetup)
        mProj:Mul(mViewAng)
        return mProj
    end

    local avableViewIds = {
        [0] = true;
        [4] = true;
    }

    function shaderlib.CanDrawEffects(viewSetup)
        viewSetup = viewSetup or render.GetViewSetup(false)

        local rt = GetRenderTarget()

        if rt then
            local rt_name = rt:GetName()

            if rt_blacklist[rt_name] then
                return false
            end
        end

        if bDrawLightMaps then return false end

        if viewSetup.id and !avableViewIds[viewSetup.id] then return false end

        return true
    end

    function shaderlib.DrawReconstruction(isDrawingDepth, isDrawSkybox, isDraw3DSkybox)
        if isDrawSkybox then return end
        if isDraw3DSkybox then return end
        if isDrawingDepth then return end

        local viewSetup = GetViewSetup(false)
        if !shaderlib.CanDrawEffects(viewSetup) then return end

        hook.Run("PreDrawReconstruction")

        if game.Get3DSkyboxInfo and game.Get3DSkyboxInfo() then
             wp_reconst_mat:SetFloat("$c1_x", game.Get3DSkyboxInfo().scale)
        else
            if NikNaks then
                wp_reconst_mat:SetFloat("$c1_x", NikNaks.CurrentMap:GetSkyBoxScale())
            end
        end

        local inv_mat = get_view_proj_matrix(viewSetup):GetInverse()
        wp_reconst_mat:SetMatrix("$INVVIEWPROJMAT", inv_mat )
        shaderlib.mat_wpndepth:SetMatrix("$INVVIEWPROJMAT", inv_mat )

        local eyepos = EyePos()

        wp_reconst_mat:SetFloat("$c0_x", eyepos.x)
        wp_reconst_mat:SetFloat("$c0_y", eyepos.y)
        wp_reconst_mat:SetFloat("$c0_z", eyepos.z)

        render.UpdateScreenEffectTexture()
        render.CopyRenderTargetToTexture(screentexture)

        cam.Start2D()
            render.PushRenderTarget(shaderlib.rt_WPDepth)
                render.SetMaterial(wp_reconst_mat)
                render.DrawScreenQuad()
            render.PopRenderTarget()

            if PLUGIN:GetOption("shaderlib.halfDepth") then
                render.PushRenderTarget(shaderlib.rt_DepthHalf)
                    render.SetMaterial(mat_copy)
                    render.DrawScreenQuad()
                render.PopRenderTarget()
            end

            if PLUGIN:GetOption("shaderlib.quadDepth") then
                render.PushRenderTarget(shaderlib.rt_DepthQuad)
                    render.SetMaterial(mat_copy)
                    render.DrawScreenQuad()
                render.PopRenderTarget()
            end

            render.PushRenderTarget(shaderlib.rt_NormalsTangents)
                render.Clear(0,0,0,0)
                SetMaterial(shaderlib.mat_wpndepth)
                render.DrawScreenQuad()

            render.PopRenderTarget()
        cam.End2D()

        hook.Run("PostDrawReconstruction", viewSetup)
        hook.Run("PostDrawReconstructionPreEffects", viewSetup)
        hook.Run("PostDrawReconstructionLighting", viewSetup)
        hook.Run("PostDrawReconstructionEffects", viewSetup)
    end
end

hook.Add("InitReconstruction", shaderName, InitReconstruction)

