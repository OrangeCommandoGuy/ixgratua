ix.meta = ix.meta or {}
local MINIGAME = ix.meta.minigame or {}
MINIGAME.__index = MINIGAME

MINIGAME.id = ""
MINIGAME.name = ""
MINIGAME.timeRestriction = 30
MINIGAME.showTimer = true
MINIGAME.accent = "green"
MINIGAME.palette = nil
MINIGAME.deviceW = 632
MINIGAME.deviceH = 968
MINIGAME.barLeft = "mgReclamatorMkIv"
MINIGAME.barRight = "mgProtocol"
MINIGAME.footRight = "RECLAMATOR · v4.1"
MINIGAME.showBar = true
MINIGAME.showFoot = true
MINIGAME.panelClass = nil
MINIGAME.soundSuccess = "hfg/interface/secret_area.mp3"
MINIGAME.soundFail = "hfg/interface/shieldcon_empty.mp3"
MINIGAME.backdropAlpha = 220
MINIGAME.vignette = 1
MINIGAME.minDuration = 0
MINIGAME.difficulty = 1
MINIGAME.showStreak = true
MINIGAME.resultStyle = "reward"

function MINIGAME:__tostring() return "minigame["..self.id.."]" end
function MINIGAME:GetID() return self.id end
function MINIGAME:GetName() return self.name != "" and L(self.name) or self.id end
function MINIGAME:GetTimeRestriction() return self.timeRestriction end
function MINIGAME:ShouldShowTimer() return self.showTimer != false end
function MINIGAME:ShouldShowBar() return self.showBar != false end
function MINIGAME:ShouldShowFoot() return self.showFoot != false end
function MINIGAME:GetAccent() return self.accent end
function MINIGAME:GetCustomPalette() return self.palette end
function MINIGAME:GetDeviceSize() return self.deviceW, self.deviceH end
function MINIGAME:GetBarLeft() return L(self.barLeft) end
function MINIGAME:GetBarRight() return L(self.barRight) end
function MINIGAME:GetFootRight() return self.footRight end
function MINIGAME:GetPanelClass() return self.panelClass or self.id end
function MINIGAME:GetSoundSuccess() return self.soundSuccess end
function MINIGAME:GetSoundFail() return self.soundFail end
function MINIGAME:GetBackdropAlpha() return self.backdropAlpha end
function MINIGAME:GetVignette() return self.vignette or 0 end
function MINIGAME:GetMinDuration() return self.minDuration or 0 end
function MINIGAME:GetDifficulty() return self.difficulty or 1 end
function MINIGAME:ShouldShowStreak() return self.showStreak != false end
function MINIGAME:GetResultStyle() return self.resultStyle or "reward" end

function MINIGAME:ResolveResultStyle(context)
	if (self:GetResultStyle() == "quiet") then
		return "quiet"
	end

	return (context and context.resultStyle == "quiet") and "quiet" or "reward"
end

function MINIGAME:ResolveDifficulty(context)
	local sessionMul = tonumber(context and context.difficulty) or 1

	return math.max(0.25, self:GetDifficulty() * sessionMul)
end

function MINIGAME:ResolveTimeRestriction(context)
	local override = tonumber(context and context.timeRestriction)

	if (override and override > 0) then
		return override
	end

	return self:GetTimeRestriction()
end

function MINIGAME:Set(key, value)
	self[key] = value

	return self
end

ix.meta.minigame = MINIGAME
