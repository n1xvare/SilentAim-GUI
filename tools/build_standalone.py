"""Builds nova_standalone.lua: main.lua + all PNGs embedded as base64 (no GitHub needed)."""
import base64, os
root = os.path.join(os.path.dirname(__file__), "..")
parts = []
for f in sorted(os.listdir(os.path.join(root, "assets"))):
    if f.endswith(".png"):
        b = base64.b64encode(open(os.path.join(root, "assets", f), "rb").read()).decode()
        parts.append('%s="%s"' % (f[:-4], b))
head = "getgenv().NOVA_EMBED={" + ",\n".join(parts) + "}\n"
open(os.path.join(root, "nova_standalone.lua"), "w").write(head + open(os.path.join(root, "main.lua")).read())
print("ok")
