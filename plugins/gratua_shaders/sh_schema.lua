local PLUGIN = PLUGIN

PLUGIN:RegisterOptions({
	["rift.enabled"] = {
		type = "bool",
		default = true,
		category = "Rift",
		help = "Render authored Rift volumes. No effect until an area is placed."
	},
	["rift.structures"] = {
		type = "bool",
		default = true,
		category = "Rift",
		helpKey = "riftStructuresHelp"
	},
	["rift.audio"] = {
		type = "bool",
		default = true,
		category = "Rift",
		helpKey = "riftAudioHelp"
	},
	["rift.maxVisible"] = {
		type = "int",
		default = 4,
		min = 1,
		max = 8,
		category = "Rift",
		help = "Maximum nearby Rift volumes drawn per frame."
	},
	["rift.drawDistance"] = {
		type = "float",
		default = 8192,
		min = 512,
		max = 16384,
		category = "Rift",
		help = "Maximum distance from the nearest edge of a Rift volume."
	}
})

PLUGIN:RegisterOptions({
	["caber.enabled"] = {
		type = "bool",
		default = true,
		category = "Chromatic Aberration",
		help = "Enable chromatic aberration."
	},
	["caber.amount"] = {
		type = "float",
		default = 0.001,
		min = -1,
		max = 1,
		decimals = 4,
		category = "Chromatic Aberration",
		help = "Aberration strength."
	},
	["caber.center"] = {
		type = "bool",
		default = true,
		category = "Chromatic Aberration",
		help = "Fade the aberration toward the screen centre."
	},

	["vignette.enabled"] = {
		type = "bool",
		default = true,
		category = "Vignette",
		help = "Enable the screen-edge vignette."
	},
	["vignette.outerRing"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Vignette",
		help = "Outer ring position."
	},
	["vignette.innerRing"] = {
		type = "float",
		default = 0.05,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Vignette",
		help = "Inner ring position."
	},

	["filmgrain.enabled"] = {
		type = "bool",
		default = true,
		category = "Film Grain",
		help = "Enable film grain."
	},
	["filmgrain.blendMode"] = {
		type = "int",
		default = 3,
		min = 0,
		max = 4,
		category = "Film Grain",
		help = "0 Add, 1 Screen, 2 Overlay, 3 Soft Light, 4 Lighten-Only."
	},
	["filmgrain.speed"] = {
		type = "float",
		default = 2,
		min = 0,
		max = 10,
		decimals = 4,
		category = "Film Grain",
		help = "Animation speed."
	},
	["filmgrain.intensity"] = {
		type = "float",
		default = 0.001,
		min = 0,
		max = 10,
		decimals = 4,
		category = "Film Grain",
		help = "Grain intensity."
	},
	["filmgrain.mean"] = {
		type = "float",
		default = 0.5,
		min = 0,
		max = 1,
		decimals = 4,
		category = "Film Grain",
		help = "Grain mean."
	},
	["filmgrain.variance"] = {
		type = "float",
		default = 0.65,
		min = 0,
		max = 1,
		decimals = 4,
		category = "Film Grain",
		help = "Grain variance."
	},

	["posterize.enabled"] = {
		type = "bool",
		default = false,
		category = "Posterize",
		help = "Enable posterisation."
	},
	["posterize.steps"] = {
		type = "int",
		default = 8,
		min = 1,
		max = 64,
		category = "Posterize",
		help = "Number of colour steps."
	},
	["posterize.gamma"] = {
		type = "float",
		default = 3,
		min = -50,
		max = 50,
		decimals = 3,
		category = "Posterize",
		help = "Posterise gamma."
	}
})

