"""Creates the wanted simulator and prints UDID=... and DEVICE=... (for $GITHUB_ENV).
Usage: python3 scripts/ios/create_sim.py "<model>" <iOS major>
Falls back to the closest model of the same family / newest runtime, and says so."""
import json, subprocess, sys


def simctl(*a):
    return subprocess.run(["xcrun", "simctl", *a], capture_output=True, text=True, check=True).stdout


wanted, major = sys.argv[1], sys.argv[2]
d = json.loads(simctl("list", "-j", "devicetypes", "runtimes"))
rts = sorted((r for r in d["runtimes"] if r.get("isAvailable") and ".SimRuntime.iOS" in r["identifier"]),
             key=lambda r: [int(x) for x in r["version"].split(".")])
if not rts:
    sys.exit("No iOS runtime on this Mac")
family = "iPad" if wanted.startswith("iPad") else "iPhone"


def names(r):
    return [t["name"] for t in r.get("supportedDeviceTypes") or d["devicetypes"]]


def plain(n):
    # Not the iPhone Duo: it has two screens and `simctl io screenshot` gets no image from it
    return n.startswith(family) and "Duo" not in n


# Best runtime first: the wanted iOS major, then the newest. A Mac can have several runtimes at one version
# (some only for one device, like the Duo): take the first that offers the wanted model, else a regular
# device of the same family.
pool = sorted(rts, key=lambda r: (r["version"].split(".")[0] == str(major), [int(x) for x in r["version"].split(".")]),
              reverse=True)
rt = next((r for r in pool if wanted in names(r)), None) or next((r for r in pool if any(plain(n) for n in names(r))), None)
if rt is None:
    sys.exit(f"No iOS runtime on this Mac has a {family} device")
types = {t["name"]: t for t in rt.get("supportedDeviceTypes") or d["devicetypes"]}
model = wanted if wanted in types else [n for n in types if plain(n)][-1]
if model != wanted:
    print(f"{wanted} not available for iOS {rt['version']}: using {model}", file=sys.stderr)
print("UDID=" + simctl("create", "Tester", types[model]["identifier"], rt["identifier"]).strip())
print(f"DEVICE={model}, iOS {rt['version']}")
