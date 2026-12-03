local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Codex"
PLUGIN.description = "Block-based lore codex: a metaobject registry of entries built from "..
	"revealable blocks (notes, sections, facts, quotes, images, redactions, cross-links). "..
	"Players browse the КОДЕКС tab; GMs compose entries and reveal blocks one at a time in a "..
	"full live editor (CodexEditor), with redactions and per-block reveal kept server-side."
PLUGIN.author = "Naast"

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sh_commands.lua")
