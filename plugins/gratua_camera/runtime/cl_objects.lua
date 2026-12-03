ix.camera.input = ix.camera.input or ix.meta.cameraInput:New()
ix.camera.input.Apply = nil
setmetatable(ix.camera.input, ix.meta.cameraInput)
ix.camera.input.swayAng = ix.camera.input.swayAng or Angle()

ix.camera.shake = ix.camera.shake or ix.meta.cameraShake:New()
ix.camera.shake.AddTrauma = nil
ix.camera.shake.Poll = nil
ix.camera.shake.Frame = nil
setmetatable(ix.camera.shake, ix.meta.cameraShake)

function ix.camera.AddTrauma(amount)
	ix.camera.shake:AddTrauma(amount)
end
