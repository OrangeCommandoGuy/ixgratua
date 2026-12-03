ix.cinematic = ix.cinematic or {}
ix.cinematic.actionList = ix.cinematic.actionList or {}

function ix.cinematic.RegisterAction(id, data)
	if (!isstring(id)) then
		ErrorNoHalt("[cinematic] RegisterAction called without a valid string id\n")
		return
	end

	if (isfunction(data)) then
		data = {OnRun = data}
	end

	data.id = id
	data.name = data.name or id
	data.description = data.description or ""
	data.params = data.params or {}

	ix.cinematic.actionList[id] = data

	return data
end

function ix.cinematic.GetAction(id)
	return ix.cinematic.actionList[id]
end

function ix.cinematic.RunAction(id, scene, cinemaster, params, client)
	local action = ix.cinematic.actionList[id]

	if (!action or !action.OnRun) then
		ErrorNoHalt("[cinematic] unknown event action '"..tostring(id).."'\n")
		return
	end

	local ok, err = pcall(action.OnRun, scene, cinemaster, params or {}, client)

	if (!ok) then
		ErrorNoHalt("[cinematic] action '"..tostring(id).."' errored: "..tostring(err).."\n")
	end
end

local TL = ix.cinematic.util

local function Actor(scene, id)
	if (!scene or !id or id == "") then return nil end
	if (scene.GetSceneEntity) then return scene:GetSceneEntity(id) end

	return scene.entities and scene.entities[id] or nil
end

local function LookupSeq(ent, name)
	local seq, resolved, exact = ix.cinematic.anim.Resolve(ent, name)

	if (!seq) then
		ErrorNoHalt("[cinematic] no sequence '"..tostring(name).."' on "..
			tostring(IsValid(ent) and ent:GetModel() or "?").."\n")
		return nil
	end

	if (!exact) then
		MsgC(Color(230, 190, 90), "[cinematic] '"..tostring(name).."' -> '"..
			tostring(resolved).."' for "..tostring(ent:GetModel()).."\n")
	end

	return seq
end