PLUGIN:RegisterOptions({
	["damageframe.enabled"] = {
		type = "bool",
		default = true,
		category = "Damage Frame",
		help = "Show attacker wedges and a low-health border instead of a HUD indicator."
	},
	["damageframe.ember"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 1,
		decimals = 2,
		category = "Damage Frame",
		help = "1 paints the frame in the schema red, 0 leaves it colourless bone."
	},
	["damageframe.intensity"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 1,
		decimals = 2,
		category = "Damage Frame",
		help = "Overall strength of the damage frame."
	},
	["damageframe.lowAt"] = {
		type = "float",
		default = 0.45,
		min = 0.05,
		max = 1,
		decimals = 2,
		category = "Damage Frame",
		help = "Health fraction where the low-health border starts."
	},

	["haze.enabled"] = {
		type = "bool",
		default = true,
		category = "Heat Haze",
		help = "Refraction shimmer around fires and other heat sources."
	},
	["haze.strength"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 3,
		decimals = 2,
		category = "Heat Haze",
		help = "Multiplier on the shimmer's displacement."
	},

	["shaderlib.enabled"] = {
		type = "bool",
		default = true,
		category = "Shaderlib (core)",
		help = "Reconstruct WorldPos, Normals, Tangents."
	},
	["shaderlib.wnFormat"] = {
		type = "int",
		default = 2,
		min = 0,
		max = 2,
		category = "Shaderlib (core)",
		help = "WorldNormals image format: 0=16F, 1=32F, 2=RGB888."
	},
	["shaderlib.depthBuffer"] = {
		type = "bool",
		default = true,
		category = "Shaderlib (core)",
		help = "Enable the depth buffer."
	},
	["shaderlib.wnReconstruction"] = {
		type = "int",
		default = 4,
		min = 0,
		max = 4,
		category = "Shaderlib (core)",
		help = "Normals reconstruction method (Linux historically used 2/3)."
	},
	["shaderlib.wnSmooth"] = {
		type = "bool",
		default = true,
		category = "Shaderlib (core)",
		help = "Smooth reconstructed normals."
	},
	["shaderlib.tapOffset"] = {
		type = "float",
		default = 1,
		min = 0.5,
		max = 2,
		decimals = 2,
		category = "Shaderlib (core)",
		help = "3-tap reconstruction offset."
	},
	["shaderlib.skybox3d"] = {
		type = "bool",
		default = true,
		category = "Shaderlib (core)",
		help = "3D skybox support."
	},
	["shaderlib.bumps"] = {
		type = "bool",
		default = true,
		category = "Shaderlib (core)",
		help = "GShader bump support (requires NikNaks)."
	},
	["shaderlib.halfDepth"] = {
		type = "bool",
		default = false,
		category = "Shaderlib (core)",
		help = "Render half-resolution depth target."
	},
	["shaderlib.quadDepth"] = {
		type = "bool",
		default = false,
		category = "Shaderlib (core)",
		help = "Render quarter-resolution depth target."
	},
	["shaderlib.translucentCrutch"] = {
		type = "bool",
		default = true,
		category = "Shaderlib (core)",
		help = "Translucent rendering fix."
	},

	["shaderlib.debug"] = {
		type = "bool",
		default = false,
		client = false,
		category = "Shaderlib (core)",
		help = "Show render targets on HUD."
	},
	["shaderlib.debugDecode"] = {
		type = "bool",
		default = false,
		client = false,
		category = "Shaderlib (core)",
		help = "Show decoded render targets."
	},
	["shaderlib.debugScale"] = {
		type = "float",
		default = 0.5,
		min = 0.4,
		max = 1,
		decimals = 2,
		client = false,
		category = "Shaderlib (core)",
		help = "Debug render target scale."
	}
})

PLUGIN:RegisterOptions({
	["ssao.enabled"]     = {
		type = "bool",
		default = true,
		category = "SSAO",
		help = "Screen-space ambient occlusion."
	},
	["ssao.size"] = {
		type = "float",
		default = 1,
		min = 0.5,
		max = 1,
		decimals = 2,
		category = "SSAO",
		help = "SSAO render target size multiplier."
	},
	["ssao.contrast"] = {
		type = "float",
		default = 5,
		min = 1,
		max = 10,
		decimals = 2,
		category = "SSAO",
		help = "Occlusion contrast."
	},
	["ssao.radius"] = {
		type = "float",
		default = 16,
		min = 8,
		max = 64,
		decimals = 1,
		category = "SSAO",
		help = "Sampling radius."
	},
	["ssao.bias"] = {
		type = "float",
		default = 0.2,
		min = 0.15,
		max = 0.5,
		decimals = 3,
		category = "SSAO",
		help = "Depth bias."
	},
	["ssao.biasOffset"] = {
		type = "float",
		default = 8,
		min = 1,
		max = 200,
		decimals = 1,
		category = "SSAO",
		help = "Bias distance offset."
	},
	["ssao.quality"]     = {
		type = "int",
		default = 4,
		min = 1,
		max = 4,
		category = "SSAO",
		help = "Quality: 1 very low to 4 high."
	},
	["ssao.downsample"]  = {
		type = "bool",
		default = true,
		category = "SSAO",
		help = "Render at half resolution."
	},
	["ssao.translucent"] = {
		type = "bool",
		default = true,
		category = "SSAO",
		help = "Translucent surface fix."
	},
	["ssao.weapon"]      = {
		type = "bool",
		default = false,
		category = "SSAO",
		help = "Weapon/viewmodel translucent fix."
	},
	["ssao.debug"]       = {
		type = "bool",
		default = false,
		client = false,
		category = "SSAO",
		help = "Show the raw AO buffer."
	}
})

