# Gra'tua Chatbox — "comms log"

The chatbox rendered as the screens-comms **COMMS·CHAT** console through the
`ix.gratua` kit: a title wedge + live radio-status strip pinned to the top, a
notched red-line panel, a channel chip and the say-prompt. The message stream
is rebuilt as comms-log lines — `[HH:MM] [CHANNEL] message` in the condensed
face — driven by Helix's own chat system: the channel tag comes from the live
`CHAT_CLASS` each message renders under, the chip from `ix.chat.Parse` of
what's being typed.

Contracts worth knowing:

* All tab/command/sizing logic and the `ixChatMessage` networking are
  unchanged from stock Helix — the backend is fully supported.
* **The toolkit loads after this plugin** (load order), so every paint
  resolves `ix.gratua` at runtime and falls back to the flat legacy style if
  the kit is absent. Don't hoist kit lookups to load time.
* Comms-log channel tags map chat-class uniqueID → `{tag, colour}`; unknown
  classes fall back to their own uniqueID + colour, notices read as СИСТЕМА.
* The radio-status strip mirrors live state: open channels = chat tabs,
  active channel = active tab, transmit line = current say-prefix.

## Net

`ixChatMessage` (client → server) is capped at 2048 chars, must contain a
non-whitespace character, and is rate-limited to one message per 0.5s per
client; it feeds `hook.Run("PlayerSay", ...)` on the server.
