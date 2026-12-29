/* Draws every bundled animation, icon and UI texture from maths. No third-party artwork is used. */
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const C = require('./converter-core.js');
const OUT = path.join(__dirname, '..', 'GifStrike', 'Media');
const PREVIEW = process.argv[2];
fs.mkdirSync(path.join(OUT, 'gifs'), { recursive: true });
fs.mkdirSync(path.join(OUT, 'ui'), { recursive: true });

/* ---- maths ---- */
const { sin, cos, abs, min, max, hypot, PI, atan2, floor, sqrt, exp } = Math;
const cl = (v, a = 0, b = 1) => (v < a ? a : v > b ? b : v);
const mix = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = cl((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const back = (t) => { t = cl(t) - 1; return 1 + 2.7 * t * t * t + 1.7 * t * t; };
const outCubic = (t) => 1 - (1 - cl(t)) ** 3;
const rot = (x, y, a) => [x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)];
const hash = (n) => { const s = sin(n * 127.1 + 311.7) * 43758.5453; return s - floor(s); };
const box = (x, y, w, h, r = 0) => { const a = abs(x) - w + r, b = abs(y) - h + r; return hypot(max(a, 0), max(b, 0)) + min(max(a, b), 0) - r; };
const seg = (x, y, ax, ay, bx, by, r) => { const px = x - ax, py = y - ay, qx = bx - ax, qy = by - ay, h = cl((px * qx + py * qy) / (qx * qx + qy * qy)); return hypot(px - qx * h, py - qy * h) - r; };
const poly = (x, y, v) => {
  let d = 1e9, s = 1;
  for (let i = 0, j = v.length - 1; i < v.length; j = i++) {
    const ex = v[j][0] - v[i][0], ey = v[j][1] - v[i][1], wx = x - v[i][0], wy = y - v[i][1];
    const t = cl((wx * ex + wy * ey) / (ex * ex + ey * ey));
    d = min(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2);
    const a = y >= v[i][1], b = y < v[j][1], c = ex * wy > ey * wx;
    if ((a && b && c) || (!a && !b && !c)) s = -s;
  }
  return s * sqrt(d);
};
const star = (x, y, n, R, r) => { const v = []; for (let i = 0; i < n * 2; i++) { const a = (i * PI) / n - PI / 2, q = i % 2 ? r : R; v.push([cos(a) * q, sin(a) * q]); } return poly(x, y, v); };
const heart = (x, y) => { x = abs(x); y = -y + 0.55; // unit heart, tip at the bottom
  if (y + x > 1) return hypot(x - 0.25, y - 0.75) - sqrt(2) / 4;
  const a = hypot(x, y - 1), m = 0.5 * max(x + y, 0), b = hypot(x - m, y - m);
  return min(a, b) * Math.sign(x - y); };

/* ---- renderer: layers of [r,g,b] with coverage, coordinates -1..1, y down ---- */
function render(size, shade, scale = 1) {
  const px = new Uint8ClampedArray(size * size * 4), aa = 2 / size;
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
    const x = (((i + 0.5) / size) * 2 - 1) / scale, y = (((j + 0.5) / size) * 2 - 1) / scale;
    let r = 0, g = 0, b = 0, a = 0;
    const put = (c, k) => {
      k = cl(k); if (k <= 0) return;
      const na = k + a * (1 - k);
      r = (c[0] * k + r * a * (1 - k)) / na; g = (c[1] * k + g * a * (1 - k)) / na; b = (c[2] * k + b * a * (1 - k)) / na; a = na;
    };
    const fill = (c, d, k = 1) => put(c, cl(0.5 - d / (aa / scale)) * k);
    const glow = (c, d, w, k = 1) => put(c, exp(-max(d, 0) / w) * k);
    shade(x, y, { put, fill, glow });
    // Fade out before the cell border, so nothing is ever cut off.
    a *= 1 - smooth(0.93, 1, max(abs(x), abs(y)) * scale);
    const o = (j * size + i) * 4;
    px[o] = r; px[o + 1] = g; px[o + 2] = b; px[o + 3] = a * 255;
  }
  return px;
}