ix.cinematic.RegisterAction("spawn_entity", {
	name = "Spawn entity",
	description = "Spawns an entity owned by the scene (auto-removed on finish).",
	params = {
		{key = "class", type = "string", default = "prop_physics", label = "Class"},
		{key = "model", type = "string", default = "", label = "Model"},
		{key = "pos",   type = "vector", label = "Position"},
		{key = "ang",   type = "angle",  label = "Angle"},
		{key = "id",    type = "string", default = "", label = "Bind id"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = scene:AddEntity(p.class or "prop_physics", (p.id != "" and p.id) or nil, true)
		if (!IsValid(ent)) then return end

		if (p.model and p.model != "") then
			ent:SetModel(p.model)
		end

		if (p.pos) then
			ent:SetPos(TL.ToVector(p.pos))
		end

		if (p.ang) then
			ent:SetAngles(TL.ToAngle(p.ang))
		end

		ent:Spawn()
		ent:Activate()

		if (p.id and p.id != "") then
			scene.entitiesById = scene.entitiesById or {}
			scene.entitiesById[p.id] = ent
		end
	end
})

ix.cinematic.RegisterAction("emit_sound", {
	name = "Emit sound",
	description = "Plays a one-shot sound through the scene soundstream.",
	params = {
		{key = "sound",  type = "string", default = "", label = "Sound path"},
		{key = "volume", type = "number", default = 1, label = "Volume"}
	},
	OnRun = function(scene, cinemaster, p)
		if (!p.sound or p.sound == "") then return end

		if (ix.music and ix.music.Soundstream) then
			ix.music.Soundstream:PlaySound(p.sound, nil, nil, nil, nil, nil, p.volume or 1)
		end
	end
})

ix.cinematic.RegisterAction("audio_subtitled", {
	nameKey = "cineVoiceLine",
	descriptionKey = "cineVoiceLineDescription",
	params = {
		{key = "sound", type = "sound", labelKey = "cineVoiceSound"},
		{key = "caption", type = "caption", labelKey = "cineVoiceCaption"},
		{key = "speaker", type = "string", labelKey = "cineVoiceSpeaker"},
		{key = "speakerColor", type = "color", labelKey = "cineVoiceSpeakerColor"},
		{key = "volume", type = "number", default = 1, min = 0, max = 1, labelKey = "cineVoiceVolume"}
	},
	GetDuration = function(params) return ix.cinematic.audio.VoiceDuration(params) end,
	OnRun = SERVER and function(session, _, params)
		ix.cinematic.session.PlayVoiceLine(session, params)
	end or nil
})

local function Ss()
	return ix.music and ix.music.Soundstream or nil
end

local function Blank(v)
	return (isstring(v) and v != "") and v or nil
end

ix.cinematic.RegisterAction("soundstream_play", {
	name = "Music · Play",
	descriptionKey = "cineMusicPlayDescription",
	params = {
		{key = "comp", type = "composition", default = "", labelKey = "cineMusicPlaySource", allowPath = true},
		{key = "section",   type = "ss_section",  default = "", label = "Start section (optional)"},
		{key = "volume",    type = "number",      default = 1,  label = "Volume"},
		{key = "fadeIn",    type = "number",      default = 0,  label = "Fade in (s)"},
		{key = "crossfade", type = "number",      default = 0,  label = "Crossfade out previous (s)"},
		{key = "loop",      type = "bool",        default = true, label = "Loop"}
	},
	OnRun = SERVER and function(_, _, params)
		ix.cinematic.PlayMusic(params)
	end or nil
})

ix.cinematic.RegisterAction("soundstream_blend", {
	name = "Music · Blend to",
	description = "Crossfade the soundstream to another composition, optionally aligned to a beat or bar of the current music.",
	params = {
		{key = "comp",    type = "composition", default = "", label = "Composition"},
		{key = "section", type = "ss_section",  default = "", label = "Start section (optional)"},
		{key = "volume",  type = "number",      default = 1,  label = "Volume"},
		{key = "fade",    type = "number",      default = 2,  label = "Crossfade (s)"},
		{key = "loop",    type = "bool",        default = true, label = "Loop"},
		{key = "onBeat",  type = "bool",        default = false, label = "Align to beat"},
		{key = "onBar",   type = "bool",        default = false, label = "Align to bar"}
	},
	OnRun = function(scene, cinemaster, p)
		local s = Ss()
		if (!s or !Blank(p.comp)) then return end

		s:BlendTo(p.comp, {
			fade = p.fade or 2,
			volume = p.volume or 1,
			loop = p.loop != false,
			section = Blank(p.section),
			onBeat = p.onBeat or nil,
			onBar = p.onBar or nil
		})
	end
})

ix.cinematic.RegisterAction("soundstream_section", {
	name = "Music · Switch section",
	description = "Switch the live composition to a named section (verse / chorus / bridge). Seamless at the loop by default; crossfade and/or quantise to a beat or bar.",
	params = {
		{key = "comp",      type = "composition", default = "", label = "Composition (for the section list)"},
		{key = "section",   type = "ss_section",  default = "", label = "Section"},
		{key = "crossfade", type = "number",      default = 0,  label = "Crossfade (s) · 0 = seamless"},
		{key = "onBeat",    type = "bool",        default = false, label = "Align to beat"},
		{key = "onBar",     type = "bool",        default = false, label = "Align to bar"},
		{key = "immediate", type = "bool",        default = false, label = "Switch now"}
	},
	OnRun = function(scene, cinemaster, p)
		local s = Ss()
		if (!s or !Blank(p.section)) then return end

		s:QueueSection(p.section, {
			crossfade = (p.crossfade and p.crossfade > 0) and p.crossfade or nil,
			onBeat = p.onBeat or nil,
			onBar = p.onBar or nil,
			immediate = p.immediate or nil
		})
	end
})

ix.cinematic.RegisterAction("soundstream_layer", {
	name = "Music · Layer volume",
	description = "Fade a single stem / layer of the live composition in or out (e.g. swell the vocals).",
	params = {
		{key = "comp",   type = "composition", default = "", label = "Composition (for the layer list)"},
		{key = "layer",  type = "ss_layer",    default = "", label = "Layer / stem"},
		{key = "volume", type = "number",      default = 1,  label = "Volume"},
		{key = "fade",   type = "number",      default = 1,  label = "Fade (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		local s = Ss()
		if (!s or !Blank(p.layer)) then return end

		s:SetLayerVolume(p.layer, p.volume or 1, p.fade or 0)
	end
})

ix.cinematic.RegisterAction("soundstream_master", {
	name = "Music · Master volume",
	description = "Set the soundstream master gain (0-1) for everyone.",
	params = {
		{key = "volume", type = "number", default = 1, label = "Master volume"}
	},
	OnRun = function(scene, cinemaster, p)
		local s = Ss()
		if (!s) then return end

		s:SetMasterVolume(p.volume or 1)
	end
})

ix.cinematic.RegisterAction("soundstream_stop", {
	name = "Music · Stop",
	description = "Fade out and stop the scene soundstream.",
	params = {
		{key = "fade", type = "number", default = 2, label = "Fade out (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		local s = Ss()
		if (!s) then return end

		s:Stop(p.fade or 0)
	end
})

ix.cinematic.RegisterAction("char_gesture", {
	name = "Actor: gesture",
	description = "Plays an overlay gesture (scenic characters or NPCs).",
	params = {
		{key = "target",   type = "entity",   label = "Actor"},
		{key = "gesture",  type = "sequence", default = "", label = "Gesture"},
		{key = "autostop", type = "bool",     default = true, label = "Auto-stop"},
		{key = "speed",    type = "number",   default = 1, label = "Speed"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent) or p.gesture == "") then return end

		if (ent.DoGesture) then
			ent:DoGesture(p.gesture, p.autostop != false, p.speed or 1)
		elseif (ent.AddGestureSequence) then
			local seq = LookupSeq(ent, p.gesture)

			if (seq) then
				ent:AddGestureSequence(seq, p.autostop != false)
			end
		end
	end
})

ix.cinematic.RegisterAction("char_sequence", {
	name = "Actor: play sequence",
	description = "Plays a full-body sequence (blocking on scenic chars; instant set otherwise).",
	params = {
		{key = "target",   type = "entity",   label = "Actor"},
		{key = "sequence", type = "sequence", default = "", label = "Sequence"},
		{key = "speed",    type = "number",   default = 1, label = "Speed"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent) or p.sequence == "") then return end

		if (ent.AddToCoroutine and ent.PlaySequenceAndPWait) then
			ent:AddToCoroutine(function()
				ent:PlaySequenceAndPWait(p.sequence, p.speed or 1)
			end)
		else
			local seq = LookupSeq(ent, p.sequence)

			if (seq) then
				ent:ResetSequence(seq)
				ent:SetPlaybackRate(p.speed or 1)
			end
		end
	end
})

ix.cinematic.RegisterAction("char_moveto", {
	name = "Actor: move to",
	description = "Walks a scenic character to a position (optionally with a move sequence).",
	params = {
		{key = "target",    type = "entity",   label = "Actor"},
		{key = "pos",       type = "vector",   label = "Destination"},
		{key = "speed",     type = "number",   default = 50, label = "Speed (u/s)"},
		{key = "animation", type = "sequence", default = "", label = "Move sequence"},
		{key = "faceMove",  type = "bool",     default = true, label = "Face movement"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent) and ent.AddToCoroutine and ent.MoveToPos) then
			ent:AddToCoroutine(function()
				ent:MoveToPos(
					TL.ToVector(p.pos),
					p.speed or 50,
					(p.animation != "" and p.animation) or nil,
					true,
					p.faceMove == false
				)
			end)
		end
	end
})

ix.cinematic.RegisterAction("char_face", {
	name = "Actor: face",
	description = "Turns the actor to face a position or another entity.",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "lookAt", type = "entity", label = "Face entity"},
		{key = "pos",    type = "vector", label = "…or position"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent)) then return end

		local look = Actor(scene, p.lookAt)
		local pos = IsValid(look) and look:GetPos() or TL.ToVector(p.pos)

		if (ent.FacePos) then
			ent:FacePos(pos)
		else
			ent:SetAngles(Angle(0, (pos - ent:GetPos()):Angle().y, 0))
		end
	end
})

ix.cinematic.RegisterAction("char_poseparam", {
	name = "Actor: animate pose param",
	description = "Eases a pose parameter over time (instant on non-scenic entities).",
	params = {
		{key = "target", type = "entity",    label = "Actor"},
		{key = "param",  type = "poseparam", default = "head_yaw", label = "Pose param"},
		{key = "value",  type = "number",    default = 0, label = "Value"},
		{key = "time",   type = "number",    default = 1, label = "Time (s)"},
		{key = "ease",   type = "string",    default = "InOutSine", label = "Ease"},
		{key = "hold",   type = "number",    default = 0, label = "Hold (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent) or p.param == "") then return end

		if (ent.RegisterPPAnimation) then
			ent:RegisterPPAnimation(
				p.param,
				p.value or 0,
				(p.ease != "" and p.ease) or "InOutSine",
				p.time or 1,
				p.hold or 0,
				0
			)
		else
			ent:SetPoseParameter(p.param, p.value or 0)
		end
	end
})

ix.cinematic.RegisterAction("char_setpose", {
	name = "Actor: set pose param",
	description = "Sets a pose parameter instantly (any animated entity).",
	params = {
		{key = "target", type = "entity",    label = "Actor"},
		{key = "param",  type = "poseparam", default = "head_yaw", label = "Pose param"},
		{key = "value",  type = "number",    default = 0, label = "Value"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent) and p.param != "") then
			ent:SetPoseParameter(p.param, p.value or 0)
		end
	end
})

ix.cinematic.RegisterAction("char_eyelook", {
	name = "Actor: eye-look",
	description = "Aims the actor's eyes at a target entity or position.",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "lookAt", type = "entity", label = "Look at entity"},
		{key = "pos",    type = "vector", label = "…or position"},
		{key = "time",   type = "number", default = 0.4, label = "Time (s)"},
		{key = "ease",   type = "string", default = "OutSine", label = "Ease"},
		{key = "hold",   type = "number", default = 2, label = "Hold (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent)) then return end

		local look = Actor(scene, p.lookAt)
		local tp = IsValid(look) and (look.EyePos and look:EyePos() or look:GetPos()) or TL.ToVector(p.pos)

		if (ent.RegisterEyeAnimation) then
			ent:RegisterEyeAnimation(tp, (p.ease != "" and p.ease) or "OutSine", p.time or 0.4, p.hold or 2, 0)
		elseif (ent.SetEyeTarget) then
			ent:SetEyeTarget(tp)
		end
	end
})

ix.cinematic.RegisterAction("char_speak", {
	name = "Actor: speak",
	description = "Plays a sound from the actor (lipsync where the model/sound supports it).",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "sound",  type = "string", default = "", label = "Sound / sentence"},
		{key = "pitch",  type = "number", default = 100, label = "Pitch"},
		{key = "level",  type = "number", default = 75, label = "Sound level"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent) and p.sound and p.sound != "") then
			ent:EmitSound(p.sound, p.level or 75, p.pitch or 100)
		end
	end
})

ix.cinematic.RegisterAction("char_flex", {
	name = "Actor: facial flex",
	description = "Sets a facial flex weight by name (expressions).",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "flex",   type = "string", default = "smile", label = "Flex name"},
		{key = "weight", type = "number", default = 1, label = "Weight (0-1)"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent) or !ent.GetFlexIDByName or p.flex == "") then return end

		local id = ent:GetFlexIDByName(p.flex)

		if (id) then
			ent:SetFlexWeight(id, p.weight or 1)
		end
	end
})

ix.cinematic.RegisterAction("char_bodygroup", {
	name = "Actor: bodygroup",
	description = "Sets a bodygroup value (clothing / variants).",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "group",  type = "number", default = 0, label = "Bodygroup id"},
		{key = "value",  type = "number", default = 0, label = "Value"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent) and ent.SetBodygroup) then
			ent:SetBodygroup(math.floor(p.group or 0), math.floor(p.value or 0))
		end
	end
})