PLUGIN:RegisterOptions({
	["pbb.enabled"]            = {
		type = "bool",
		default = true,
		category = "Bloom",
		help = "Physically based bloom."
	},
	["pbb.sky"]               = {
		type = "bool",
		default = false,
		category = "Bloom",
		help = "Apply a sky mask."
	},
	["pbb.threshold"] = {
		type = "float",
		default = 0.65,
		client = true,
		min = 0,
		max = 5,
		decimals = 3,
		category = "Bloom",
		help = "Bloom threshold."
	},
	["pbb.softThreshold"] = {
		type = "float",
		default = 0.1,
		client = true,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Bloom",
		help = "Soft threshold knee."
	},
	["pbb.thresholdIntensity"] = {
		type = "float",
		default = 0.65,
		client = true,
		min = 0,
		max = 5,
		decimals = 3,
		category = "Bloom",
		help = "Threshold intensity."
	},
	["pbb.tonemap"]           = {
		type = "bool",
		default = true,
		client = true,
		category = "Bloom",
		help = "Tonemap the bloom."
	},
	["pbb.r"]                 = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "Bloom",
		help = "Bloom tint R."
	},
	["pbb.g"]                 = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "Bloom",
		help = "Bloom tint G."
	},
	["pbb.b"]                 = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "Bloom",
		help = "Bloom tint B."
	},
	["pbb.colorMultiply"] = {
		type = "float",
		default = 1,
		client = true,
		min = 0,
		max = 20,
		decimals = 2,
		category = "Bloom",
		help = "Colour multiply."
	},
	["pbb.strength"] = {
		type = "float",
		default = 0.75,
		client = true,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Bloom",
		help = "Bloom strength."
	},
	["pbb.scaleX"] = {
		type = "float",
		default = 1,
		client = true,
		min = 1,
		max = 10,
		decimals = 2,
		category = "Bloom",
		help = "Bloom scale X."
	},
	["pbb.scaleY"] = {
		type = "float",
		default = 1,
		client = true,
		min = 1,
		max = 10,
		decimals = 2,
		category = "Bloom",
		help = "Bloom scale Y."
	},
	["pbb.scaleZ"] = {
		type = "float",
		default = 1,
		client = true,
		min = 1,
		max = 10,
		decimals = 2,
		category = "Bloom",
		help = "Bloom scale Z."
	},
	["pbb.iterations"] = {
		type = "int",
		default = 16,
		client = true,
		min = 1,
		max = 16,
		category = "Bloom",
		help = "Number of bloom passes."
	},
	["pbb.dirt"]              = {
		type = "bool",
		default = true,
		client = true,
		category = "Bloom",
		help = "Lens dirt overlay."
	},
	["pbb.dirtTexture"]       = {
		type = "string",
		default = "0",
		client = false,
		category = "Bloom",
		help = "Lens dirt material path."
	},
	["pbb.dirtIntensity"] = {
		type = "float",
		default = 0.2,
		client = true,
		min = 0,
		max = 20,
		decimals = 2,
		category = "Bloom",
		help = "Dirt mask intensity."
	},
	["pbb.chromatic"]         = {
		type = "bool",
		default = true,
		client = true,
		category = "Bloom",
		help = "Chromatic aberration on the bloom."
	},
	["pbb.chromaPower"] = {
		type = "float",
		default = 1.5,
		client = true,
		min = 1,
		max = 3,
		decimals = 3,
		category = "Bloom",
		help = "Chromatic displacement power."
	},
	["pbb.chromaR"] = {
		type = "float",
		default = 0.05,
		client = true,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Bloom",
		help = "Chromatic aberration R."
	},
	["pbb.chromaG"] = {
		type = "float",
		default = -0.05,
		client = true,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Bloom",
		help = "Chromatic aberration G."
	},
	["pbb.chromaB"] = {
		type = "float",
		default = 0,
		client = true,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Bloom",
		help = "Chromatic aberration B."
	},
	["pbb.format"]            = {
		type = "int",
		default = 1,
		min = 0,
		max = 1,
		category = "Bloom",
		help = "Buffer format: 0 RGB888, 1 RGBA16F."
	},
	["pbb.debug"]             = {
		type = "bool",
		default = false,
		client = false,
		category = "Bloom",
		help = "Show only the bloom buffer."
	}
})

PLUGIN:RegisterOptions({
	["ssdo.enabled"]     = {
		type = "bool",
		default = true,
		category = "SSDO",
		help = "Screen-space directional occlusion."
	},
	["ssdo.contrast"] = {
		type = "float",
		default = 9,
		min = 1,
		max = 10,
		decimals = 2,
		category = "SSDO",
		help = "Occlusion contrast."
	},
	["ssdo.radius"] = {
		type = "float",
		default = 16,
		min = 8,
		max = 64,
		decimals = 1,
		category = "SSDO",
		help = "Sampling radius."
	},
	["ssdo.bias"] = {
		type = "float",
		default = 0.25,
		min = 0.01,
		max = 0.5,
		decimals = 3,
		category = "SSDO",
		help = "Depth bias."
	},
	["ssdo.biasOffset"] = {
		type = "float",
		default = 8,
		min = 1,
		max = 200,
		decimals = 1,
		category = "SSDO",
		help = "Bias distance offset."
	},
	["ssdo.quality"]     = {
		type = "int",
		default = 4,
		min = 1,
		max = 4,
		category = "SSDO",
		help = "Quality: 1 to 4."
	},
	["ssdo.translucent"] = {
		type = "bool",
		default = true,
		category = "SSDO",
		help = "Translucent surface fix."
	},
	["ssdo.mul"] = {
		type = "float",
		default = 7,
		min = 0,
		max = 10,
		decimals = 2,
		category = "SSDO",
		help = "Indirect light multiplier."
	},
	["ssdo.format"]      = {
		type = "int",
		default = 1,
		min = 0,
		max = 2,
		category = "SSDO",
		help = "Buffer format: 0 BGRA4444, 1 RGBA8888, 2 RGBA16F."
	},
	["ssdo.debug"]       = {
		type = "bool",
		default = false,
		client = false,
		category = "SSDO",
		help = "Show the raw SSDO buffer."
	}
})

