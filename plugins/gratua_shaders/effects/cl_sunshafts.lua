local require = require
local render_GetScreenEffectTexture = render.GetScreenEffectTexture
local Material = Material
local render_GetHDREnabled = render.GetHDREnabled
local GetRenderTargetEx = GetRenderTargetEx
local ScrW = ScrW
local ScrH = ScrH
local bit_bor = bit.bor
local LocalPlayer = LocalPlayer
local util_GetSunInfo = util.GetSunInfo
local ents_FindByClass = ents.FindByClass
local hook_Add = hook.Add
local shaderlib = shaderlib
local EyePos = EyePos
local util_IsSkyboxVisibleFromPoint = util.IsSkyboxVisibleFromPoint
local math_min = math.min
local render_UpdateScreenEffectTexture = render.UpdateScreenEffectTexture
local render_CopyRenderTargetToTexture = render.CopyRenderTargetToTexture
local render_PushRenderTarget = render.PushRenderTarget
local render_Clear = render.Clear
local render_ClearDepth = render.ClearDepth
local render_ClearStencil = render.ClearStencil
local render_SetMaterial = render.SetMaterial
local render_DrawScreenQuad = render.DrawScreenQuad
local render_OverrideBlend = render.OverrideBlend
local render_DrawTextureToScreen = render.DrawTextureToScreen
local render_PopRenderTarget = render.PopRenderTarget
local render_GetFogMaxDensity = render.GetFogMaxDensity
local cam_Start2D = cam.Start2D
local draw_DrawText = draw.DrawText
local surface_SetDrawColor = surface.SetDrawColor
local surface_DrawRect = surface.DrawRect
local surface_DrawOutlinedRect = surface.DrawOutlinedRect
local cam_End2D = cam.End2D
local hook_Remove = hook.Remove
local tonumber = tonumber
local timer_Simple = timer.Simple

local PLUGIN = PLUGIN
require("niknaks")

local shaderName = "SSSS"

local screentexture = render_GetScreenEffectTexture()

local ssss_mats = {
    Material("pp/ssss_ultra");
    Material("pp/ssss_high");
    Material("pp/ssss_medium");
    Material("pp/ssss_low");
}

local ssss_mat = ssss_mats[1]
local ssss_mask_mat = Material("pp/ssss_mask")
local ssss_filter_h = Material("pp/ssss_filter_h")
local ssss_filter_v = Material("pp/ssss_filter_v")
local ultra_downsampling = PLUGIN:GetOption("ssss.ultraDownsampling")
local upsample_mat = ultra_downsampling and Material("pp/ssss_upsample_quad") or Material("pp/ssss_upsample_half")

