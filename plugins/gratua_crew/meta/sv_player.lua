local client = FindMetaTable("Player")

function client:SendGCNotify(text, category)
	netstream.Start(self, "ixGCNotify", text, category)
end
