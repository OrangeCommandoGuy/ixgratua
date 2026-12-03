# Gra'tua Cuun full repo
<img width="5000" height="5000" alt="gratua" src="https://github.com/user-attachments/assets/00ec6bdc-3a19-4edb-8ad0-0c2d6a9a628f" />

After a while messing with this project I've came to a conclusion that I just can't move it further anymore. Originally designed to be a story-driven linear experience, it really never launched a real game session and took a long way to develop it's visual style and general vibe. now you can scrap it for good!!!!

Helix repo: https://github.com/OrangeCommandoGuy/helix
Workshop collection: https://steamcommunity.com/sharedfiles/filedetails/?id=2838448046

Some important things:
1. A lot of stuff WAS touched by claude/gpt and you can see it. Though a lot of plugins originally were written from scratch by my own hand covered in real flesh, there's a bunch of expansions and rearrangements that came with trying to establish a proper agentic coding routine and made some parts kinda meh. Anyway, the general code quality is still somewhat decent, readable and understandable besides experimental/WIP features (and theres a bunch of them). Code style is coherent. Derma is still hell though
2. Since originally it used WN's "version" of Helix, it is required to run this schema. I'm too lazy to make it compatible with vanilla so you can do it yourself. Helix fork repo is linked above.
3. There will be NO code support. I might give a few advices or explain how some things were designed or how they working in discord, but I won't work on any bug fixes (unless I really want to).

If you're here to scrap or look at something interesting, you might look into..
1. !!!gratua_nextbots plugin.
2. gratua_3d2dhud, !gratua_3d2dbase and gratua_doorlock for examples of 3D2D implementation.
3. gratua_camera for camera obviously.
4. gratua_movement for movement. Probably, the most interesting part of this project: this is the best, prediction-friendly movement implementation you can get in open-source.
5. gratua_music for soundstream architecture and sound layering.
6. gratua_clientscenes maybe?
7. gratua_cinematictools kinda retarded, has decent use although
8. gratua_charclasses with its architecture and coroutine based abilities
9. !gratua_subtitles with decoding speech pacing in wav and auto-generating line timing. claude material tho
10. wn7_gestures: although WENT through a massive path from WN7 and in fact not being the same plugin it was on WN7, it is a plugin that makes work with gestures and blending 'em easier. idk why i didnt rename it ehhh