const Y = [255, 210, 63], O = [255, 122, 40], R = [240, 52, 72], W = [255, 255, 255], INK = [18, 20, 28], V = [168, 92, 255], B = [64, 156, 255], M = [52, 224, 168], P = [255, 92, 170];
const mixc = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const N = 25, CELL = 200;

function spark(x, y, L, cx, cy, s, k, c = W) {
  const dx = abs(x - cx) / s, dy = abs(y - cy) / s;
  if (s <= 0) return;
  L.put(c, exp(-(dx * dy * 60 + (dx * dx + dy * dy) * 2.2)) * k);
}

const ANIMS = {
  impact: ['Impact', 25, (t) => (x, y, L) => {
    const f = outCubic(t * 1.3), a = atan2(y, x), r = hypot(x, y), out = 1 - smooth(0.55, 1, t);
    const spikes = 0.32 + 0.5 * f * (0.55 + 0.45 * hash(floor(((a + PI) / (2 * PI)) * 14)));
    const tri = abs(((((a + PI) / (2 * PI)) * 14) % 1) - 0.5) * 2;
    const edge = mix(spikes, spikes * 0.42, tri);
    L.fill(mixc(O, R, t), r - edge, out);
    L.fill(Y, r - edge * 0.78, out);
    L.fill(W, r - edge * 0.5, out * (1 - smooth(0.2, 0.6, t)));
    const ring = 0.2 + 0.7 * f, w = 0.075 * (1 - t);
    L.fill(W, abs(r - ring) - w, out);
    for (let i = 0; i < 10; i++) { const q = i * 0.628 + hash(i) * 0.5, d = (0.35 + 0.5 * hash(i + 9)) * f + 0.12; L.fill(Y, hypot(x - cos(q) * d, y - sin(q) * d) - 0.035 * (1 - t), out); }
  }],
  skull: ['Skull', 20, (t) => (x, y, L) => {
    const s = back(t * 4) * (1 + 0.02 * sin(t * 40)), out = 1 - smooth(0.85, 1, t), jaw = 0.07 * abs(sin(t * PI * 5)) * smooth(0.15, 0.3, t);
    const X = (x + 0.02 * sin(t * 60) * (1 - t)) / max(s, 0.01), Yy = (y + 0.06) / max(s, 0.01);
    const head = min(hypot(X, (Yy + 0.12) * 1.08) - 0.5, box(X, Yy - 0.27, 0.3, 0.14, 0.07));
    const jw = box(X, Yy - 0.47 - jaw, 0.24, 0.1, 0.07), d = min(head, jw);
    L.glow(R, d * s, 0.09, 0.75 * out);
    L.fill(INK, d * s - 0.045, out);
    L.fill(mixc(W, [196, 204, 222], cl(Yy + 0.4)), d * s, out);
    const eye = hypot((abs(X) - 0.2) * 1.0, (Yy + 0.06) * 0.95) - 0.135;
    L.fill(INK, eye * s, out);
    const ember = hypot(abs(X) - 0.2, Yy + 0.06);
    L.glow(R, ember * s, 0.05, out * smooth(0.15, 0.35, t));
    L.fill(INK, poly(X, Yy, [[0, 0.08], [0.06, 0.2], [-0.06, 0.2]]) * s, out);
    for (const k of [-0.15, -0.05, 0.05, 0.15]) L.fill(INK, box(X - k, Yy - 0.36, 0.012, 0.07) * s, out);
  }],
  confetti: ['Confetti', 20, (t) => (x, y, L) => {
    const out = 1 - smooth(0.7, 1, t), cs = [Y, P, B, M, V, O];
    for (let i = 0; i < 46; i++) {
      const a = -PI / 2 + (hash(i) - 0.5) * 2.5, v = 0.75 + hash(i + 50) * 1.05, T = t * 1.25;
      const px = cos(a) * v * T * (1 - T * 0.25), py = 0.55 + sin(a) * v * T * 1.55 + 1.25 * T * T;
      const [u, w] = rot(x - px, y - py, hash(i + 7) * 6 + t * 9 * (hash(i + 3) - 0.5));
      if (abs(u) > 0.15 || abs(w) > 0.15) continue;
      L.fill(cs[i % 6], i % 3 ? box(u, w, 0.05, 0.028 * (0.25 + abs(cos(t * 12 + i))), 0.006) : hypot(u, w) - 0.032, out * smooth(0, 0.05, t));
    }
  }],
  ascend: ['Ascend', 20, (t) => (x, y, L) => {
    const out = 1 - smooth(0.8, 1, t), r = hypot(x, y), a = atan2(y, x) + t * 1.2;
    L.put(Y, out * smooth(0, 0.2, t) * 0.5 * smooth(0.25, 1, cos(a * 10)) * (1 - smooth(0.2, 0.9, r)));
    for (let i = 0; i < 3; i++) {
      const k = cl(t * 3.2 - i * 0.35), yy = y - mix(0.9, 0.42 - i * 0.36, back(k)), xx = abs(x);
      const d = max(abs(yy - xx * 0.72) - 0.105, xx - 0.46);
      const c = mixc(Y, O, i === 0 ? 0.75 : i === 1 ? 0.35 : 0);
      L.fill(INK, d - 0.04, out * k); L.fill(c, d, out * k);
      L.fill(W, max(abs(yy + 0.06 - xx * 0.72) - 0.02, xx - 0.44), out * k * 0.55);
    }
    for (let i = 0; i < 7; i++) { const q = (t * 1.5 + hash(i)) % 1; spark(x, y, L, (hash(i + 20) - 0.5) * 1.5, 0.8 - q * 1.6, 0.16, out * sin(q * PI)); }
  }],
  crown: ['Crown', 20, (t) => (x, y, L) => {
    const drop = back(t * 2.8), out = 1 - smooth(0.88, 1, t), Yy = y - mix(-1.1, 0.04, drop);
    const d = min(poly(x, Yy, [[-0.58, -0.3], [-0.3, 0.02], [0, -0.46], [0.3, 0.02], [0.58, -0.3], [0.47, 0.36], [-0.47, 0.36]]), min(hypot(abs(x) - 0.58, Yy + 0.33) - 0.08, hypot(x, Yy + 0.5) - 0.09));
    L.glow(Y, d, 0.1, 0.5 * out); L.fill(INK, d - 0.045, out);
    L.fill(mixc(Y, O, cl(Yy * 1.4 + 0.25)), d, out);
    L.fill(mixc(O, R, 0.3), box(x, Yy - 0.29, 0.455, 0.035), out);
    L.fill(INK, box(...rot(x, Yy - 0.1, PI / 4), 0.085, 0.085, 0.02), out); L.fill(R, box(...rot(x, Yy - 0.1, PI / 4), 0.06, 0.06, 0.015), out);
    for (const k of [-0.29, 0.29]) L.fill(B, hypot(x - k, Yy - 0.14) - 0.05, out);
    const sh = x + Yy * 0.5 - mix(-1.3, 1.3, cl((t - 0.38) * 2.6)); if (d < 0) L.fill(W, abs(sh) - 0.07, 0.65 * out);
    for (let i = 0; i < 5; i++) spark(x, y, L, [-0.7, 0.72, 0.05, -0.4, 0.5][i], [-0.5, -0.45, -0.75, 0.6, 0.62][i], 0.24, out * max(0, sin((t * 3 - i * 0.4) * PI)) * smooth(0.3, 0.4, t));
  }],
  heartbreak: ['Heartbreak', 20, (t) => (x, y, L) => {
    const s = 0.98 * back(t * 4), split = smooth(0.35, 0.95, t), out = 1 - smooth(0.82, 1, t), zig = (q) => 0.07 * (abs(((q * 4 + 20) % 2) - 1) * 2 - 1);
    for (const side of [-1, 1]) {
      const [X, Q] = rot(x - side * 0.26 * split, y - 0.32 * split * split - 0.02, -side * 0.38 * split);
      const d = heart(X / max(s, 0.01), Q / max(s, 0.01)) * s, cut = -side * (X - zig(Q)), crack = max(d, t > 0.22 ? cut + 0.012 : t <= 0.22 ? cut : 0);
      L.fill(INK, crack - 0.045, out); L.fill(mixc(P, R, cl(Q + 0.55)), crack, out);
      if (side < 0) L.fill(W, max(hypot((X + 0.3) * 1.25, Q + 0.26) - 0.095, crack), 0.75 * out);
    }
  }],
  loot: ['Epic loot', 20, (t) => (x, y, L) => {
    const s = back(t * 3.2), out = 1 - smooth(0.86, 1, t), r = hypot(x, y), a = atan2(y, x) - t * 1.5;
    L.put(V, out * s * 0.6 * smooth(0.1, 1, cos(a * 8)) * (1 - smooth(0.25, 0.92, r)));
    const X = x / max(s, 0.01), Q = (y - 0.03 * sin(t * PI * 4)) / max(s, 0.01), o = [[-0.34, -0.38], [0.34, -0.38], [0.56, -0.1], [0, 0.55], [-0.56, -0.1]], d = poly(X, Q, o) * s;
    L.glow(V, d, 0.09, 0.8 * out); L.fill(INK, d - 0.045, out); L.fill(V, d, out);
    L.fill([206, 160, 255], poly(X, Q, [[-0.34, -0.38], [-0.2, -0.1], [-0.56, -0.1]]) * s, out);
    L.fill([224, 190, 255], poly(X, Q, [[-0.34, -0.38], [0.34, -0.38], [0.2, -0.1], [-0.2, -0.1]]) * s, out);
    L.fill([140, 62, 232], poly(X, Q, [[0.34, -0.38], [0.56, -0.1], [0.2, -0.1]]) * s, out);
    L.fill([190, 130, 255], poly(X, Q, [[-0.2, -0.1], [0.2, -0.1], [0, 0.55]]) * s, out);
    L.fill([116, 44, 204], poly(X, Q, [[0.2, -0.1], [0.56, -0.1], [0, 0.55]]) * s, out);
    for (let i = 0; i < 5; i++) spark(x, y, L, cos(i * 1.257 + 0.4) * 0.66, sin(i * 1.257 + 0.4) * 0.62, 0.26, out * max(0, sin((t * 2.5 + i * 0.37) * PI)));
  }],
  shield: ['Shield', 25, (t) => (x, y, L) => {
    const s = back(t * 4), out = 1 - smooth(0.75, 1, t), X = x / max(s, 0.01), Q = y / max(s, 0.01), hw = 0.5 * sqrt(cl(1 - max(0, Q + 0.05) / 0.68));
    const d = max(max((abs(X) - hw) * 0.8, -Q - 0.5 - 0.07 * cos(X * 6)), Q - 0.63) * s, r = hypot(x, y);
    L.fill(B, abs(r - 0.3 - 0.6 * outCubic(t * 1.4)) - 0.045 * (1 - t), out * smooth(0.02, 0.1, t));
    L.glow(B, d, 0.08, 0.7 * out); L.fill(INK, d - 0.04, out); L.fill([214, 230, 255], d, out);
    L.fill(X < 0 ? B : [38, 116, 222], d + 0.075, out);
    L.fill(W, star(X, Q + 0.04, 5, 0.25, 0.11) * s, out);
    const sh = x + y * 0.6 - mix(-1.2, 1.3, cl((t - 0.2) * 2)); if (d < 0) L.fill(W, abs(sh) - 0.08, 0.6 * out);
  }],
  bolt: ['Thunderbolt', 25, (t) => (x, y, L) => {
    const k = cl(t * 6), fl = t < 0.5 ? 0.75 + 0.25 * sin(t * 90) : 1, out = (1 - smooth(0.6, 1, t)) * fl, Q = y - mix(-0.7, 0, outCubic(k));
    const d = poly(x, Q, [[0.18, -0.82], [-0.4, 0.1], [-0.06, 0.1], [-0.2, 0.82], [0.42, -0.2], [0.07, -0.2], [0.34, -0.82]]);
    L.glow(B, d, 0.13, 0.8 * out * k); L.fill(INK, d - 0.04, out * k); L.fill(mixc(W, Y, cl(0.35 + abs(Q))), d, out * k);
    for (let i = 0; i < 6; i++) { const a = i * 1.047 + 0.5, q = 0.35 + 0.42 * outCubic(t * 1.6), m = [cos(a) * q, sin(a) * q], n = [cos(a + 0.12) * (q + 0.1), sin(a + 0.12) * (q + 0.1)], e = [cos(a - 0.03) * (q + 0.17), sin(a - 0.03) * (q + 0.17)]; L.fill(Y, min(seg(x, y, ...m, ...n, 0.014), seg(x, y, ...n, ...e, 0.012)), out * smooth(0.12, 0.2, t)); }
  }],
  alert: ['Alert', 20, (t) => (x, y, L) => {
    const s = back(t * 4) * (1 + 0.06 * sin(t * PI * 6)), out = 1 - smooth(0.88, 1, t), r = hypot(x, y) / max(s, 0.01);
    for (const o of [0, 0.5]) { const q = (t * 2 + o) % 1; L.fill(R, abs(hypot(x, y) - mix(0.5, 0.92, q)) - 0.022, out * (1 - q)); }
    L.fill(INK, (r - 0.59) * s, out); L.fill(W, (r - 0.55) * s, out); L.fill(mixc([255, 84, 84], R, cl(y + 0.5)), (r - 0.48) * s, out);
    const X = x / max(s, 0.01), Q = y / max(s, 0.01);
    L.fill(W, min(poly(X, Q, [[-0.085, -0.3], [0.085, -0.3], [0.05, 0.09], [-0.05, 0.09]]) - 0.02, hypot(X, Q - 0.24) - 0.075) * s, out);
  }],
};

