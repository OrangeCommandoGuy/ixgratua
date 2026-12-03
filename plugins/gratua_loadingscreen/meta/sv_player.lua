local PLAYER = FindMetaTable("Player")

function PLAYER:SendLoadingScreen(opts)
	ix.loading.Start(self, opts)
end

function PLAYER:FinishLoading()
	ix.loading.Finish(self)
end
