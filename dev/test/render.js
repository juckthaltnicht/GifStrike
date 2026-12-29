/* Renders the window in one language to HTML files. node dev/test/render.js <out dir> [locale] */
'use strict';
const fs = require('fs'), path = require('path'), { client, ADDON, W, H } = require('./wow.js'), C = require('../converter-core.js'), { png } = require('../art.js');
const out = process.argv[2], locale = process.argv[3] || 'enUS', cache = {};
function img(p) {
  if (cache[p]) return cache[p];
  const file = path.join(ADDON, p.replace(/^Interface\\AddOns\\GifStrike\\/, '').replace(/\\/g, '/')), b = fs.readFileSync(file);
  let px, w, h;
  if (/\.blp$/.test(file)) ({ px, W: w, H: h } = C.decodeBlp(b));
  else {
    w = b.readUInt16LE(12); h = b.readUInt16LE(14); px = new Uint8ClampedArray(w * h * 4);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const s = 18 + ((h - 1 - y) * w + x) * 4, o = (y * w + x) * 4; px[o] = b[s + 2]; px[o + 1] = b[s + 1]; px[o + 2] = b[s]; px[o + 3] = b[s + 3]; }
  }
  return (cache[p] = 'data:image/png;base64,' + png(px, w, h).toString('base64'));
}
const w = client({ library: process.env.LIB, locale });
w.start(); w.lua('SlashCmdList.GIFSTRIKE("")'); w.now = 100.6;
const save = (n) => fs.writeFileSync(path.join(out, `${n}-${locale}.html`), `<!doctype html><meta charset=utf-8><style>body{margin:0;width:${W}px;height:${H}px;overflow:hidden;position:relative;background:linear-gradient(160deg,#4a6b57,#2c3d4f 55%,#6b5139);font-family:"Segoe UI",sans-serif}div{position:absolute}</style>${w.html(img)}`);
const lua = (c) => w.lua('local _, ns = ... ' + c);
lua('ns.UI.Open("triggers")'); w.tick(); save('triggers');
lua('ns.UI.Open("library")'); save('library');
lua('local g = ns.Groups:Create("Kill-Mix") for _, k in ipairs({"skull","bolt","crown","impact"}) do ns.Groups:Toggle(g, "gs:" .. k) end g.mode = "order" ns.Groups:Create("Boss") ns.UI.Open("groups")'); save('groups');
lua('ns.UI.Open("settings")'); save('settings');
lua('ns.UI.Open("add")'); save('add');
lua('ns.UI.Open("news")'); save('news');
lua('ns.Mover:Open(ns.db.triggers.kill)'); w.tick(); save('mover');
lua('ns.Mover:Close(false) GifStrikeWindow:Hide()');
lua('for _, k in ipairs({"kill","crit","loot","levelUp"}) do ns.Player:Play(ns.db.triggers[k]) end'); w.now += 0.6; w.tick(); save('play');
