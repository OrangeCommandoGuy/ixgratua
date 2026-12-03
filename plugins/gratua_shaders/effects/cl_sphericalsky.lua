local Material = Material
local pairs = pairs
local hook_GetTable = hook.GetTable
local table_Merge = table.Merge
local engine_GetAddons = engine.GetAddons
local IsMounted = IsMounted
local Matrix = Matrix
local math_tan = math.tan
local math_rad = math.rad
local hook_Add = hook.Add
local render_GetViewSetup = render.GetViewSetup
local util_IsSkyboxVisibleFromPoint = util.IsSkyboxVisibleFromPoint
local EyeAngles = EyeAngles
local render_SetMaterial = render.SetMaterial
local render_DrawScreenQuad = render.DrawScreenQuad
local IsValid = IsValid
local hook_Remove = hook.Remove
local ents_FindByClass = ents.FindByClass

local PLUGIN = PLUGIN

local shaderName = "SphericalSky"

local mat_full = Material("sky/sky_main_full")
local mat_half = Material("sky/sky_main_half")

local sky_textures = {}
for name_hook, func in pairs(hook_GetTable()["ConfigSphericalSky"] or {}) do
    table_Merge(sky_textures, func())
end

local addons = engine_GetAddons()

for k = 1, #addons do
    local addon = addons[k]
    local id = addon.wsid
    local mounted = addon.mounted

    if !mounted then continue end

    if id == "1572289906" then
        for i = 1,22 do
            local n = i < 10 and "0"..i or i
            sky_textures[#sky_textures + 1] = "models/kss/doom/skyboxes/doom_sky".. n
        end
    end

    if id == "2392795426" then
        for i = 1,22 do
            local n = i < 10 and "0"..i or i
            sky_textures[#sky_textures + 1] = "models/dishonored 2/skybox/bf1_sky".. n
        end
    end

    if id == "2924967056" then
        sky_textures[#sky_textures + 1] = "models/InfiniteStratos/other/Skydom/arena_1_sky_sun"
        sky_textures[#sky_textures + 1] = "models/InfiniteStratos/other/Skydom/arena_5_sky_red"
        sky_textures[#sky_textures + 1] = "models/InfiniteStratos/other/Skydom/arena_7_sky_night"
    end
end

if IsMounted("vietnam") then
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_airbase"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_bridge"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_camp"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_depot"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_embassy"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_factory"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_hospital"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_mansion"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_outpost"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_port"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_ricefield"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_ruins"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_saigon"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_siege"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_tower"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_training"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_usns_card"
    sky_textures[#sky_textures + 1] = "sky/sky_mcv_warehouse"
    sky_textures[#sky_textures + 1] = "sky/stars"
end

local half_sky = false

local function GetSkyMaterial()
    return half_sky and mat_half or mat_full
end

local function SetSkyMaterial(texture, brightness)
    if !brightness then brightness = PLUGIN:GetOption("ssky.brightness") end

    local ref_mat = Material(texture)
    if !ref_mat or ref_mat:IsError() then
        ref_mat = Material(sky_textures[1])
    end

    local aspect = ref_mat:Height() / ref_mat:Width()

    half_sky = aspect == 0.25
    mat_half:SetFloat("$c0_x", brightness)
    mat_full:SetFloat("$c0_x", brightness)

    local basetexture   = ref_mat:GetTexture("$basetexture")
    mat_half:SetTexture("$basetexture", basetexture)
    mat_full:SetTexture("$basetexture", basetexture)
end

local t00_10    = {0,0,-1,0}
local t0001     = {0,0, 0,1}
local t0011     = {0,0, 1,1}

local function GetViewMatrix(pos, ang)
    local D = -ang:Forward()
    local R = ang:Right()
    local U = -ang:Up()
    local P = -pos

    local mFirst = Matrix({
        {R.x,   R.y,    R.z,    0},
        {U.x,   U.y,    U.z,    0},
        {D.x,   D.y,    D.z,    0},
        t0001,
    })

    local mSecond = Matrix({
        {1,     0,      0,      P.x},
        {0,     1,      0,      P.y},
        {0,     0,      1,      P.z},
        t0001,
    })

    mFirst:Mul(mSecond)

    return mFirst
end

local function GetProjMatrix(viewSetup)
    local fov = viewSetup.fov
    fov = 1/math_tan( math_rad(fov * 0.5)  )
    local aspect = viewSetup.aspect or 1

    local mProj = Matrix({
        {   fov,  0,            0,              0,          },
        {   0,  fov*aspect,     0,              0,          },
        t0011,
        t00_10
    })

    return mProj
end

local function GetViewProjMatrix(viewSetup)
    local pos, ang = viewSetup.origin, viewSetup.angles
    local mView = GetViewMatrix(pos, ang)

    local mProj = GetProjMatrix(viewSetup)
    mProj:Mul(mView)

    return mProj
end

local function InitSphereSky()
    hook_Add("PostDraw2DSkyBox", shaderName, function()
        local viewSetup = render_GetViewSetup()
        if !util_IsSkyboxVisibleFromPoint( viewSetup.origin ) then return end

        viewSetup.origin = vector_origin
        viewSetup.angles = EyeAngles()

        local aspect = viewSetup.aspect

        local mat = GetSkyMaterial()
        local ViewProj = GetViewProjMatrix(viewSetup):GetInverse()
        mat:SetMatrix("$viewprojmat", ViewProj)

        render_SetMaterial( mat )
        render_DrawScreenQuad()
    end)
end

PLUGIN:OnOptionChanged( "ssky.adaptation", shaderName, function( identifier )
    local enable = identifier

    if enable and IsValid(ENV_SKY) then
        SetSkyMaterial( ENV_SKY_MAT, ENV_SKY_BRIGNTNESS )
        InitSphereSky()
    else
        if PLUGIN:GetOption("ssky.enabled") then return end
        hook_Remove("PostDraw2DSkyBox", shaderName)
    end
end )

PLUGIN:OnOptionChanged( "ssky.enabled", shaderName, function( identifier )
    local enable = identifier

    if enable then
        InitSphereSky()
    else
        if PLUGIN:GetOption("ssky.adaptation") and IsValid(ENV_SKY) then return end
        hook_Remove("PostDraw2DSkyBox", shaderName)
    end
end )

PLUGIN:OnOptionChanged( "ssky.tex", shaderName, function( identifier )
    SetSkyMaterial(identifier)
end )

PLUGIN:OnOptionChanged( "ssky.brightness", shaderName, function( identifier )
    mat_full:SetFloat("$c0_x", identifier)
    mat_half:SetFloat("$c0_x", identifier)
end )

PLUGIN:OnClientReady("ssky", function()
    ENV_SKY = ents_FindByClass("env_sky")[1] or ents_FindByClass("env_atmosphere")[1]
    if IsValid(ENV_SKY) then
        ENV_SKY_MAT = ENV_SKY:GetNWString("staticskytexpath")
        ENV_SKY_BRIGNTNESS = ENV_SKY:GetNWFloat("brightness", 1)
        SetSkyMaterial( ENV_SKY_MAT, ENV_SKY_BRIGNTNESS )

        if PLUGIN:GetOption("ssky.adaptation") then
            InitSphereSky()
        end
        return
    end

    if !PLUGIN:GetOption("ssky.enabled") then return end
    SetSkyMaterial( PLUGIN:GetOption("ssky.tex"), PLUGIN:GetOption("ssky.brightness") )
    InitSphereSky()
end)

