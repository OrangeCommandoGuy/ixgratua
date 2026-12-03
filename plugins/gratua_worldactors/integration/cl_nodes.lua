local UI = ix.event and ix.event.editorUI

if (!UI) then return end

UI.kindTitle.actorState = "actorActor"
UI.kindTitle.actorKill = "actorDeath"
UI.kindTitle.actorSpeak = "dlggLine"
UI.kindTitle.actorAnim = "dlguBrowseAnim"
UI.kindTitle.actorDialogue = "dlguDialogue"

UI.kindCategory.actorState = "spawn"
UI.kindCategory.actorKill = "spawn"
UI.kindCategory.actorSpeak = "fx"
UI.kindCategory.actorAnim = "fx"
UI.kindCategory.actorDialogue = "player"

UI.entKindLabel.actor = "actorActor"