PLUGIN:RegisterOptions({
	["hbao.enabled"]     = {
		type = "bool",
		default = true,
		category = "HBAO",
		help = "Horizon-based ambient occlusion."
	},
	["hbao.quality"]     = {
		type = "int",
		default = 3,
		min = 1,
		max = 3,
		category = "HBAO",
		help = "Quality: 1 to 3."
	},
	["hbao.upsample"]    = {
		type = "bool",
		default = true,
		category = "HBAO",
		help = "Render at half resolution and upsample."
	},
	["hbao.radius"] = {
		type = "float",
		default = 16,
		min = 8,
		max = 128,
		decimals = 1,
		category = "HBAO",
		help = "Sampling radius."
	},
	["hbao.angleBias"] = {
		type = "float",
		default = 5,
		min = 0,
		max = 128,
		decimals = 1,
		category = "HBAO",
		help = "Angle bias."
	},
	["hbao.intensity"] = {
		type = "float",
		default =  2,
		min = 0,
		max = 10,
		decimals = 2,
		category = "HBAO",
		help = "Occlusion intensity."
	},
	["hbao.translucent"] = {
		type = "bool",
		default = true,
		category = "HBAO",
		help = "Draw on the translucent/opaque hook."
	},
	["hbao.debug"]       = {
		type = "bool",
		default = false,
		client = false,
		category = "HBAO",
		help = "Show the raw HBAO buffer."
	}
})

PLUGIN:RegisterOptions({
	["ffxcas.enabled"] = {
		type = "bool",
		default = true,
		category = "FidelityFX CAS",
		help = "Contrast adaptive sharpening."
	},
	["ffxcas.factor"] = {
		type = "float",
		default = 0.35,
		min = 0,
		max = 1.3,
		decimals = 3,
		category = "FidelityFX CAS",
		help = "Sharpening amount."
	},
	["ffxcas.debug"]   = {
		type = "bool",
		default = false,
		client = false,
		category = "FidelityFX CAS",
		help = "Show sharpening edges."
	}
})

PLUGIN:RegisterOptions({
	["sharpness.enabled"] = {
		type = "bool",
		default = false,
		category = "Sharpness",
		help = "Sharpen the image."
	},
	["sharpness.factor"] = {
		type = "float",
		default = -1,
		min = -2,
		max = 2,
		decimals = 3,
		category = "Sharpness",
		help = "Sharpening factor."
	},
	["sharpness.size"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Sharpness",
		help = "Kernel size."
	},
	["sharpness.balance"] = {
		type = "float",
		default = 0.7,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Sharpness",
		help = "Sharpening balance."
	}
})

PLUGIN:RegisterOptions({
	["fxaa.enabled"]          = {
		type = "bool",
		default = false,
		category = "FXAA",
		help = "Fast approximate anti-aliasing."
	},
	["fxaa.quality"]          = {
		type = "int",
		default = 3,
		min = 1,
		max = 3,
		category = "FXAA",
		help = "Quality preset: 1 low, 2 medium, 3 high."
	},
	["fxaa.subpix"] = {
		type = "float",
		default = 0.75,
		min = 0,
		max = 1,
		decimals = 3,
		category = "FXAA",
		help = "Sub-pixel aliasing removal."
	},
	["fxaa.edgeThreshold"] = {
		type = "float",
		default = 0.166,
		min = 0,
		max = 1,
		decimals = 4,
		category = "FXAA",
		help = "Minimum local contrast to filter."
	},
	["fxaa.edgeThresholdMin"] = {
		type = "float",
		default = 0.0833,
		min = 0,
		max = 1,
		decimals = 4,
		category = "FXAA",
		help = "Dark-area trim threshold."
	}
})

PLUGIN:RegisterOptions({
	["outline.enabled"]                  = {
		type = "bool",
		default = false,
		category = "Outline",
		help = "Draw an outline over the scene."
	},
	["outline.scale"]                    = {
		type = "int",
		default = 1,
		min = 0,
		max = 10,
		category = "Outline",
		help = "Outline thickness."
	},
	["outline.depthThreshold"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 1,
		decimals = 4,
		category = "Outline",
		help = "Depth edge threshold."
	},
	["outline.depthNormalThreshold"] = {
		type = "float",
		default = 1.0,
		min = 0,
		max = 1,
		decimals = 4,
		category = "Outline",
		help = "Depth/normal edge threshold."
	},
	["outline.depthNormalThresholdScale"] = {
		type = "float",
		default = 0,
		min = 0,
		max = 10,
		decimals = 4,
		category = "Outline",
		help = "Depth/normal threshold scale."
	},
	["outline.normalThreshold"] = {
		type = "float",
		default = 1.59,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Outline",
		help = "Normal edge threshold."
	},
	["outline.luminanceThreshold"] = {
		type = "float",
		default = 2,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Outline",
		help = "Luminance edge threshold."
	},
	["outline.r"]                        = {
		type = "int",
		default = 0,
		min = 0,
		max = 255,
		category = "Outline",
		help = "Outline colour R."
	},
	["outline.g"]                        = {
		type = "int",
		default = 0,
		min = 0,
		max = 255,
		category = "Outline",
		help = "Outline colour G."
	},
	["outline.b"]                        = {
		type = "int",
		default = 0,
		min = 0,
		max = 255,
		category = "Outline",
		help = "Outline colour B."
	},
	["outline.a"]                        = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "Outline",
		help = "Outline colour A."
	},
	["outline.debug"] = {
		type = "int",
		default = 0,
		min = 0,
		max = 1,
		client = false,
		category = "Outline",
		help = "Outline debug view."
	}
})

