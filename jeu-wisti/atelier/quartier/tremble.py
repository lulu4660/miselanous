"""La laisse tremble-t-elle d'une image à l'autre ?  python3 tremble.py dossier…  (rempli par essais/traverse.tscn -- dossier scène 1)"""
import glob, sys
import numpy as np

for D in sys.argv[1:]:
    A = []
    for f in sorted(glob.glob(D + "/*_*.bin"), key=lambda f: int(f.split("_")[-1][:-4])):
        d = open(f, "rb").read(4 + 80 * 12)
        n = int(np.frombuffer(d, "<u4", 1)[0])
        A.append(np.frombuffer(d, "<f4", n * 3, 4).reshape(-1, 3)[1:-1])
    A = np.array(A)
    a = np.diff(A, n=2, axis=0) * 1000
    seul = a - a[:, :1]  # sans les secousses de son corps
    t = "\n   ".join(
        f"{nom:11s} médiane {np.median(q):.2f}  95 % {np.quantile(q, .95):.1f}  99 % {np.quantile(q, .99):.1f}  pire {q.max():.0f} ; repart en arrière {np.mean((k[1:] * k[:-1]).sum(-1) < -0.02) * 100:.0f} %"
        for nom, q, k in [("sur lui", np.linalg.norm(seul[:, 2:18], axis=2), seul[:, 2:18]), ("dans l'air", np.linalg.norm(a[:, 24:-1], axis=2), a[:, 24:-1])]
    )
    print(f"{D.rstrip('/').split('/')[-1]} : {len(A)} images, secousses en mm par image²\n   {t}")
