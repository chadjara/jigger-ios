"""Pulls the app's own part out of the hang reports (spindumps) XCTest attaches when the app stops
responding, so a "Timed out while evaluating UI query" failure shows what the app was busy doing.
Usage: hang-reports.py <exported attachments folder> <output folder>"""
import json
import pathlib
import re
import sys

src, dest = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
found = 0
for test in json.loads((src / "manifest.json").read_text()):
    for a in test.get("attachments", []):
        if not a.get("suggestedHumanReadableName", "").startswith("Spindump"):
            continue
        text = (src / a["exportedFileName"]).read_text(errors="replace")
        # One section per process, each starting with "Process:   Name [pid]".
        sections = re.split(r"(?m)^(?=Process:\s)", text)
        app = [s for s in sections[1:] if re.match(r"Process:\s+Jigger \[", s)]
        dest.mkdir(parents=True, exist_ok=True)
        name = re.sub(r"\W+", "-", test.get("testIdentifier", "test")).strip("-")
        out = dest / f"{name}-{found + 1}.txt"
        out.write_text(sections[0][:3000] + "\n" + ("\n".join(app) or "(no Jigger process in this report)\n" + text[:20000]))
        print(f"Hang report: {out.name}")
        found += 1