PLUGIN:RegisterOptions({
	["smaa.enabled"]            = {
		type = "bool",
		default = true,
		category = "SMAA",
		help = "Subpixel morphological anti-aliasing."
	},
	["smaa.edgeDetect"]         = {
		type = "int",
		default = 2,
		min = 0,
		max = 2,
		category = "SMAA",
		help = "Edge detection: 0 colour, 1 luma, 2 depth."
	},
	["smaa.threshold"] = {
		type = "float",
		default = 0.08,
		min = 0,
		max = 0.5,
		decimals = 4,
		category = "SMAA",
		help = "Edge threshold."
	},
	["smaa.maxSearchSteps"]     = {
		type = "int",
		default = 48,
		min = 0,
		max = 112,
		category = "SMAA",
		help = "Max search steps."
	},
	["smaa.maxSearchStepsDiag"] = {
		type = "int",
		default = 16,
		min = 0,
		max = 20,
		category = "SMAA",
		help = "Max diagonal search steps."
	},
	["smaa.cornerRounding"]     = {
		type = "int",
		default = 55,
		min = 0,
		max = 100,
		category = "SMAA",
		help = "Corner rounding."
	},
	["smaa.weightFormat"]       = {
		type = "bool",
		default = false,
		category = "SMAA",
		help = "Use BGRA4444 weight texture."
	},
	["smaa.debug"] = {
		type = "int",
		default = 0,
		min = 0,
		max = 2,
		client = false,
		category = "SMAA",
		help = "Show an intermediate buffer."
	},
	["smaa.debugShow"]          = {
		type = "bool",
		default = false,
		client = false,
		category = "SMAA",
		help = "Split-screen compare."
	}
})

PLUGIN:RegisterOptions({
	["ddof.enabled"]  = {
		type = "bool",
		default = false,
		category = "Depth of Field",
		help = "Diffuse depth of field."
	},
	["ddof.aperture"] = {
		type = "float",
		default = 16,
		min = 5,
		max = 100,
		decimals = 1,
		category = "Depth of Field",
		help = "Aperture (f-stop)."
	},
	["ddof.radius"] = {
		type = "float",
		default = 2,
		min = 1,
		max = 20,
		decimals = 2,
		category = "Depth of Field",
		help = "Bokeh radius."
	},
	["ddof.near"] = {
		type = "float",
		default = 0.05,
		min = 0.01,
		max = 5,
		decimals = 3,
		category = "Depth of Field",
		help = "Near scale."
	},
	["ddof.manual"]   = {
		type = "bool",
		default = false,
		category = "Depth of Field",
		help = "Use a manual focus distance."
	},
	["ddof.focus"] = {
		type = "float",
		default = 600,
		min = 0,
		max = 1000000,
		decimals = 0,
		category = "Depth of Field",
		help = "Manual focus distance."
	},
	["ddof.mul"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 5,
		decimals = 3,
		category = "Depth of Field",
		help = "Bokeh luminance multiplier."
	},
	["ddof.bias"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 5,
		decimals = 3,
		category = "Depth of Field",
		help = "Bokeh luminance bias."
	},
	["ddof.exposure"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 5,
		decimals = 3,
		category = "Depth of Field",
		help = "Bokeh exposure."
	},
	["ddof.debug"]    = {
		type = "bool",
		default = false,
		client = false,
		category = "Depth of Field",
		help = "Show the circle-of-confusion buffer."
	}
})

PLUGIN:RegisterOptions({
	["ssss.enabled"]           = {
		type = "bool",
		default = true,
		category = "Sun Shafts",
		help = "Screen-space sun shafts (god rays)."
	},
	["ssss.densityMode"]       = {
		type = "bool",
		default = true,
		category = "Sun Shafts",
		help = "Use fog density for the rays."
	},
	["ssss.sunScale"] = {
		type = "float",
		default = 5,
		min = 0.5,
		max = 20,
		decimals = 2,
		category = "Sun Shafts",
		help = "Sun scale."
	},
	["ssss.density"] = {
		type = "float",
		default = 0.85,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Sun Shafts",
		help = "Ray density."
	},
	["ssss.decay"] = {
		type = "float",
		default = 0.7,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Sun Shafts",
		help = "Ray decay."
	},
	["ssss.weight"] = {
		type = "float",
		default = 0.59,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Sun Shafts",
		help = "Ray weight."
	},
	["ssss.exposure"] = {
		type = "float",
		default = 0.12,
		min = 0,
		max = 1,
		decimals = 3,
		category = "Sun Shafts",
		help = "Ray exposure."
	},
	["ssss.quality"]           = {
		type = "int",
		default = 4,
		min = 1,
		max = 4,
		category = "Sun Shafts",
		help = "Quality: 1 to 4."
	},
	["ssss.ultraDownsampling"] = {
		type = "bool",
		default = false,
		category = "Sun Shafts",
		help = "Quarter-resolution downsampling."
	},
	["ssss.debug"]             = {
		type = "bool",
		default = false,
		client = false,
		category = "Sun Shafts",
		help = "Debug view."
	}
})

