ix.ragdoll = ix.ragdoll or {}

ix.ragdoll.netStart = "ixRagdollTransitionStart"
ix.ragdoll.netStop = "ixRagdollTransitionStop"

ix.ragdoll.classes = ix.ragdoll.classes or {}

function ix.ragdoll.Register(class, data)
	ix.ragdoll.classes[class] = data or {}
end

function ix.ragdoll.GetClass(entity)
	return IsValid(entity) and ix.ragdoll.classes[entity:GetClass()] or nil
end