/* ---- icons: white shapes, tinted in game ---- */
const ring = (d, w) => abs(d) - w;
const ICONS = {
  play: (x, y) => poly(x, y, [[-0.42, -0.62], [0.64, 0], [-0.42, 0.62]]) - 0.08,
  close: (x, y) => { const [u, v] = rot(x, y, PI / 4); return min(box(u, v, 0.72, 0.085, 0.08), box(u, v, 0.085, 0.72, 0.08)); },
  check: (x, y) => min(seg(x, y, -0.55, 0.05, -0.15, 0.45, 0.1), seg(x, y, -0.15, 0.45, 0.6, -0.42, 0.1)),
  plus: (x, y) => min(box(x, y, 0.62, 0.09, 0.08), box(x, y, 0.09, 0.62, 0.08)),
  chevron: (x, y) => min(seg(x, y, -0.5, -0.22, 0, 0.28, 0.09), seg(x, y, 0, 0.28, 0.5, -0.22, 0.09)),
  trash: (x, y) => min(min(box(x, y + 0.5, 0.6, 0.07, 0.06), box(x, y + 0.66, 0.2, 0.09, 0.05)), max(box(x, y - 0.18, 0.46, 0.55, 0.12), -min(box(abs(x) - 0.17, y - 0.18, 0.05, 0.32, 0.04), 9))),
  move: (x, y) => { const a = abs(x), b = abs(y); return min(min(box(x, y, 0.6, 0.065), box(x, y, 0.065, 0.6)), min(max(a * 1 - 0.24 + (b - 0.55) * 0.9, 0.5 - b), max(b - 0.24 + (a - 0.55) * 0.9, 0.5 - a)) * 0.75); },
  bolt: (x, y) => poly(x, y, [[0.16, -0.86], [-0.5, 0.14], [-0.06, 0.14], [-0.2, 0.86], [0.5, -0.2], [0.06, -0.2]]) - 0.03,
  grid: (x, y) => box(abs(x) - 0.4, abs(y) - 0.4, 0.29, 0.29, 0.1),
  layers: (x, y) => { const q = (o) => (abs(x) * 0.5 + abs(y - o) - 0.36) * 0.85; return min(q(-0.3), min(max(q(0.06), -(q(-0.3) - 0.13)), max(q(0.42), -(q(0.06) - 0.13)))); },
  gear: (x, y) => { const r = hypot(x, y), a = ((atan2(y, x) + PI) / (2 * PI)) * 8, k = abs((a % 1) - 0.5); return max(r - mix(0.8, 0.56, smooth(0.22, 0.34, k)), 0.25 - r); },
  star: (x, y) => poly(x, y, Array.from({ length: 10 }, (_, i) => { const r = i % 2 ? 0.38 : 0.82, a = (i * PI) / 5; return [Math.sin(a) * r, 0.06 - Math.cos(a) * r]; })) - 0.04,
  search: (x, y) => min(ring(hypot(x + 0.14, y + 0.14) - 0.46, 0.085), seg(x, y, 0.24, 0.24, 0.66, 0.66, 0.1)),
  note: (x, y) => min(min(hypot((x + 0.36) * 0.85, y - 0.5) - 0.2, hypot((x - 0.38) * 0.85, y - 0.36) - 0.2), min(min(box(x + 0.17, y + 0.05, 0.055, 0.55), box(x - 0.57, y + 0.17, 0.055, 0.53)), poly(x, y, [[-0.22, -0.62], [0.62, -0.76], [0.62, -0.5], [-0.22, -0.36]]))),
};
function mask(size, d, k = 1) { return render(size, (x, y, L) => L.fill(W, d(x, y), k)); }
function plain(size, f) { // no border fade
  const px = new Uint8ClampedArray(size * size * 4).fill(255);
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) px[(j * size + i) * 4 + 3] = 255 * cl(f(i + 0.5, j + 0.5));
  return px;
}
const ui = {};
const rr = (r, S) => (i, j) => box(i - S / 2, j - S / 2, S / 2, S / 2, r);
// Drawn 1:1 in game with nine-slice margins, so the corner radius here is the radius on screen.
ui.round = plain(32, (i, j) => 0.5 - rr(8, 32)(i, j));
ui.border = plain(32, (i, j) => 0.5 - max(rr(8, 32)(i, j), -rr(8, 32)(i, j) - 1.2));
ui.circle = plain(64, (i, j) => 0.5 - (hypot(i - 32, j - 32) - 31));
ui.shadow = plain(64, (i, j) => { const d = box(i - 32, j - 32, 8, 8, 6); return 0.55 * (1 - smooth(0, 24, d)) ** 2; });
for (const k in ICONS) ui['icon-' + k] = mask(64, (x, y) => ICONS[k](x, y));
const logo = (size) => render(size, (x, y, L) => {
  const d = box(x, y, 0.88, 0.88, 0.3);
  L.fill(mixc([34, 38, 50], [16, 18, 25], (y + 1) / 2), d);
  L.fill(Y, ring(d + 0.05, 0.03));
  for (const k of [-0.62, 0.62]) for (const q of [-0.45, -0.15, 0.15, 0.45]) L.fill([88, 96, 118], box(x - k, y - q, 0.07, 0.075, 0.025));
  const b = ICONS.bolt(x / 0.62, y / 0.62) * 0.62;
  L.glow(O, b, 0.09, 0.6); L.fill(mixc(Y, O, cl((y + 0.4) * 0.8)), b);
});

