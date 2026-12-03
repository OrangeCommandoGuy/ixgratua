# Gra'tua Survey

A configurable live poll / survey system for the Gra'tua Cuun schema, built on
the `gratua_newuitoolkit` Derma kit. Three surfaces — a **GM constructor**, a
**player overlay**, and a **staff results board** — over one flexible,
DB-backed, metaobject core.

```
gratua_survey/
  sh_plugin.lua            metadata · ix.config knobs · meta/ + nets/ includes
  libs/
    sh_survey.lua          response-type registry + audience registry + builtins
    sv_survey.lua          DB persistence, publish/broadcast, response collection, live results
    cl_survey.lua          client entry points (open builder/results, show poll, …)
    sh_commands.lua        /SurveyBuilder · /SurveyResults · /SurveyEnd (adminOnly)
  meta/
    sh_survey.lua          ix.meta.survey — a built poll: validation, aggregation, serialization
  nets/
    sv_nets.lua            client → server (publish, respond, watch, end, delete)
    cl_nets.lua            server → client (open, show, close, outcome, results, ack)
  derma/
    cl_survey_control.lua  ixSurveyControl — the answer widget (type-driven)
    cl_survey_card.lua     ixSurveyCard    — the poll card chrome (shared preview/player)
    cl_survey_builder.lua  ixSurveyBuilder — the GM constructor
    cl_survey_poll.lua     ixSurveyPoll    — the player overlay (queue, timer, submit, recap)
    cl_survey_results.lua  ixSurveyChart + ixSurveyResults — the staff board + bar charts
  languages/               sh_english · sh_russian
```

## Everything is a registry

Nothing about a response type is hardcoded into the UI. A type is one
self-describing object, registered with `ix.survey.RegisterType`, that drives
the builder's parameter fields, the answer control, validation and the result
graph at once:

```lua
ix.survey.RegisterType("scale", {
    name = "Шкала 1–N", code = "SCALE", numeric = true,
    display = "cells",            -- cells | buttons | options | pips
    orientation = "vertical",     -- result chart layout
    configFields = {              -- becomes the builder's ПАРАМЕТРЫ section
        {key = "scaleMax", kind = "number", min = 5, max = 10, default = 10, label = "…"},
        {key = "lowLabel", kind = "text", default = "Скучно", label = "…"},
        {key = "highLabel", kind = "text", default = "Огонь", label = "…"},
    },
    Options = function(survey) ... end,   -- the discrete answer options
    Summary = function(survey, results, counts) ... end, -- headline + notes
})
```

Built-ins: **scale** (1–N), **nps** (0–10 loyalty), **yesno**, **choice**
(multi-option), **pips** (1–N notches). Add a sixth and it appears in the
constructor chip row, collects answers and graphs itself with no other changes.

Audiences are a registry too (`ix.survey.RegisterAudience`) — `all`, `players`
(no staff), `faction` (the GM's team), `test` (just the GM). Each resolves to a
live player list at publish time.

## Flow

1. A GM runs `/SurveyBuilder`. The server snapshots audience sizes and opens the
   constructor; the GM authors a poll and watches the live player-preview update.
2. **ТРАНСЛИРОВАТЬ** sends the def over netstream. The server validates and
   clamps it to the type schema, resolves recipients, persists it (`ix_surveys`)
   and pushes `ixSurveyShow` to every recipient.
3. Players answer in `ixSurveyPoll`. Responses are validated server-side, stored
   on the `SURVEY` object and saved (coalesced). The poll auto-closes on its
   timer or when everyone has answered.
4. Staff open `/SurveyResults`, pick a survey and watch the tally update live.
   If "show results" was enabled, respondents see the recap graph on close.

## Config (Options → survey)

* `surveyDefaultTimer` — default response timer a fresh poll starts on (60s)
* `surveyMaxChoices` — cap on multiple-choice options (8)
* `surveyHistory` — how many closed surveys the board keeps (40)
* `surveyGMTag` — the tag shown atop the player's card

## Commands

* `/SurveyBuilder` — open the constructor *(adminOnly)*
* `/SurveyResults` — open the results board *(adminOnly)*
* `/SurveyEnd [id]` — close a survey early; blank ends the newest active one *(adminOnly)*

## Security

Management access is one choke point: `ix.survey.CanManage(client)` checks the
CAMI privilege **`Helix - Manage Surveys`** (`MinAccess = "admin"`, registered in
`libs/sh_survey.lua`), so any CAMI-aware admin mod can delegate it. Netstream is
not gated by the command system, so every management receiver in `nets/sv_nets.lua`
(publish, watch, end, delete) re-checks `CanManage` server-side and type-checks its
payload; `ix.survey.Publish` re-checks again internally. Player-facing receivers
(respond, unwatch) validate types only. Builder payloads are never trusted:
`SanitizeQuestions`/`SanitizeConfig` clamp every question to its type schema,
recipients are recomputed authoritatively at publish time, and responses go
through the type's `Validate` before they are stored.

## Internals worth knowing

* `sv_survey.lua` state: `stored` (id → SURVEY, active + history), `dbIDs`
  (id → true for rows that exist in `ix_surveys`), `viewers` (id → set of staff
  watching live results).
* Saves while a poll is live are coalesced through `MarkDirty` (one write 0.6s
  after the last response) instead of hitting the DB per answer.
* `SURVEY:GetResults(bIncludeIdentities)` reveals voter names only on the staff
  board path; player-facing recaps and anonymous polls never serialize identities.
  `GetClientPayload` is the player slice — it never includes responses.
* Builder structural changes (question add/remove, type switch) rebuild the left
  column on the NEXT frame (`QueueRebuild`) so a widget is never destroyed inside
  its own click handler.
* The builder coerces the outgoing def to plain primitives so the netstream
  encoder can't choke on non-serializable values.
* Type registry: `RegisterType` merges over an existing def so client behaviour
  attached after the shared def loads is preserved on re-register.
