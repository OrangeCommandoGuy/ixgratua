local STAGE = ix.meta.cameraStage or {}
STAGE.__index = STAGE
STAGE.name = "stage"

function STAGE:Apply(rig, state, frame)
end

ix.meta.cameraStage = STAGE
