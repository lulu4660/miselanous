// Calcul de l'ordre de passage pour les villages du jour.
// Recherche locale itérée (2-opt + déplacement de segments) sur les temps de route réels,
// avec une forte pénalité pour toute arrivée après une heure limite.
(function (g) {
  'use strict';

  // Temps de trajet entre deux points, à partir du tableau des paires (i < j).
  function matrix(n, flat) {
    const M = new Float64Array(n * n);
    let k = 0;
    for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) { M[i * n + j] = M[j * n + i] = flat[k++]; }
    return M;
  }

  // opts: {n, S (matrice des temps), svc (temps passé dans chaque village, s),
  //        lim: {point: secondes après le départ}, budget (ms)}
  function evaluate(order, o) {
    const {n, S, svc, lim} = o;
    let t = 0, prev = 0, late = 0, busy = 0;
    for (const p of order) {
      t += S[prev * n + p];
      if (lim[p] !== undefined && t > lim[p]) late += t - lim[p];
      t += svc[p]; busy += svc[p]; prev = p;
    }
    t += S[prev * n];
    return {drive: t - busy, total: t, late, cost: t + late * 100};
  }
  const cost = (r, o) => evaluate(r, o).cost;

  function nearest(ids, o, first) {
    const left = new Set(ids), out = [];
    let cur = 0;
    if (first !== undefined) { out.push(first); left.delete(first); cur = first; }
    while (left.size) {
      let best = -1, bd = Infinity;
      for (const p of left) { const d = o.S[cur * o.n + p]; if (d < bd) { bd = d; best = p; } }
      out.push(best); left.delete(best); cur = best;
    }
    return out;
  }

  function localSearch(r, o) {
    let best = cost(r, o), improved = true;
    const n = r.length;
    while (improved) {
      improved = false;
      // 2-opt : inverser un segment
      for (let i = 0; i < n - 1; i++) for (let j = i + 1; j < n; j++) {
        const c = r.slice(0, i).concat(r.slice(i, j + 1).reverse(), r.slice(j + 1));
        const v = cost(c, o);
        if (v < best - 1e-6) { r = c; best = v; improved = true; }
      }
      // Déplacer un segment de 1 à 3 villages ailleurs dans la tournée
      for (let len = 1; len <= 3; len++) for (let i = 0; i + len <= n; i++) {
        const seg = r.slice(i, i + len), rest = r.slice(0, i).concat(r.slice(i + len));
        for (let k = 0; k <= rest.length; k++) {
          if (k === i) continue;
          for (const s of [seg, seg.slice().reverse()]) {
            const c = rest.slice(0, k).concat(s, rest.slice(k));
            const v = cost(c, o);
            if (v < best - 1e-6) { r = c; best = v; improved = true; }
          }
        }
      }
    }
    return r;
  }

  function perturb(r, rnd) {
    if (r.length < 8) return r.slice();
    const n = r.length, cut = [1 + rnd() * (n - 3) | 0, 0, 0];
    cut[1] = cut[0] + 1 + (rnd() * (n - cut[0] - 2) | 0);
    cut[2] = cut[1] + 1 + (rnd() * (n - cut[1] - 1) | 0);
    const [a, b, c] = cut;
    return r.slice(0, a).concat(r.slice(b, c), r.slice(a, b), r.slice(c));
  }

  function solve(ids, o) {
    if (ids.length < 2) return ids.slice();
    let seed = 12345;
    const rnd = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
    const due = ids.filter(p => o.lim[p] !== undefined).sort((a, b) => o.lim[a] - o.lim[b]);
    const starts = [ids.slice(), nearest(ids, o)];
    if (due.length) starts.push(nearest(ids, o, due[0]));
    let best = null, bv = Infinity;
    for (const s of starts) { const r = localSearch(s, o), v = cost(r, o); if (v < bv) { best = r; bv = v; } }
    const end = Date.now() + (o.budget || 400);
    let cur = best, cv = bv;
    while (Date.now() < end) {
      const r = localSearch(perturb(cur, rnd), o), v = cost(r, o);
      if (v < cv) { cur = r; cv = v; }
      if (v < bv) { best = r; bv = v; }
    }
    return best;
  }

  g.Tournee = {matrix, evaluate, solve};
})(typeof window !== 'undefined' ? window : globalThis);
