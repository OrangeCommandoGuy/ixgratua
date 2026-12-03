# Gra’tua ARG

When `argEnabled` is on, non-admins cannot create or select a Helix character. The character menu opens the Imperial terminal instead. Admins retain normal character access. Existing characters are neither deleted nor forcibly unloaded by enabling the mode; for an event that starts with no active characters, configure the mode before players join.

## Operate the room

Use **Tab → Config → ARG** as an administrator.

| Config | Default | Purpose |
| --- | --- | --- |
| `argEnabled` | `false` | Enable the live sequence for non-admins |
| `argReadyRequired` | `2` | Ready players needed to start |
| `argPCSSession` | empty | PCS session ID |
| `argOpeningScene` | empty | Optional published timeline ID |

Configure the session, optional scene, and threshold before switching the mode on. Leave the scene field blank for no opening. `albekor` is an example PCS template, not a finished episode. The cinematic starts as soon as the ready group has its PCS characters and observer views. The handoff times out after 30 seconds; failed handoffs return the group to the room unready instead of releasing players into an unassigned world view.

To test the terminal yourself, load a character and run `/ARGPreview` in chat or `ix ARGPreview` in the console. The preview opens the same full-screen Imperial terminal and sequence as the live mode, with a private ready room. It works whether or not live ARG is enabled, does not count toward the public quorum, and does not start PCS. Use **Выйти из просмотра** or run the command again to close it.

The first verified pass starts the same ending for every live participant. The full `thewake_terminal.wav` plays before the two-second terminal shutdown. The screen fades to black, then reveals the ready room with looping `music/ambient/sickness.mp3`. A late join sees the remaining sequence or enters the ready room directly if it has finished. Everyone must still mark themselves ready. Private preview never releases the live group. Turning ARG off resets the shared pass without ending a running PCS session.

While live ARG is on, administrators can use `/ARGMonitor <player>` to follow a player's terminal and progress or `/ARGMonitor` to watch the live ready room. Use the exact roster name, SteamID, or SteamID64 to select a player. Monitoring is read-only: it shows the server-driven transcript and phase, not typed drafts, submitted responses, or answer keys. Close private preview before monitoring.

The room lists all connected human players, but only ready players are handed to PCS. PCS template limits still apply: remaining participants observe. The scoped run does not start the global GMWait intermission. Late joins queue for the next launch, not an already-running session. After the session ends, that group returns to the room unready. Characterless participants regain their ordinary menu when the ARG gate and any PCS run have ended.

## Ownership

- `sequence/sv_questions.lua` holds answer keys and presents only the active prompt and audio cue. `meta/sv_argplayer.lua` owns per-connection state; `sv_arg.lua` owns the character gate, roster and PCS handoff.
- `cl_arg.lua` owns the character-menu takeover. `derma/cl_terminal.lua` keeps the original artwork, layout and CRT effects without toolkit framing; `cl_media.lua` owns phase audio. The bounded transcript types, slides and fades each message. Sending an answer sweeps the input underline and echoes the submitted text in the local log only. The answer field keeps its draft until the server advances the sequence.
- An incorrect answer returns to the first question without replaying startup. Preview and live play follow the same rule.
- `sh_text.lua` is the single Russian script. It registers the same text under both Helix phrase tables so the terminal, configuration and command help stay Russian without changing other plugins' locale behavior.
- `sequence/sh_boot.lua` defines the ending beats shared by the server and client: music, repeated question, response, silence and authorization. Rendering and sound use that timeline; catch-up never plays a burst of cues.
- `bash .agents/skills/gratua-dev/verify.sh arg` exercises both realm bootstraps, the PCS start/end paths, and the Russian terminal under both game locale settings.