PLUGIN:RegisterOptions({
	["motionblur.enabled"]    = {
		type = "bool",
		default = true,
		category = "Motion Blur",
		help = "Camera + per-object motion blur."
	},
	["motionblur.x"] = {
		type = "float",
		default = 0.5,
		min = 0.1,
		max = 50,
		decimals = 2,
		category = "Motion Blur",
		help = "Horizontal strength."
	},
	["motionblur.y"] = {
		type = "float",
		default = 0.5,
		min = 0.1,
		max = 50,
		decimals = 2,
		category = "Motion Blur",
		help = "Vertical strength."
	},
	["motionblur.clamp"] = {
		type = "float",
		default = 100,
		min = 1,
		max = 1000,
		decimals = 1,
		category = "Motion Blur",
		help = "Velocity clamp."
	},
	["motionblur.exponent"] = {
		type = "float",
		default = 150,
		min = 5,
		max = 400,
		decimals = 1,
		category = "Motion Blur",
		help = "Camera smoothing exponent."
	},
	["motionblur.perObject"]  = {
		type = "bool",
		default = true,
		category = "Motion Blur",
		help = "Per-object velocity blur."
	},
	["motionblur.scaleNPCs"] = {
		type = "float",
		default = 2,
		min = 0,
		max = 10,
		decimals = 2,
		category = "Motion Blur",
		help = "Per-object NPC velocity scale."
	},
	["motionblur.scaleProps"] = {
		type = "float",
		default = 2,
		min = 0,
		max = 10,
		decimals = 2,
		category = "Motion Blur",
		help = "Per-object prop velocity scale."
	},
	["motionblur.dist"] = {
		type = "float",
		default = 1500,
		min = 0,
		max = 10000,
		decimals = 0,
		category = "Motion Blur",
		help = "Per-object distance cutoff."
	},
	["motionblur.targetFPS"] = {
		type = "float",
		default = 60,
		min = 30,
		max = 300,
		decimals = 0,
		category = "Motion Blur",
		help = "Target FPS for the velocity factor."
	},
	["motionblur.format"]     = {
		type = "bool",
		default = false,
		category = "Motion Blur",
		help = "Velocity buffer format."
	},
	["motionblur.debug"]      = {
		type = "bool",
		default = false,
		client = false,
		category = "Motion Blur",
		help = "Debug view."
	}
})

PLUGIN:RegisterOptions({
	["ssr.enabled"]          = {
		type = "bool",
		default = true,
		category = "SSR",
		help = "Screen-space reflections."
	},
	["ssr.stencil"]          = {
		type = "bool",
		default = true,
		category = "SSR",
		help = "Stencil-masked reflections."
	},
	["ssr.intensity"] = {
		type = "float",
		default = 1,
		min = 0.25,
		max = 20,
		decimals = 2,
		category = "SSR",
		help = "Reflection intensity."
	},
	["ssr.stencilIntensity"] = {
		type = "float",
		default = 1,
		min = 0.25,
		max = 20,
		decimals = 2,
		category = "SSR",
		help = "Stencil reflection intensity."
	},
	["ssr.length"] = {
		type = "float",
		default = 69.94,
		min = 1,
		max = 100,
		decimals = 2,
		category = "SSR",
		help = "Ray start length."
	},
	["ssr.quality"]          = {
		type = "int",
		default = 3,
		min = 1,
		max = 3,
		category = "SSR",
		help = "Quality: 1 to 3."
	},
	["ssr.noMask"]           = {
		type = "bool",
		default = false,
		category = "SSR",
		help = "Disable the reflection mask."
	},
	["ssr.contrast"] = {
		type = "float",
		default = 0,
		min = 0,
		max = 1,
		decimals = 3,
		category = "SSR",
		help = "Reflection contrast."
	},
	["ssr.saturationR"]      = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "SSR",
		help = "Saturation R."
	},
	["ssr.saturationG"]      = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "SSR",
		help = "Saturation G."
	},
	["ssr.saturationB"]      = {
		type = "int",
		default = 255,
		min = 0,
		max = 255,
		category = "SSR",
		help = "Saturation B."
	},
	["ssr.tintR"]            = {
		type = "int",
		default = 128,
		min = 0,
		max = 255,
		category = "SSR",
		help = "Tint R."
	},
	["ssr.tintG"]            = {
		type = "int",
		default = 128,
		min = 0,
		max = 255,
		category = "SSR",
		help = "Tint G."
	},
	["ssr.tintB"]            = {
		type = "int",
		default = 128,
		min = 0,
		max = 255,
		category = "SSR",
		help = "Tint B."
	},
	["ssr.texture"]          = {
		type = "int",
		default = 2,
		min = 1,
		max = 2,
		category = "SSR",
		help = "Framebuffer texture source."
	},
	["ssr.fresnel"] = {
		type = "float",
		default = 2,
		min = 1,
		max = 20,
		decimals = 2,
		category = "SSR",
		help = "Fresnel power."
	},
	["ssr.error"] = {
		type = "float",
		default = 10,
		min = 0,
		max = 500,
		decimals = 1,
		category = "SSR",
		help = "Ray march error tolerance."
	},
	["ssr.auto"]             = {
		type = "bool",
		default = true,
		category = "SSR",
		help = "Automatic mode."
	},
	["ssr.threshold"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 1,
		decimals = 3,
		category = "SSR",
		help = "Reflection threshold."
	},
	["ssr.debug"]            = {
		type = "bool",
		default = false,
		client = false,
		category = "SSR",
		help = "Debug view."
	}
})

