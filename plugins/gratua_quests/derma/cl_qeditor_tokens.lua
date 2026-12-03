local function GC() return ix.gratua end

local function ED() return ix.gratua.editor end

local TOKEN_HELP = {
	cur = "questDoneSoFar",
	max = "questHowManyNeeded",
	remain = "questRemainingMaxCur",
	name = "questQuestName"
}

local ORDER = {"cur", "max", "remain", "name"}

function ix.quest.TokenMenuItems(entry, onChanged)
	local gc = GC()
	local items = {}

	local function Apply(token)
		local value, caret = entry:GetValue(), entry:GetCaretPos()
		local head, tail = ED().SplitAtGlyph(value, caret)

		if (head:sub(-1) == "%") then
			value = head:sub(1, -2)..tail
			caret = caret - 1
		end

		local text, newCaret = ED().InsertAtCaret(value, caret, token)

		entry.ixTokenBusy = true
		entry:SetText(text)
		entry:SetCaretPos(newCaret)
		entry.ixTokenPrev = text
		entry.ixTokenBusy = nil

		entry:RequestFocus()
		if (onChanged) then
			onChanged(text)
		end
	end

	for _, key in ipairs(ORDER) do
		if (ix.quest.DESCRIPTION_TOKENS[key]) then
			items[#items + 1] = {
				text = "%"..key.."%   —   "..L(TOKEN_HELP[key]),
				accent = gc.colors.redMid,
				fn = function() Apply("%"..key.."%") end
			}
		end
	end

	return items
end

function ix.quest.OpenTokenMenu(entry, onChanged)
	if (!IsValid(entry)) then return end

	local x, y = entry:LocalToScreen(0, entry:GetTall())
	ED().Menu(x, y, ix.quest.TokenMenuItems(entry, onChanged))
end

function ix.quest.AttachTokenMenu(entry, onChanged)
	if (!IsValid(entry) or entry.ixTokenHooked) then return entry end
	entry.ixTokenHooked = true
	entry.ixTokenPrev = entry:GetValue()

	local base = entry.OnChange
	entry.OnChange = function(s)
		if (base) then
			base(s)
		end

		local value = s:GetValue()
		local previous = s.ixTokenPrev
		s.ixTokenPrev = value

		if (s.ixTokenBusy or !previous or #value != #previous + 1) then return end

		local head = ED().SplitAtGlyph(value, s:GetCaretPos())
		if (head:sub(-1) != "%") then return end

		s.ixTokenBusy = true
		ix.quest.OpenTokenMenu(s, onChanged)
		s.ixTokenBusy = nil
	end

	return entry
end
