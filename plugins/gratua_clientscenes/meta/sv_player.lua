local PLAYER = FindMetaTable("Player")

function PLAYER:SetCScene(id)
	netstream.Start(self, "ixCSceneStart", id)
end

function PLAYER:EndCScene(id)
	netstream.Start(self, "ixCSceneEnd", id)
end