PLUGIN:RegisterOptions({
	["ssky.enabled"]    = {
		type = "bool",
		default = false,
		category = "Spherical Sky",
		help = "Spherical/HDRI sky."
	},
	["ssky.adaptation"] = {
		type = "bool",
		default = true,
		category = "Spherical Sky",
		help = "Only enable when the map provides a sky entity."
	},
	["ssky.brightness"] = {
		type = "float",
		default = 1,
		min = 0,
		max = 16,
		decimals = 2,
		category = "Spherical Sky",
		help = "Sky brightness."
	},
	["ssky.tex"]        = {
		type = "string",
		default = "0",
		category = "Spherical Sky",
		help = "Sky texture/material path (or index into the configured list)."
	}
})

PLUGIN:RegisterOptions({
	["contact.enabled"]        = {
		type = "bool",
		default = true,
		category = "Contact Shadows",
		help = "Screen-space contact shadows."
	},
	["contact.points"]         = {
		type = "bool",
		default = true,
		category = "Contact Shadows",
		help = "Point-light support."
	},
	["contact.power"] = {
		type = "float",
		default = 1,
		min = 0.5,
		max = 30,
		decimals = 2,
		category = "Contact Shadows",
		help = "Shadow power."
	},
	["contact.dist"] = {
		type = "float",
		default = 3,
		min = 0.01,
		max = 50,
		decimals = 3,
		category = "Contact Shadows",
		help = "Trace distance."
	},
	["contact.thickness"] = {
		type = "float",
		default = 13,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Contact Shadows",
		help = "Surface thickness."
	},
	["contact.delta"] = {
		type = "float",
		default = 0,
		min = 0,
		max = 30000,
		decimals = 0,
		category = "Contact Shadows",
		help = "Depth delta."
	},
	["contact.softness"] = {
		type = "float",
		default = 0.25,
		min = 0.01,
		max = 1,
		decimals = 3,
		category = "Contact Shadows",
		help = "Shadow softness."
	},
	["contact.auto"]           = {
		type = "bool",
		default = true,
		category = "Contact Shadows",
		help = "Auto-derive shadow colour from ambient."
	},
	["contact.r"]              = {
		type = "int",
		default = 128,
		min = 0,
		max = 255,
		category = "Contact Shadows",
		help = "Shadow colour R (manual)."
	},
	["contact.g"]              = {
		type = "int",
		default = 128,
		min = 0,
		max = 255,
		category = "Contact Shadows",
		help = "Shadow colour G (manual)."
	},
	["contact.b"]              = {
		type = "int",
		default = 128,
		min = 0,
		max = 255,
		category = "Contact Shadows",
		help = "Shadow colour B (manual)."
	},
	["contact.weapon"]         = {
		type = "bool",
		default = true,
		category = "Contact Shadows",
		help = "Weapon contact shadows."
	},
	["contact.weaponStencil"]  = {
		type = "bool",
		default = false,
		category = "Contact Shadows",
		help = "Weapon stencil mask."
	},
	["contact.char"]           = {
		type = "bool",
		default = true,
		category = "Contact Shadows",
		help = "Character contact shadows."
	},
	["contact.charDist"] = {
		type = "float",
		default = 8,
		min = 0,
		max = 30,
		decimals = 2,
		category = "Contact Shadows",
		help = "Character trace distance."
	},
	["contact.charThickness"] = {
		type = "float",
		default = 15,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Contact Shadows",
		help = "Character thickness."
	},
	["contact.charSoftness"] = {
		type = "float",
		default = 0.5,
		min = 0.01,
		max = 1,
		decimals = 3,
		category = "Contact Shadows",
		help = "Character softness."
	},
	["contact.charRenderDist"] = {
		type = "float",
		default = 1000,
		min = 128,
		max = 10000,
		decimals = 0,
		category = "Contact Shadows",
		help = "Character render distance."
	},
	["contact.debug"]          = {
		type = "bool",
		default = false,
		client = false,
		category = "Contact Shadows",
		help = "Debug view."
	}
})

PLUGIN:RegisterOptions({
	["vol.enabled"]    = {
		type = "bool",
		default = false,
		category = "Volumetric Light",
		help = "Volumetric light for projected textures."
	},
	["vol.noShadows"]  = {
		type = "bool",
		default = false,
		category = "Volumetric Light",
		help = "Also draw from lamps without shadows."
	},
	["vol.mul"] = {
		type = "float",
		default = 0,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Volumetric Light",
		help = "Light multiplier."
	},
	["vol.add"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Volumetric Light",
		help = "Additive amount."
	},
	["vol.addProj"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 10,
		decimals = 3,
		category = "Volumetric Light",
		help = "Additive amount (projected)."
	},
	["vol.scattering"] = {
		type = "float",
		default = 0.2,
		min = 0,
		max = 0.99,
		decimals = 3,
		category = "Volumetric Light",
		help = "Mie scattering (Henyey-Greenstein)."
	},
	["vol.dist"] = {
		type = "float",
		default = 192,
		min = 1,
		max = 512,
		decimals = 0,
		category = "Volumetric Light",
		help = "Near fade distance."
	},
	["vol.quad"]       = {
		type = "bool",
		default = false,
		category = "Volumetric Light",
		help = "Quarter-resolution downsampling."
	},
	["vol.debug"] = {
		type = "int",
		default = 0,
		min = 0,
		max = 2,
		client = false,
		category = "Volumetric Light",
		help = "Debug mode (0-2)."
	}
})

