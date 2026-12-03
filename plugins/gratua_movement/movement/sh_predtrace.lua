local MOVEMENT = MOVEMENT

local RING_SIZE = 128
local ORIGIN_EPS = 0.5
local VEL_EPS = 1
local VAR_EPS = 0.001
local PRINT_BUDGET = 24

local function Snapshot(client, mv, cmd)
	local vars = {}

	for _, movement in ipairs(ix.movement.ordered) do
		local declared = movement.predictedVars

		if (declared) then
			for i = 1, #declared do
				local name = "ixMove_"..movement.id.."_"..declared[i].name
				local get = client["Get"..name]

				if (get) then
					vars[name] = get(client)
				end
			end
		end
	end

	return {num = cmd:CommandNumber(), origin = mv:GetOrigin(), vel = mv:GetVelocity(), vars = vars}
end

if (SERVER) then
	local traced = {}

	netstream.Hook("ixMovePredTraceSet", function(client, on)
		if (!client:IsAdmin()) then return end

		traced[client] = on and true or nil
	end)

	hook.Add("PlayerDisconnected", "ix.gratuaMovement.predtrace", function(client)
		traced[client] = nil
	end)

	function MOVEMENT:SetupMove(client, mv, cmd)
		if (!traced[client]) then return end

		netstream.Start(client, "ixMovePredTrace", Snapshot(client, mv, cmd))
	end

	return
end

local ring = {}
local tracing = false
local printedAt, printedCount = 0, 0

local function Budget()
	if (RealTime() - printedAt > 1) then
		printedAt = RealTime()
		printedCount = 0
	end

	printedCount = printedCount + 1

	return printedCount <= PRINT_BUDGET
end

local function Fmt(v)
	if (isvector(v)) then
		return string.format("(%.1f,%.1f,%.1f)", v.x, v.y, v.z)
	elseif (isnumber(v)) then
		return string.format("%.3f", v)
	end

	return tostring(v)
end

local function Differs(a, b, eps)
	if (isvector(a) and isvector(b)) then
		return math.abs(a.x - b.x) > eps or math.abs(a.y - b.y) > eps or math.abs(a.z - b.z) > eps
	elseif (isnumber(a) and isnumber(b)) then
		return math.abs(a - b) > eps
	end

	return a != b
end

function MOVEMENT:SetupMove(client, mv, cmd)
	if (!tracing) then return end
	if (!IsFirstTimePredicted()) then return end

	ring[cmd:CommandNumber() % RING_SIZE] = Snapshot(client, mv, cmd)
end

netstream.Hook("ixMovePredTrace", function(sv)
	local cl = ring[sv.num % RING_SIZE]

	if (!cl or cl.num != sv.num) then return end

	if (Differs(cl.origin, sv.origin, ORIGIN_EPS) and Budget()) then
		MsgN(string.format("[predtrace] cmd %d: m_vecOrigin cl=%s sv=%s", sv.num, Fmt(cl.origin), Fmt(sv.origin)))
	end

	if (Differs(cl.vel, sv.vel, VEL_EPS) and Budget()) then
		MsgN(string.format("[predtrace] cmd %d: m_vecVelocity cl=%s sv=%s", sv.num, Fmt(cl.vel), Fmt(sv.vel)))
	end

	for name, svValue in pairs(sv.vars) do
		local clValue = cl.vars[name]

		if (Differs(clValue, svValue, VAR_EPS) and Budget()) then
			MsgN(string.format("[predtrace] cmd %d: %s cl=%s sv=%s", sv.num, name, Fmt(clValue), Fmt(svValue)))
		end
	end
end)

concommand.Add("ix_movement_predtrace", function(_, _, args)
	tracing = tobool(args[1] or "1")
	ring = {}

	netstream.Start("ixMovePredTraceSet", tracing)
	MsgN("[predtrace] "..(tracing and "ON - admin only; the server confirms by sending snapshots" or "off"))
end)