function png(px, w, h) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) Buffer.from(px.buffer, px.byteOffset + y * w * 4, w * 4).copy(raw, y * (w * 4 + 1) + 1);
  const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(b.length + 8); o.writeUInt32BE(d.length, 0); b.copy(o, 4); o.writeUInt32BE(C.crc32(b), b.length + 4); return o; };
  const hd = Buffer.alloc(13); hd.writeUInt32BE(w, 0); hd.writeUInt32BE(h, 4); hd[8] = 8; hd[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', hd), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
module.exports = { png };
if (require.main !== module) return;

for (const k in ui) { const S = Math.sqrt(ui[k].length / 4); fs.writeFileSync(path.join(OUT, 'ui', k + '.tga'), C.encodeTga(ui[k], S, S)); }
fs.writeFileSync(path.join(OUT, 'logo.tga'), C.encodeTga(logo(128), 128, 128));
fs.writeFileSync(path.join(__dirname, 'logo-400.png'), png(logo(400), 400, 400));

let lua = '-- Generated by dev/art.js. All bundled animations are original work.\nlocal _, ns = ...\n\nns.BuiltinGifs = {\n';
const names = Object.keys(ANIMS), T = 100, sheet = new Uint8ClampedArray(T * 8 * T * names.length * 4);
names.forEach((id, row) => {
  const [name, fps, make] = ANIMS[id], frames = [];
  for (let i = 0; i < N; i++) frames.push(render(CELL, make(i / (N - 1))));
  const pl = C.plan(CELL, CELL, new Array(N).fill(1000 / fps), { side: CELL, sheet: 1024, fps });
  const s = C.buildSheet(frames, CELL, CELL, pl), blp = C.encodeBlp(s.px, pl.W, pl.H, s.opaque);
  fs.writeFileSync(path.join(OUT, 'gifs', id + '.blp'), blp);
  lua += `\t{ id = "${id}", name = "${name}", file = "${id}.blp", w = ${pl.cw}, h = ${pl.ch}, sw = ${pl.W}, sh = ${pl.H}, cols = ${pl.cols}, n = ${N}, d = ${1000 / fps} },\n`;
  const dec = C.decodeBlp(blp);
  for (let c = 0; c < 8; c++) {
    const f = 1 + c * 3, cx = (f % pl.cols) * pl.cw, cy = floor(f / pl.cols) * pl.ch;
    for (let y = 0; y < T; y++) for (let x = 0; x < T; x++) {
      const q = ((cy + y * 2) * pl.W + cx + x * 2) * 4, o = ((row * T + y) * T * 8 + c * T + x) * 4, a = dec.px[q + 3] / 255;
      for (let k = 0; k < 3; k++) sheet[o + k] = dec.px[q + k] * a + 58 * (1 - a);
      sheet[o + 3] = 255;
    }
  }
});
lua += '}\n';
fs.writeFileSync(path.join(OUT, 'Builtin.lua'), lua);
if (PREVIEW) {
  fs.writeFileSync(path.join(PREVIEW, 'anims.png'), png(sheet, T * 8, T * names.length));
  const ks = Object.keys(ui).filter((k) => ui[k].length === 16384), px = new Uint8ClampedArray(64 * ks.length * 64 * 4);
  ks.forEach((k, n) => { for (let y = 0; y < 64; y++) for (let x = 0; x < 64; x++) { const o = (y * 64 * ks.length + n * 64 + x) * 4, a = ui[k][(y * 64 + x) * 4 + 3]; px[o] = px[o + 1] = px[o + 2] = 20 + a * 0.9; px[o + 3] = 255; } });
  fs.writeFileSync(path.join(PREVIEW, 'icons.png'), png(px, 64 * ks.length, 64));
}
