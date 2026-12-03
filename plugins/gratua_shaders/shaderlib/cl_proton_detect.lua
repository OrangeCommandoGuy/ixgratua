--[[
	GModPatchTool (formerly GModCEFCodecFix) detection code example

	Copyright 2024-2025, Solstice Game Studios (solsticegamestudios.com)
	LICENSE: GNU General Public License v3.0

	Purpose: Detects if GModPatchTool's CEF patches have been applied successfully on a GMod client.

	Contact:
		Repository: https://github.com/solsticegamestudios/GModPatchTool/
		Discord: https://solsticegamestudios.com/discord/
		Email: contact@solsticegamestudios.com
]]

local CEFAvailable = BRANCH == "x86-64" or system.IsWindows()
CEFCodecFixChecked = false
CEFCodecFixAvailable = false

hook.Add("PreRender", "CEFCodecFixCheck", function()
	hook.Remove("PreRender", "CEFCodecFixCheck")

	print("Querying CEF Codec Support...")

	if !CEFAvailable then
		CEFCodecFixAvailable = false
		CEFCodecFixChecked = true
		print("CEF does not have CEFCodecFix")
		hook.Run("CEFCodecFixStatus", CEFAvailable, CEFCodecFixAvailable)
		hook.Run("PostCEFCodecFixStatus", CEFAvailable, CEFCodecFixAvailable)
		return
	end

	local cefTestPanel = vgui.Create("DHTML", nil, "CEFCodecFixCheck")
	cefTestPanel:SetSize(32, 32)
	cefTestPanel:SetKeyboardInputEnabled(false)
	cefTestPanel:SetMouseInputEnabled(false)
	function cefTestPanel:Paint()
		return true
	end
	function cefTestPanel:RemoveWhileHidden()
		self:SetVisible(false)
		self:Remove()
	end

	cefTestPanel:SetHTML("")

	function cefTestPanel:OnDocumentReady()
		if !CEFCodecFixChecked then
			self:AddFunction("gmod", "getCodecStatus", function(codecStatus)
				CEFCodecFixAvailable = codecStatus
				CEFCodecFixChecked = true

				if CEFCodecFixAvailable then
					print("CEF has CEFCodecFix")
				else
					print("CEF does not have CEFCodecFix")
				end

				hook.Run("CEFCodecFixStatus", CEFAvailable, CEFCodecFixAvailable)
				hook.Run("PostCEFCodecFixStatus", CEFAvailable, CEFCodecFixAvailable)
				self:RemoveWhileHidden()
			end)

			self:QueueJavascript([[gmod.getCodecStatus(document.createElement("video").canPlayType('video/mp4; codecs="avc1.42E01E, mp4a.40.2"') == "probably")]])
		elseif IsValid(self) then
			self:RemoveWhileHidden()
		end
	end
end)
