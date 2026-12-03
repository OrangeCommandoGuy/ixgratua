ix.cinematic = ix.cinematic or {}

ix.cinematic.classes = ix.cinematic.classes or {}

ix.cinematic.classes.ALLOWED = {
	ix_gc_scenic_character = true,
	prop_physics = true
}

ix.cinematic.classes.LABELS = {
	ix_gc_scenic_character = "Scenic character",
	prop_physics = "Prop"
}

ix.cinematic.classes.DEFAULT_ACTOR = "ix_gc_scenic_character"

function ix.cinematic.classes.IsAllowed(class)
	return class != nil and ix.cinematic.classes.ALLOWED[class] == true
end

function ix.cinematic.classes.Label(class)
	return ix.cinematic.classes.LABELS[class] or tostring(class)
end

function ix.cinematic.classes.List()
	local out = {}

	for class in pairs(ix.cinematic.classes.ALLOWED) do
		out[#out + 1] = class
	end

	table.sort(out)

	return out
end

function ix.cinematic.classes.CanAnimate(class)
	return class == "ix_gc_scenic_character"
end