ix.cinematic.RegisterAction("char_skin", {
	name = "Actor: skin",
	description = "Sets the model skin index.",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "skin",   type = "number", default = 0, label = "Skin"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent)) then
			ent:SetSkin(math.floor(p.skin or 0))
		end
	end
})

ix.cinematic.RegisterAction("char_scale", {
	name = "Actor: model scale",
	description = "Scales the model uniformly, optionally over time.",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "scale",  type = "number", default = 1, label = "Scale"},
		{key = "time",   type = "number", default = 0, label = "Transition (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent)) then
			ent:SetModelScale(p.scale or 1, math.max(0, p.time or 0))
		end
	end
})

ix.cinematic.RegisterAction("char_color", {
	name = "Actor: colour",
	description = "Tints the actor (RGBA); alpha < 255 switches to a translucent render mode.",
	params = {
		{key = "target", type = "entity", label = "Actor"},
		{key = "r", type = "number", default = 255, label = "R"},
		{key = "g", type = "number", default = 255, label = "G"},
		{key = "b", type = "number", default = 255, label = "B"},
		{key = "a", type = "number", default = 255, label = "A"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent)) then return end

		local a = math.Clamp(math.floor(p.a or 255), 0, 255)
		ent:SetRenderMode(a < 255 and RENDERMODE_TRANSALPHA or RENDERMODE_NORMAL)
		ent:SetColor(Color(p.r or 255, p.g or 255, p.b or 255, a))
	end
})

