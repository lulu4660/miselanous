"""Lance les exemples du catalogue, ou ceux nommés, avec les binaires de bureau : code de retour, durée, fichiers."""
import json, os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
binaires, sortie = map(os.path.abspath, sys.argv[1:3])
ici = os.path.dirname(os.path.abspath(__file__))
liste = json.load(open(ici + "/../app/src/main/assets/exemples.json"))
if sys.argv[3:]: liste = [e for e in liste if e["id"] in sys.argv[3:]]
def essai(e):
    out = f"{sortie}/{e['id']}"; os.makedirs(out, exist_ok=True)
    v = dict(w=320, h=180, s=1, n=1, out=out, any=" any")
    args = e["args"]
    for k, x in v.items(): args = args.replace("{%s}" % k, str(x))
    t = time.time()
    try:
        r = subprocess.run([f"{binaires}/{e['id']}", *args.split()], cwd=out, capture_output=True, text=True, timeout=900,
                           env={**os.environ, "RAYON_NUM_THREADS": "2"})
        code, err = r.returncode, r.stderr[-300:]
    except subprocess.TimeoutExpired: code, err = "DELAI", ""
    f = [os.path.join(d, x)[len(out)+1:] for d, _, xs in os.walk(out) for x in xs]
    return f"{e['id']:18} code={code} {time.time()-t:5.1f}s {len(f)} fichiers {sorted(f)[:9]} {err if code else ''}", code
with ThreadPoolExecutor(2) as p: res = list(p.map(essai, liste))
print("\n".join(r[0] for r in res)); sys.exit(any(r[1] for r in res))
