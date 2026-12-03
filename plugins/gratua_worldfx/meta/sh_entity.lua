local ENTITY = FindMetaTable("Entity")

function ENTITY:IsAmbientEmitter()
	return ix.ambient.IsEmitter(self)
end
