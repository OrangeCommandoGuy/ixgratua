netstream.Hook("ixRiftSync", function(snapshot)
	ix.rift.ApplySnapshot(snapshot)
end)

function ix.rift.RequestSync()
	netstream.Start("ixRiftSyncRequest")
end

if (IsValid(LocalPlayer())) then
	ix.rift.RequestSync()
end
