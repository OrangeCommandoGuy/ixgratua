"""Build the Gra'tua shader pack.

Compiles every unit listed in SHADERS with ShaderCompile, packs the .vcs files
into a GMA with a build-timestamp version prefixed onto every name, and writes
the base64 blob plus the unit manifest to shaderlib/cl_shaderpack.lua.

The version prefix is the delivery mechanism, not hygiene: Source caches shader
lookups by name for the whole process, including failures, so every build being
a brand-new name is what makes a rebuilt shader actually load.

Usage:  python build_pack.py [--force]
"""

import base64
import io
import os
import struct
import subprocess
import sys
import time

# unit name -> shader model. The Lua side derives $pixshader from this
# ("20b" drops the trailing b, "30" keeps its exact name). The library ships
# SM3: the schema's UI already depends on the RNDX/MGFX ps30 packs, so 2.0b
# compatibility buys nothing here and SM3 buys VPOS and real loops.
SHADERS = {
    "gratua_damage": "30",
    "gratua_damage_field": "30",
    "gratua_field": "30",
    "gratua_beam": "30",
    "gratua_cone": "30",
    "gratua_grade": "30",
    "gratua_colorgrade": "30",
    "gratua_colorgrade_upload": "30",
    "gratua_shell": "30",
    "gratua_signal": "30",
    "gratua_veil": "30",
    "gratua_holo": "30",
    "gratua_crt": "30",
    "gratua_persist": "30",
    "gratua_space": "30",
    "gratua_hexglitch": "30",
    "gratua_hexleak": "30",
    "gratua_redscape": "30",
    "gratua_slice": "30",
    "gratua_ward": "30",
    "gratua_haze": "30",
    "gratua_impact": "30",
    "gratua_scan": "30",
    "gratua_lens": "30",
    "gratua_ghost": "30",
    "gratua_plume": "30",
    "gratua_rift": "30",
}

# vertex shaders: source stem -> model. World geometry needs the passthrough
# MVP transform (measured: the stock vertex path shreds world quads), and
# studio models need the model VS paired with $softwareskin (measured: that
# flag is what delivers skinned positions + real normals to a custom VS).
VERTEX_SHADERS = {
    "gratua_damage": "30",
    "gratua": "30",
    "gratua_shell": "30",
    "gratua_model": "30",
    "gratua_leak": "30",
    "gratua_colorgrade_upload": "30",
}


class GMAWriter:
    def __init__(self, name):
        self.name = name
        self.entries = []

    def add_file(self, name, content):
        self.entries.append((name.replace("\\", "/"), content))

    @staticmethod
    def _cstring(buffer, text):
        buffer.write(text.encode("utf-8") + b"\0")

    def data(self):
        buffer = io.BytesIO()
        buffer.write(b"GMAD")
        buffer.write(struct.pack("B", 3))
        buffer.write(struct.pack("<Q", 12345678901234567))
        buffer.write(struct.pack("<Q", int(time.time())))
        buffer.write(b"\0")
        self._cstring(buffer, self.name)
        self._cstring(buffer, "")
        self._cstring(buffer, "gratua")
        buffer.write(struct.pack("<i", 1))

        for index, (name, content) in enumerate(self.entries, start=1):
            buffer.write(struct.pack("<I", index))
            self._cstring(buffer, name)
            buffer.write(struct.pack("<Q", len(content)))
            buffer.write(struct.pack("<I", 0))

        buffer.write(struct.pack("<I", 0))
        for _, content in self.entries:
            buffer.write(content)
        buffer.write(struct.pack("<I", 0))
        return buffer.getvalue()


def find_compiler(gmod_root):
    candidates = [
        os.environ.get("SHADERCOMPILE"),
        os.path.join(gmod_root, "addons", "lua-mgfx", "tools",
                     "sdk_screenspace_shaders", "shadersrc", "bin", "ShaderCompile.exe"),
    ]
    for candidate in candidates:
        if candidate and os.path.isfile(candidate):
            return candidate
    sys.exit("ERROR: ShaderCompile.exe not found (set SHADERCOMPILE or install ficool2's SDK)")