PLUGIN:RegisterOptions({
	["physsky.enabled"]     = {
		type = "bool",
		default = false,
		category = "Physical Sky",
		help = "Analytic physical sky dome."
	},
	["physsky.turbidity"] = {
		type = "float",
		default = 1.9,
		min = 0,
		max = 5,
		decimals = 2,
		category = "Physical Sky",
		help = "Atmospheric turbidity (haziness)."
	},
	["physsky.exposition"] = {
		type = "float",
		default = 15.9,
		min = 0,
		max = 125,
		decimals = 2,
		category = "Physical Sky",
		help = "Sky exposition."
	},
	["physsky.sphere"]      = {
		type = "bool",
		default = true,
		category = "Physical Sky",
		help = "Use render.DrawSphere instead of the cheaper mesh."
	},
	["physsky.autosun"]     = {
		type = "bool",
		default = true,
		category = "Physical Sky",
		help = "Derive sun colour from the sky model."
	},
	["physsky.debug"]       = {
		type = "bool",
		default = false,
		client = false,
		category = "Physical Sky",
		help = "Debug view (cloud mask + sun info)."
	},
	["physsky.starScale"] = {
		type = "float",
		default = 5,
		min = 0.5,
		max = 10,
		decimals = 2,
		category = "Physical Sky",
		help = "Star field scale."
	},
	["physsky.starPower"] = {
		type = "float",
		default = 0,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Physical Sky",
		help = "Star field brightness."
	},
	["physsky.starSpeed"] = {
		type = "float",
		default = 0.02,
		min = 0,
		max = 5,
		decimals = 3,
		category = "Physical Sky",
		help = "Star field rotation speed."
	},

	["clouds.enabled"]      = {
		type = "bool",
		default = true,
		category = "Physical Sky",
		help = "Volumetric clouds."
	},
	["clouds.density"] = {
		type = "float",
		default = 0.97,
		min = 0,
		max = 2,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud density."
	},
	["clouds.coverage"] = {
		type = "float",
		default = 71,
		min = 0,
		max = 100,
		decimals = 0,
		category = "Physical Sky",
		help = "Cloud coverage (%)."
	},
	["clouds.sunIntensity"] = {
		type = "float",
		default = 2.27,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud sun intensity."
	},
	["clouds.attenuation"] = {
		type = "float",
		default = 88.27,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud sun attenuation."
	},
	["clouds.attenuation2"] = {
		type = "float",
		default = 15.13,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud sun attenuation 2."
	},
	["clouds.fog"] = {
		type = "float",
		default = 7.96,
		min = 0,
		max = 100,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud fog."
	},
	["clouds.ambient"] = {
		type = "float",
		default = 1.98,
		min = 0,
		max = 5,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud ambient."
	},
	["clouds.speed"] = {
		type = "float",
		default = 0.1,
		min = 0,
		max = 3,
		decimals = 2,
		category = "Physical Sky",
		help = "Cloud movement speed."
	},
	["clouds.min"] = {
		type = "float",
		default = 0,
		min = 0,
		max = 35,
		decimals = 0,
		category = "Physical Sky",
		help = "Minimum cloud layer."
	},
	["clouds.max"] = {
		type = "float",
		default = 20,
		min = 0,
		max = 35,
		decimals = 0,
		category = "Physical Sky",
		help = "Maximum cloud layer."
	}
})

PLUGIN:RegisterOptions({
	["cc.enabled"]    = {
		type = "bool",
		default = true,
		category = "Color Correction",
		help = "Screen-space colour grade."
	},
	["cc.addR"] = {
		type = "float",
		default = 0.035,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Additive red."
	},
	["cc.addG"] = {
		type = "float",
		default = 0.01,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Additive green."
	},
	["cc.addB"] = {
		type = "float",
		default = -0.015,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Additive blue."
	},
	["cc.brightness"] = {
		type = "float",
		default = 0,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Brightness offset."
	},
	["cc.contrast"] = {
		type = "float",
		default = 0.75,
		min = 0,
		max = 3,
		decimals = 3,
		category = "Color Correction",
		help = "Contrast multiplier."
	},
	["cc.saturation"] = {
		type = "float",
		default = 0.92,
		min = 0,
		max = 3,
		decimals = 3,
		category = "Color Correction",
		help = "Colour saturation."
	},
	["cc.mulR"] = {
		type = "float",
		default = 0.025,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Multiplicative red."
	},
	["cc.mulG"] = {
		type = "float",
		default = -0.005,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Multiplicative green."
	},
	["cc.mulB"] = {
		type = "float",
		default = -0.02,
		min = -1,
		max = 1,
		decimals = 3,
		category = "Color Correction",
		help = "Multiplicative blue."
	}
})
