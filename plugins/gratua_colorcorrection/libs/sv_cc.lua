ix.cc = ix.cc or {}
ix.cc.entity = ix.cc.entity or {}
ix.cc.maps = {
	["rp_crisis_ivent"] = "materials/gratua/color/actionred_lut.raw"
}

function ix.cc:CreateEntity(filename)
	local cc = ents.Create("color_correction")
	cc:SetKeyValue("filename", filename)
	cc:SetKeyValue("targetname", "gratua_cc")
	cc:SetKeyValue("minfalloff", "-1")
	cc:SetKeyValue("maxfalloff", "-1")
	cc:SetKeyValue("exclusive", "1")
	cc:Spawn()
	cc:Activate()

	ix.cc.entity = cc
	return cc
end

function ix.cc:StartColorCorrection(filename)
	ix.cc:StopColorCorrection()
	ix.cc:CreateEntity(filename)
end

function ix.cc:StopColorCorrection()
	if (ix.cc.entity) then
		if (IsValid(ix.cc.entity)) then
			ix.cc.entity:Remove()
		end

		ix.cc.entity = false
	end
end