function ix.cinematic.AttachEntity(ent, parent, opts)
	if (!IsValid(ent) or !IsValid(parent) or ent == parent) then return end

	opts = opts or {}
	ent:SetMoveType(MOVETYPE_NONE)

	if (opts.bonemerge) then
		ent:SetParent(parent)
		ent:AddEffects(EF_BONEMERGE)
		ent:SetLocalPos(vector_origin)
		ent:SetLocalAngles(angle_zero)
		return
	end

	if (opts.bone and opts.bone != "" and parent.LookupBone and ent.FollowBone) then
		local b = parent:LookupBone(opts.bone)

		if (b and b >= 0) then
			ent:FollowBone(parent, b)
			ent:SetLocalPos(TL.ToVector(opts.pos))
			ent:SetLocalAngles(TL.ToAngle(opts.ang))
			return
		end
	end

	ent:SetParent(parent)
	ent:SetLocalPos(TL.ToVector(opts.pos))
	ent:SetLocalAngles(TL.ToAngle(opts.ang))
end

function ix.cinematic.DetachEntity(ent)
	if (!IsValid(ent)) then return end

	ent:RemoveEffects(EF_BONEMERGE)
	ent:SetParent(nil)
end

ix.cinematic.RegisterAction("char_parent", {
	name = "Actor: parent / attach",
	description = "Attaches the actor to another scene entity: bonemerge (weapon-in-hand), a named bone (+offset), or plain parenting. Detach undoes it. The editor previews the latest of these at the playhead.",
	params = {
		{key = "target",    type = "entity", label = "Actor / prop"},
		{key = "parent",    type = "entity", label = "Parent entity"},
		{key = "bonemerge", type = "bool",   default = false, label = "Bonemerge"},
		{key = "bone",      type = "string", default = "", label = "Parent bone (optional)"},
		{key = "pos",       type = "vector", label = "Local offset"},
		{key = "ang",       type = "angle",  label = "Local rotation"},
		{key = "detach",    type = "bool",   default = false, label = "Detach instead"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent)) then return end

		if (p.detach) then
			ix.cinematic.DetachEntity(ent)

			return
		end

		ix.cinematic.AttachEntity(ent, Actor(scene, p.parent), {
			bonemerge = p.bonemerge,
			bone = p.bone,
			pos = p.pos,
			ang = p.ang
		})
	end
})