local function InitSSSS()
    local rt_flags = render_GetHDREnabled() and CREATERENDERTARGETFLAGS_HDR or 0

    local rt_godrays = GetRenderTargetEx("_rt_godrays_mask", ScrW(), ScrH(),
        RT_SIZE_FULL_FRAME_BUFFER,
        MATERIAL_RT_DEPTH_NONE,
        bit_bor(4, 8, 256, 512),
        rt_flags,
        IMAGE_FORMAT_BGRX8888
    )

    local rt_sun

    local rt_size = ultra_downsampling and 0.25 or 0.5

    local function CreateRT()
        rt_sun = GetRenderTargetEx("_rt_SSSS", ScrW() * rt_size, ScrH() * rt_size,
            RT_SIZE_LITERAL,
            MATERIAL_RT_DEPTH_NONE,
            bit_bor(16, 4, 8, 256, 512),
            rt_flags,
            IMAGE_FORMAT_RGBA16161616F
        )
    end

    CreateRT()

    local ultra = PLUGIN:GetOption("ssss.quality") == 1
    local high = PLUGIN:GetOption("ssss.quality") == 2

    local function SSSSEnable()
        local ply = LocalPlayer()

        if !GSHADER then
            LocalPlayer():ChatPrint( "(Missing addon GShader library) Please install GShader library to correctly work of SSAO https://steamcommunity.com/sharedfiles/filedetails/?id=3542644649." )
            return
        end

        if !PLUGIN:GetOption("shaderlib.enabled") then PLUGIN:SetLocalOption("shaderlib.enabled", true) end
        if !PLUGIN:GetOption("shaderlib.depthBuffer") then PLUGIN:SetLocalOption("shaderlib.depthBuffer", true) end

        local sun = util_GetSunInfo()
        if ( !sun ) then
            LocalPlayer():ChatPrint( "(SSSS) Sun in invalid." )
            return
        end

        local texs = {}
        local function getTex(str)
            if texs[str] then return texs[str] end
            local mat = Material(str)
            if mat and !mat:IsError() then
                texs[str] = Material(str):GetTexture("$basetexture")
            end
            return texs[str]
        end

        local Sun = ents_FindByClass("*_Sun")[1]

        hook_Add("RenderScreenspaceEffects", shaderName, function()
            if !shaderlib.CanDrawEffects() then return end
            local sun = util_GetSunInfo()
            if ( !sun ) then return end
            if !sun.enabled then return end

            local eyepos = EyePos()

            local sky_visible = util_IsSkyboxVisibleFromPoint(eyepos)
            if !sky_visible then return end

            local dir = sun.direction

            local sunPos = eyepos + dir * 100000

            local sp = sunPos:ToScreen()

            if !sp.visible then return end

            local scrw, scrh = ScrW(), ScrH()

            local sp_normalized = {
                x = sp.x / scrw;
                y = sp.y / scrh;
            }

            local col = sun.sunColor
            local overlayColor = sun.overlayColor

            local sun_scale = PLUGIN:GetOption("ssss.sunScale")

            local size = 100 - math_min(98, sun.sunSize)
            size = 1 / size * 2 * sun_scale
            ssss_mask_mat:SetFloat("$c0_x",  sun.sunSize == 0 and 0 or size )

            local size2 = 100 - math_min(99, sun.overlaySize)
            size2 = 1 / size2 * 4 * sun_scale
            ssss_mask_mat:SetFloat("$c0_y",  sun.overlaySize == 0 and 0 or size2 )

            ssss_mask_mat:SetFloat("$c2_x", col.r / 255)
            ssss_mask_mat:SetFloat("$c2_y", col.g / 255)
            ssss_mask_mat:SetFloat("$c2_z", col.b / 255)

            ssss_mask_mat:SetFloat("$c3_x", overlayColor.r / 255)
            ssss_mask_mat:SetFloat("$c3_y", overlayColor.g / 255)
            ssss_mask_mat:SetFloat("$c3_z", overlayColor.b / 255)

            local aspect = scrh / scrw
            ssss_mask_mat:SetFloat("$c0_z", aspect )
            ssss_mask_mat:SetFloat("$c1_x", sp_normalized.x)
            ssss_mask_mat:SetFloat("$c1_y", sp_normalized.y)

            local tex = getTex( sun.sunMaterial )
            if tex then
                ssss_mask_mat:SetTexture("$texture1", tex )
            end

            local tex = getTex( sun.overlayMaterial )
            if tex then
                ssss_mask_mat:SetTexture("$texture2", tex )
            end

            render_UpdateScreenEffectTexture()
            render_CopyRenderTargetToTexture(screentexture)

            render_PushRenderTarget(rt_godrays)
                render_Clear(0,0,0,0)
                if RT_CLOUDSMASK then
                    render_ClearDepth()
                    render_ClearStencil()
                end

                render_SetMaterial(ssss_mask_mat)
                render_DrawScreenQuad()

                if RT_CLOUDSMASK then
                    render_OverrideBlend(true,BLEND_ONE,BLEND_ONE,BLENDFUNC_REVERSE_SUBTRACT)
                    render_DrawTextureToScreen(RT_CLOUDSMASK)
                    render_OverrideBlend(false)
                end
            render_PopRenderTarget()

            local debug_mode = PLUGIN:GetOption("ssss.debug")

            ssss_mat:SetFloat("$c1_x", sp_normalized.x)
            ssss_mat:SetFloat("$c1_y", sp_normalized.y)

            local Density = PLUGIN:GetOption("ssss.densityMode") and render_GetFogMaxDensity() or PLUGIN:GetOption("ssss.density")
            ssss_mat:SetFloat("$c2_x", Density)

            if !ultra then
                render_PushRenderTarget(rt_sun)
                    render_Clear(0,0,0,0)

                    render_SetMaterial(ssss_mat)
                    render_DrawScreenQuad()

                    if !high then
                        render_SetMaterial(ssss_filter_v)
                        render_DrawScreenQuad()

                        render_SetMaterial(ssss_filter_h)
                        render_DrawScreenQuad()
                    end
                render_PopRenderTarget()
            end

            if !debug_mode then
                render_OverrideBlend(true, BLEND_ONE, BLEND_ONE, BLENDFUNC_ADD)
            end
                if !ultra then
                    render_SetMaterial(upsample_mat)
                    render_DrawScreenQuad()
                else
                    render_SetMaterial(ssss_mat)
                    render_DrawScreenQuad()
                end
            render_OverrideBlend(false)

            if debug_mode then
                cam_Start2D()
                    draw_DrawText(sp.x .. " " .. sp.y, "BudgetLabel", 500, 500)
                    surface_SetDrawColor(255,255,255)
                    local x,y,w,h = sp.x - 2, sp.y - 2, 4, 4
                    surface_DrawRect(x,y,w,h)
                    surface_SetDrawColor(0,0,0)
                    surface_DrawOutlinedRect(x,y,w,h)
                cam_End2D()
            end
        end )
    end

    PLUGIN:OnOptionChanged( "ssss.enabled", shaderName, function( identifier )
        local state = identifier

        if state then
            SSSSEnable()
        else
            hook_Remove("RenderScreenspaceEffects", shaderName)
        end
    end )

    local range = 0.1
    local start = 1 - range

    PLUGIN:OnOptionChanged( "ssss.decay", shaderName, function( identifier )
        ssss_mat:SetFloat("$c2_y", start + tonumber(identifier) * range )
    end )

    PLUGIN:OnOptionChanged( "ssss.weight", shaderName, function( identifier )
        ssss_mat:SetFloat("$c2_z", identifier)
    end )

    PLUGIN:OnOptionChanged( "ssss.exposure", shaderName, function( identifier )
        ssss_mat:SetFloat("$c2_w", identifier)
    end )

    local function InitMat()
        ssss_mat:SetFloat("$c2_y", start + PLUGIN:GetOption("ssss.decay") * range )
        ssss_mat:SetFloat("$c2_z", PLUGIN:GetOption("ssss.weight") )
        ssss_mat:SetFloat("$c2_w", PLUGIN:GetOption("ssss.exposure") )
    end

    PLUGIN:OnOptionChanged( "ssss.quality", shaderName, function( identifier )
        local i = tonumber(identifier)
        ultra = i == 1
        high = i == 2
        ssss_mat = ssss_mats[i]

        InitMat()
    end )

    timer_Simple(0, function()

        if PLUGIN:GetOption("ssss.enabled") then SSSSEnable() end
        ssss_mat = ssss_mats[PLUGIN:GetOption("ssss.quality")]
        InitMat()
    end)

    SSSS_INITED = true
end

PLUGIN:OnClientReady("ssss", InitSSSS)

