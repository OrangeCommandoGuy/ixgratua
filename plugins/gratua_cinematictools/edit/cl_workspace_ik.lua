ix.cinematic.workspace = ix.cinematic.workspace or {}
ix.cinematic.workspace.ik = ix.cinematic.workspace.ik or {}

local IK = ix.cinematic.workspace.ik
local EPSILON = 0.0001
local POSITION_TOLERANCE = 0.02
local RELATIVE_TOLERANCE = 0.002
local CHAINS = {
	{"cineWIKLeftArm", "L_UpperArm", "L_Forearm", "L_Hand"},
	{"cineWIKRightArm", "R_UpperArm", "R_Forearm", "R_Hand"},
	{"cineWIKLeftLeg", "L_Thigh", "L_Calf", "L_Foot"},
	{"cineWIKRightLeg", "R_Thigh", "R_Calf", "R_Foot"}
}
local PREFIX = "ValveBiped.Bip01_"

ix.cinematic.workspace.ik.OFFSET_LIMIT = 64

local function Finite(value)
	return isnumber(value) and value == value and math.abs(value) < math.huge
end

local function Unit(delta)
	local length = delta:Length()
	if (!Finite(length) or length < EPSILON) then return end

	return delta / length, length
end

local function Perpendicular(direction)
	local reference = math.abs(direction.y) < 0.9 and Vector(0, 1, 0) or Vector(0, 0, 1)
	return Unit(reference - direction * direction:Dot(reference))
end

function ix.cinematic.workspace.ik.SolveTarget(root, joint, tip, target)
	local _, upper = Unit(joint - root)
	local _, lower = Unit(tip - joint)
	local direction, distance = Unit(target - root)
	if (!upper or !lower or !direction) then return end

	local reach = math.Clamp(distance, math.max(EPSILON, math.abs(upper - lower)), upper + lower)
	local limb = Unit(tip - root)
	local elbow = joint - root
	local pole = limb and (elbow - limb * limb:Dot(elbow)) or elbow
	local bend = Unit(pole - direction * direction:Dot(pole)) or Perpendicular(direction)
	local along = (upper * upper - lower * lower + reach * reach) / (2 * reach)
	local height = math.sqrt(math.max(0, upper * upper - along * along))

	return root + direction * along + bend * height, root + direction * reach, reach != distance
end

local function ChainIndices(model, names)
	local root, joint, tip = model:LookupBone(names[1]), model:LookupBone(names[2]), model:LookupBone(names[3])
	if (!root or root < 0 or !joint or joint < 0 or !tip or tip < 0 or root == joint or joint == tip or root == tip
		or model:GetBoneParent(joint) != root or model:GetBoneParent(tip) != joint) then return end

	return root, joint, tip
end

function ix.cinematic.workspace.ik.Chains(model)
	local chains = {}
	for _, preset in ipairs(CHAINS) do
		local names = {PREFIX..preset[2], PREFIX..preset[3], PREFIX..preset[4]}
		if (ChainIndices(model, names)) then
			chains[#chains + 1] = {label = preset[1], names = names}
		end
	end

	return chains
end

local function RebuildBones(model)
	model:InvalidateBoneCache()
	model:SetupBones()
end

local function ChildPos(model, index)
	local matrix = model:GetBoneMatrix(index)
	return matrix and matrix:GetTranslation()
end

local function RotateToward(ang, before, after)
	local from, to = Unit(before), Unit(after)
	if (!from or !to) then return end

	local dot = math.Clamp(from:Dot(to), -1, 1)
	local axis = Unit(from:Cross(to))
	if (!axis and dot > 0) then return ang end

	ang:RotateAroundAxis(axis or Perpendicular(from), math.deg(math.acos(dot)))
	return ang
end

local function AlignChild(model, parent, child, target, tolerance)
	local matrix, position = model:GetBoneMatrix(parent), ChildPos(model, child)
	if (!matrix or !position) then return end

	local pivot = matrix:GetTranslation()
	local desired = RotateToward(matrix:GetAngles(), position - pivot, target - pivot)
	if (!desired) then return end

	local basisIndex = model:GetBoneParent(parent)
	model:ManipulateBoneAngles(parent, angle_zero)
	RebuildBones(model)
	local neutral = model:GetBoneMatrix(parent)
	if (!neutral) then return end

	local neutralAngle = neutral:GetAngles()
	local _, localAngle = WorldToLocal(vector_origin, desired, vector_origin, neutralAngle)
	model:ManipulateBoneAngles(parent, localAngle)
	RebuildBones(model)
	position = ChildPos(model, child)
	if (position and position:DistToSqr(target) <= tolerance) then return localAngle end

	local basis = basisIndex and basisIndex >= 0 and model:GetBoneMatrix(basisIndex)
	local basisAngle = basis and basis:GetAngles() or model:GetAngles()
	local _, neutralInParent = WorldToLocal(vector_origin, neutralAngle, vector_origin, basisAngle)
	local _, desiredInParent = WorldToLocal(vector_origin, desired, vector_origin, basisAngle)
	local _, inverseNeutral = WorldToLocal(vector_origin, angle_zero, vector_origin, neutralInParent)
	_, localAngle = LocalToWorld(vector_origin, inverseNeutral, vector_origin, desiredInParent)
	model:ManipulateBoneAngles(parent, localAngle)
	RebuildBones(model)
	position = ChildPos(model, child)
	if (position and position:DistToSqr(target) <= tolerance) then return localAngle end
end

local function SolveModel(model, root, joint, tip, offset)
	RebuildBones(model)
	local a, b, c = ChildPos(model, root), ChildPos(model, joint), ChildPos(model, tip)
	if (!a or !b or !c) then return end

	local delta = model:LocalToWorld(offset) - model:GetPos()
	if (!Unit(delta)) then return end

	local elbow, goal, clamped = IK.SolveTarget(a, b, c, c + delta)
	if (!elbow) then return end

	local tolerance = math.max(POSITION_TOLERANCE, ((b - a):Length() + (c - b):Length()) * RELATIVE_TOLERANCE) ^ 2
	local upper = AlignChild(model, root, joint, elbow, tolerance)
	if (!upper) then return end

	local lower = AlignChild(model, joint, tip, goal, tolerance)
	local finalRoot, finalJoint = ChildPos(model, root), ChildPos(model, joint)
	if (!lower or !finalRoot or finalRoot:DistToSqr(a) > tolerance
		or !finalJoint or finalJoint:DistToSqr(elbow) > tolerance) then return end

	return upper, lower, clamped
end

function ix.cinematic.workspace.ik.Solve(model, names, offset)
	for _, axis in ipairs({"x", "y", "z"}) do
		local value = offset[axis]
		if (!Finite(value) or math.abs(value) > IK.OFFSET_LIMIT) then return end
	end

	local root, joint, tip = ChainIndices(model, names)
	if (!root) then return end

	local originalRoot, originalJoint = model:GetManipulateBoneAngles(root), model:GetManipulateBoneAngles(joint)
	local ok, upper, lower, clamped = pcall(SolveModel, model, root, joint, tip, offset)
	model:ManipulateBoneAngles(root, originalRoot)
	model:ManipulateBoneAngles(joint, originalJoint)
	RebuildBones(model)
	if (!ok or !upper) then return end

	return {upper, lower}, clamped
end
