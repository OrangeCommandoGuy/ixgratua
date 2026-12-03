local client = FindMetaTable("Player")

function client:GetScene()
	return self:GetLocalVar("ixScene", false)
end
