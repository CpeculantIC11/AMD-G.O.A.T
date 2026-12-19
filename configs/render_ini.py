"""Write <name>.local.ini with ${VARS} from the environment filled in (llama-server does not expand them).
usage: MODELS_DIR=/path/to/models python render_ini.py [luce_l8.ini]
"""
import os, pathlib, re, sys

src = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).with_name("luce_l8.ini"))
text = src.read_text(encoding="utf-8")
missing = sorted({v for v in re.findall(r"\$\{(\w+)\}", text) if v not in os.environ})
if missing:
    sys.exit("set these environment variables first: " + ", ".join(missing))
out = src.with_suffix(".local.ini")
out.write_text(re.sub(r"\$\{(\w+)\}", lambda m: os.environ[m.group(1)].replace("\\", "/"), text), encoding="utf-8")
print(f"wrote {out}")