local SHOOT_TYPES = {
	"blaster",
	"blaster_blue",
	"blaster_green",
	"blaster_violet",
	"rocket",
	"mortar",
	"grenade",
	"cluster",
	"flak",
	"scatter",
	"railgun",
	"bouncer",
	"ricochet",
	"piercer",
	"chain_lightning",
	"splitter",
	"seeker",
	"homing",
	"incendiary",
	"flame",
	"frost",
	"poison",
	"singularity",
	"mine",
	"sticky",
	"boomerang",
	"orbital_strike"
}

ix.cinematic.RegisterAction("char_shoot", {
	name = "Actor: shoot",
	description = "Fires real travel-time bolts (the nextbot/weapon gc_projectile system) from the actor — muzzle flash, fire sound, spread, bursts. Shoots from the attached weapon's muzzle when one is set.",
	params = {
		{key = "target",   type = "entity", label = "Shooter"},
		{key = "weapon",   type = "entity", label = "Weapon prop (muzzle)"},
		{key = "at",       type = "entity", label = "Aim at entity"},
		{key = "pos",      type = "vector", label = "…or aim position"},
		{key = "type",     type = "enum",   default = "blaster", label = "Projectile", options = SHOOT_TYPES},
		{key = "count",    type = "number", default = 1, label = "Shots"},
		{key = "interval", type = "number", default = 0.18, label = "Interval (s)"},
		{key = "spread",   type = "number", default = 1.5, label = "Spread (deg)"},
		{key = "damage",   type = "number", default = 0, label = "Damage (0 = preset)"},
		{key = "sound",    type = "string", default = "nbots/weapons/e-11/fire_e11.wav", label = "Fire sound"},
		{key = "face",     type = "bool",   default = true, label = "Face the target"}
	},
	OnRun = function(scene, cinemaster, p)
		local shooter = Actor(scene, p.target)
		if (!IsValid(shooter) or !ix.projectile) then return end

		local weapon = Actor(scene, p.weapon)

		local function AimPoint()
			local at = Actor(scene, p.at)
			if (IsValid(at)) then return at:WorldSpaceCenter() end
			if (p.pos) then return TL.ToVector(p.pos) end

			return nil
		end

		local function Muzzle()
			if (IsValid(weapon)) then
				local att = weapon.GetAttachment and weapon:GetAttachment(1)

				return (att and att.Pos) or weapon:GetPos(), weapon
			end

			local i = shooter.LookupAttachment and shooter:LookupAttachment("eyes") or 0
			local att = (i and i > 0) and shooter:GetAttachment(i)

			return (att and att.Pos) or shooter:WorldSpaceCenter(), nil
		end

		if (p.face != false and shooter.FacePos) then
			local ap = AimPoint()

			if (ap) then
				shooter:FacePos(ap)
			end
		end

		local count = math.max(1, math.floor(p.count or 1))
		local interval = math.max(0.05, p.interval or 0.18)
		local spread = math.max(0, p.spread or 0)

		local function FireOne()
			if (!IsValid(shooter)) then return end

			local src, fxEnt = Muzzle()
			local target = AimPoint()
			local dir = target and (target - src):GetNormalized()
				or (IsValid(fxEnt) and fxEnt:GetForward()) or shooter:GetForward()

			if (spread > 0) then
				local a = dir:Angle()
				a:RotateAroundAxis(a:Up(), math.Rand(-spread, spread))
				a:RotateAroundAxis(a:Right(), math.Rand(-spread, spread))
				dir = a:Forward()
			end

			ix.projectile.MuzzleFlash(fxEnt, src + fxEnt:GetForward() * 2, dir, p.type or "blaster")

			if (p.sound and p.sound != "") then
				shooter:EmitSound(p.sound, 100, math.random(90, 110), 0.75, CHAN_WEAPON)
			end

			ix.projectile.Fire(shooter, src, dir, p.type or "blaster",
				(p.damage and p.damage > 0) and {damage = p.damage} or nil)
		end

		FireOne()

		for i = 1, count - 1 do
			timer.Simple(i * interval, FireOne)
		end
	end
})