def compile_shader(compiler, src_dir, name, kind, model, force):
    source = f"{name}_{kind}2x.hlsl" if kind == "ps" else f"{name}_{kind}xx.hlsl"
    if not os.path.isfile(os.path.join(src_dir, source)):
        sys.exit(f"ERROR: missing source {source}")

    args = [compiler, "/O", "3", "-ver", model, "-shaderpath", src_dir]
    if force:
        args.append("-force")
    args.append(source)

    proc = subprocess.run(args, cwd=src_dir, capture_output=True, text=True)
    output = (proc.stdout or "") + (proc.stderr or "")

    vcs = os.path.join(src_dir, "shaders", "fxc", f"{name}_{kind}{model}.vcs")
    failed = proc.returncode != 0 or "FAILED:" in output or "ERROR(S)" in output
    if failed or not os.path.isfile(vcs):
        for line in output.splitlines():
            if "error" in line.lower() or "FAILED" in line:
                print(f"  {line}")
        sys.exit(f"ERROR: {name} did not compile")

    print(f"  ok    {name}_{kind}{model}")
    return vcs


def main():
    force = "--force" in sys.argv
    src_dir = os.path.dirname(os.path.abspath(__file__))
    gmod_root = os.path.abspath(os.path.join(src_dir, *[".."] * 5))
    compiler = find_compiler(gmod_root)

    version = str(int(time.time()))
    writer = GMAWriter(f"gratua_shaders_{version}")

    print(f"building pack {version}")
    for name, model in sorted(SHADERS.items()):
        vcs = compile_shader(compiler, src_dir, name, "ps", model, force)
        with open(vcs, "rb") as handle:
            writer.add_file(f"shaders/fxc/{version}_{name}_ps{model}.vcs", handle.read())

    for name, model in sorted(VERTEX_SHADERS.items()):
        vcs = compile_shader(compiler, src_dir, name, "vs", model, force)
        with open(vcs, "rb") as handle:
            writer.add_file(f"shaders/fxc/{version}_{name}_vs{model}.vcs", handle.read())

    encoded = base64.b64encode(writer.data()).decode("ascii")
    out_path = os.path.abspath(os.path.join(src_dir, "..", "shaderlib", "cl_shaderpack.lua"))

    units = "\n".join(
        f'\t["{name}"] = "{model}",' for name, model in sorted(SHADERS.items())
    )

    with open(out_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(
            "-- GENERATED by shadersrc/build_pack.py - do not edit, rebuild instead.\n"
            "-- Decodes the versioned shader pack into data/ and mounts it before any\n"
            "-- library material exists; ix.shader materials stamp this version into\n"
            "-- every $pixshader so each build is a fresh name in Source's shader cache.\n\n"
            "ix.shader = ix.shader or {}\n"
            f'ix.shader.packVersion = "{version}"\n'
            "ix.shader.packUnits = {\n"
            f"{units}\n"
            "}\n\n"
            "local GMA = [========[" + encoded + "]========]\n\n"
            "do\n"
            '\tlocal gmaName = "gratua_shaders_" .. ix.shader.packVersion .. ".gma"\n'
            "\tlocal decoded = util.Base64Decode(GMA)\n\n"
            "\tif (!decoded or #decoded == 0) then\n"
            '\t\tErrorNoHalt("[gratua_shaders] shader pack failed to decode\\n")\n'
            "\t\treturn\n"
            "\tend\n\n"
            '\tif (!file.Exists(gmaName, "DATA") or file.Size(gmaName, "DATA") != #decoded) then\n'
            "\t\tfile.Write(gmaName, decoded)\n"
            "\tend\n\n"
            '\tix.shader.packMounted = game.MountGMA("data/" .. gmaName) == true\n\n'
            "\tif (!ix.shader.packMounted) then\n"
            '\t\tErrorNoHalt("[gratua_shaders] shader pack failed to mount\\n")\n'
            "\tend\n"
            "end\n"
        )

    size_kb = len(encoded) / 1024
    print(f"wrote {out_path} ({size_kb:.0f} KB base64, {len(SHADERS)} units)")


if __name__ == "__main__":
    main()
