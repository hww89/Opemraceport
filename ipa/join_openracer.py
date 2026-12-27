# Joins the OpenRacer parts into OpenRacer.ipa (Pythonista 3, or any Python 3).
import hashlib, os

COUNT, SHA256 = 4, "00e6b9ebf1ba7826394cb86a7eb32aff9961306026b9f6ad54dd8406d7a4a5d5"
here = os.path.dirname(os.path.abspath(__file__))
names = ["OpenRacer-part%d.bin" % i for i in range(1, COUNT + 1)]
found = {n: os.path.join(here, n) for n in names if os.path.isfile(os.path.join(here, n))}

if len(found) < COUNT:
    import dialogs  # Pythonista: pick the parts from the Files app
    while len(found) < COUNT:
        missing = [n for n in names if n not in found]
        print("Pick: " + ", ".join(missing))
        path = dialogs.pick_document(types=["public.data"])
        if not path:
            raise SystemExit("Cancelled")
        name = os.path.basename(path)
        if name in missing:
            found[name] = path
        else:
            print("Not a missing part: " + name)

out = os.path.join(here, "OpenRacer.ipa")
digest = hashlib.sha256()
with open(out, "wb") as o:
    for n in names:
        with open(found[n], "rb") as f:
            for block in iter(lambda: f.read(1 << 20), b""):
                o.write(block)
                digest.update(block)

if digest.hexdigest() != SHA256:
    os.remove(out)
    raise SystemExit("A part is damaged. Download the parts again.")
print("Done: OpenRacer.ipa is complete and verified.")
try:
    import console
    console.open_in(out)  # share sheet: Save to Files, or open in SideStore
except ImportError:
    pass
