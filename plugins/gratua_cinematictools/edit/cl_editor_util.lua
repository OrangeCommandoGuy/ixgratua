ix.cinematic = ix.cinematic or {}

function ix.cinematic.DrawThickLine(x1, y1, x2, y2, w, col)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if (len < 0.5) then return end

	surface.SetDrawColor(col)

	local px, py = -dy / len, dx / len
	local n = math.max(1, math.Round(w))

	for i = 0, n - 1 do
		local o = i - (n - 1) * 0.5
		surface.DrawLine(x1 + px * o, y1 + py * o, x2 + px * o, y2 + py * o)
	end
end

function ix.cinematic.NiceTimeStep(pps)
	local target = (ix.gratua and ix.gratua.Scale(90) or 90) / pps

	for _, s in ipairs({0.1, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120}) do
		if (s >= target) then return s end
	end

	return 300
end

ix.cinematic.EASE_NAMES = {
	"Linear",
	"InSine",
	"OutSine",
	"InOutSine",
	"InQuad",
	"OutQuad",
	"InOutQuad",
	"InCubic",
	"OutCubic",
	"InOutCubic",
	"InQuart",
	"OutQuart",
	"InOutQuart",
	"InQuint",
	"OutQuint",
	"InOutQuint",
	"InExpo",
	"OutExpo",
	"InOutExpo",
	"InCirc",
	"OutCirc",
	"InOutCirc",
	"InBack",
	"OutBack",
	"InOutBack",
	"InElastic",
	"OutElastic",
	"InOutElastic",
	"InBounce",
	"OutBounce",
	"InOutBounce"
}