ix.cinematic.RegisterAction("char_input", {
	name = "Actor: fire input",
	description = "Fires a map I/O input on the entity (SetAnimation, Ignite, Color, …).",
	params = {
		{key = "target", type = "entity", label = "Entity"},
		{key = "input",  type = "string", default = "", label = "Input"},
		{key = "param",  type = "string", default = "", label = "Parameter"},
		{key = "delay",  type = "number", default = 0, label = "Delay (s)"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent) and ent.Fire and p.input and p.input != "") then
			ent:Fire(p.input, p.param or "", math.max(0, p.delay or 0))
		end
	end
})

ix.cinematic.RegisterAction("char_freeze_pose", {
	name = "Actor: freeze pose",
	description = "Holds a sequence frozen at a cycle (static cinematic poses).",
	params = {
		{key = "target",   type = "entity",   label = "Actor"},
		{key = "sequence", type = "sequence", default = "", label = "Sequence"},
		{key = "cycle",    type = "number",   default = 0, label = "Cycle (0-1)"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)
		if (!IsValid(ent) or p.sequence == "") then return end

		local seq = LookupSeq(ent, p.sequence)
		if (!seq) then return end

		ent:ResetSequence(seq)
		ent:SetCycle(math.Clamp(p.cycle or 0, 0, 1))
		ent:SetPlaybackRate(0)
	end
})

ix.cinematic.RegisterAction("char_remove", {
	name = "Actor: remove",
	description = "Removes the actor from the scene.",
	params = {
		{key = "target", type = "entity", label = "Actor"}
	},
	OnRun = function(scene, cinemaster, p)
		local ent = Actor(scene, p.target)

		if (IsValid(ent)) then
			ent:Remove()
		end
	end
})
