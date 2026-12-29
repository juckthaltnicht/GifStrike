/* A stand-in for the WoW client: frames, anchors, events, secret values, and a renderer to HTML. */
'use strict';
const fs = require('fs'), path = require('path');
const Lua = require('./lua.js');
const { R, Table, Secret } = Lua;
const ADDON = path.join(__dirname, '..', '..', 'GifStrike');
const utf8 = (s) => Buffer.from(s, 'latin1').toString('utf8'), bytes = (s) => Buffer.from(s, 'utf8').toString('latin1');
const STRATA = ['BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP'];
const LAYERS = ['BACKGROUND', 'BORDER', 'ARTWORK', 'OVERLAY'];
const W = 1366, H = 768;

function client(opts = {}) {
  const G = Lua.create(), log = [], used = new Set(), methodsUsed = new Set();
  const w = { G, log, used, methodsUsed, now: 100, frames: [], sounds: [], timers: [], cursor: [0, 0], inGroup: false, instance: [false, 'none'], units: { player: 'Player-1-AAAA', pet: 'Pet-1' }, dead: false, canAttack: true, spells: { 133: 'Fireball', 116: bytes('Frostblitz') }, missing: new Set(), textures: 0 };
  const F = new Table(), meta = new Table(); // one method table for everything
  meta.set('__index', (o, k) => { const v = F.get(k); if (v && typeof k === 'string') methodsUsed.add(k); return [v]; });
  const def = (o) => { for (const k in o) F.set(k, o[k]); };
  const bad = (m) => { throw new Lua.LuaError(m); };
  const isnum = (v, n) => { if (typeof v !== 'number' || v !== v) bad(`bad argument to '${n}' (number expected, got ${v === undefined ? 'nil' : typeof v})`); return v; };
  const POINTS = new Set(['TOP', 'BOTTOM', 'LEFT', 'RIGHT', 'CENTER', 'TOPLEFT', 'TOPRIGHT', 'BOTTOMLEFT', 'BOTTOMRIGHT']);

  function region(kind, parent) {
    const t = new Table(); t.mt = meta;
    Object.assign(t, { kind, parent, shown: true, alpha: 1, pts: new Map(), w: 0, h: 0, scripts: {}, kids: [], regions: [], color: [1, 1, 1, 1], tc: [0, 1, 0, 1], events: new Set() });
    if (parent) (kind === 'Texture' || kind === 'FontString' ? parent.regions : parent.kids).push(t);
    if (kind !== 'Texture' && kind !== 'FontString') { t.strata = parent ? null : 'MEDIUM'; t.level = parent && parent.level !== undefined ? parent.level + 1 : 0; w.frames.push(t); }
    if (kind === 'FontString') { t.text = ''; t.font = null; t.just = 'CENTER'; t.wrap = true; }
    if (kind === 'EditBox') { t.text = ''; }
    if (kind === 'Slider') { t.min = 0; t.max = 0; t.val = 0; t.orient = 'VERTICAL'; }
    return t;
  }
  const visible = (f) => { for (; f; f = f.parent) if (!f.shown) return false; return true; };
  const run = (f, s, ...a) => { for (const h of f.scripts[s] || []) R.call(h, [f, ...a], s); };
  const cascade = (f, s) => { run(f, s); for (const k of f.kids) if (k.shown) cascade(k, s); };
  const setShown = (f, v) => { if (f.shown === v) return; const pv = !f.parent || visible(f.parent); if (v) { f.shown = true; if (pv && f.kids) cascade(f, 'OnShow'); } else { f.shown = false; if (pv && f.kids) cascade(f, 'OnHide'); } };

  // Layout: solve left/right/top/bottom from the anchors.
  function rect(f) {
    if (f === UIParent) return { l: 0, r: W, b: 0, t: H };
    if (w.cache && w.cache.has(f)) { const c = w.cache.get(f); if (c === 0) bad('anchor cycle'); return c; }
    if (w.cache) w.cache.set(f, 0);
    let l, r, t, b, cx, cy;
    for (const [p, rel, rp, x, y] of f.pts.values()) {
      const q = rect(rel); if (!q) { if (w.cache) w.cache.set(f, null); return null; } const X = /LEFT/.test(rp) ? q.l : /RIGHT/.test(rp) ? q.r : (q.l + q.r) / 2, Yy = /TOP/.test(rp) ? q.t : /BOTTOM/.test(rp) ? q.b : (q.t + q.b) / 2;
      if (/LEFT/.test(p)) l = X + x; else if (/RIGHT/.test(p)) r = X + x; else cx = X + x;
      if (/TOP/.test(p)) t = Yy + y; else if (/BOTTOM/.test(p)) b = Yy + y; else cy = Yy + y;
    }
    const ys = [...f.pts.values()].filter((q) => /^(LEFT|RIGHT|CENTER)$/.test(q[0])).map((q) => { const z = rect(q[1]); return z && (/TOP/.test(q[2]) ? z.t : /BOTTOM/.test(q[2]) ? z.b : (z.t + z.b) / 2) + q[4]; });
    if (ys.length && (t !== undefined || b !== undefined || Math.max(...ys) - Math.min(...ys) > 0.6)) bad(`conflicting vertical anchors: ${f.kind} "${f.text || ''}" ${[...f.pts.keys()]}`);
    let fw = f.w, fh = f.h;
    if (f.kind === 'FontString') { const avail = fw || (l !== undefined && r !== undefined ? r - l : 0); const m = measure(f, avail); if (!fw) fw = avail || m.w; if (!fh) fh = m.h; }
    if (l === undefined && r === undefined) { if (cx === undefined) { if (w.cache) w.cache.set(f, null); return null; } l = cx - fw / 2; r = cx + fw / 2; } else if (l === undefined) l = cx !== undefined ? 2 * cx - r : r - fw; else if (r === undefined) r = cx !== undefined ? 2 * cx - l : l + fw;
    if (t === undefined && b === undefined) { t = cy + fh / 2; b = cy - fh / 2; } else if (t === undefined) t = b + fh; else if (b === undefined) b = t - fh;
    const sc = f.parent && f.parent.scrollChild === f ? f.parent.scroll || 0 : 0;
    const o = { l, r, t: t + sc, b: b + sc }; if (w.cache) w.cache.set(f, o); return o;
  }
  const withRects = (fn) => { w.cache = new Map(); try { return fn(); } finally { w.cache = null; } };
  w.rect = (f) => withRects(() => rect(f));
  const strip = (s) => utf8(s).replace(/\|c[0-9a-fA-F]{8}|\|r/g, '');
  const charW = (c, s) => (c.codePointAt(0) > 0x2e80 ? s : /[MWmw@%]/.test(c) ? s * 0.82 : /[ilI.,:;'|!]/.test(c) ? s * 0.28 : /[A-ZА-Я]/.test(c) ? s * 0.66 : s * 0.53) * (+process.env.WIDE || 1);
  function measure(f, avail) {
    const s = f.font ? f.font[1] : 12, lines = []; const width = (x) => [...x].reduce((a, c) => a + charW(c, s), 0);
    for (const para of strip(f.text).split('\n')) {
      if (!avail || !f.wrap) { lines.push(width(para)); continue; }
      let cur = 0; for (const word of para.match(/[\u2e80-\uffff]|[^\s\u2e80-\uffff]+\s*/g) || ['']) { const n = width(word), nt = width(word.trimEnd()); if (cur && cur + nt > avail) { lines.push(cur); cur = 0; } cur += n; } lines.push(cur);
    }
    f.lines = lines.length; f.need = Math.max(...lines); const n = Math.min(lines.length, f.maxLines || 99); f.cut = lines.length > n;
    return { w: Math.max(...lines), h: n * s * 1.2 };
  }

  const need = (a, n, name) => { if (a.length < n) bad(`${name}: too few arguments`); };
  def({
    CreateTexture(f, n, layer, tpl, sub) { const t = region('Texture', f); t.layer = layer || 'ARTWORK'; if (!LAYERS.includes(t.layer)) bad('bad layer ' + layer); t.sub = sub || 0; if (t.sub < -8 || t.sub > 7) bad('bad sublevel'); return [t]; },
    CreateFontString(f, n, layer) { const t = region('FontString', f); t.layer = layer || 'ARTWORK'; t.sub = 0; return [t]; },
    SetPoint(f, p, a, b, c, d) {
      if (!POINTS.has(p)) bad(`SetPoint: invalid point ${p}`); let rel = f.parent, rp = p, x = 0, y = 0;
      if (a instanceof Table) { rel = a; if (typeof b === 'string') { rp = b; x = c || 0; y = d || 0; } else { x = b || 0; y = c || 0; } } else if (a !== undefined) { x = isnum(a, 'SetPoint'); y = isnum(b, 'SetPoint'); }
      if (!POINTS.has(rp)) bad('SetPoint: invalid relative point'); if (rel === f) bad('cannot anchor to itself'); f.pts.set(p, [p, rel, rp, isnum(x, 'SetPoint'), isnum(y, 'SetPoint')]);
      return [];
    },
    SetAllPoints(f, rel) { rel = rel || f.parent; f.pts.clear(); f.pts.set('TOPLEFT', ['TOPLEFT', rel, 'TOPLEFT', 0, 0]); f.pts.set('BOTTOMRIGHT', ['BOTTOMRIGHT', rel, 'BOTTOMRIGHT', 0, 0]); },
    ClearAllPoints(f) { f.pts.clear(); },
    SetSize(f, a, b) { f.w = isnum(a, 'SetSize'); f.h = isnum(b, 'SetSize'); }, SetWidth(f, a) { f.w = isnum(a, 'SetWidth'); }, SetHeight(f, a) { f.h = isnum(a, 'SetHeight'); },
    GetWidth: (f) => { if (f.w) return [f.w]; const r = w.rect(f); return [r ? r.r - r.l : 0]; }, GetHeight: (f) => { if (f.h) return [f.h]; const r = w.rect(f); return [r ? r.t - r.b : 0]; },
    GetCenter: (f) => { const r = w.rect(f); return [(r.l + r.r) / 2, (r.t + r.b) / 2]; }, GetEffectiveScale: () => [1],
    Show(f) { setShown(f, true); }, Hide(f) { setShown(f, false); }, SetShown(f, v) { setShown(f, v !== undefined && v !== false); }, IsShown: (f) => [f.shown], IsVisible: (f) => [visible(f)],
    SetAlpha(f, a) { f.alpha = isnum(a, 'SetAlpha'); if (a < 0 || a > 1.0001) bad('SetAlpha out of range ' + a); },
    SetScript(f, s, h) { if (h !== undefined && typeof h !== 'function') bad('SetScript: bad handler for ' + s); f.scripts[s] = h ? [h] : []; }, HookScript(f, s, h) { (f.scripts[s] = f.scripts[s] || []).push(h); },
    SetFrameStrata(f, s) { if (!STRATA.includes(s)) bad('bad strata ' + s); f.strata = s; }, SetFrameLevel(f, l) { const d = l - f.level; const go = (x) => { x.level += d; x.kids.forEach(go); }; go(f); }, GetFrameLevel: (f) => [f.level],
    EnableMouse(f, v) { f.mouse = !!v; }, EnableMouseWheel() {}, SetMovable() {}, SetClampedToScreen() {}, SetToplevel() {}, StartMoving() {}, StopMovingOrSizing() {}, RegisterForDrag() {}, RegisterForClicks() {},
    RegisterEvent(f, e) { if (typeof e !== 'string' || !w.validEvents(e)) bad(`Attempt to register unknown event "${e}"`); f.events.add(e); return [true]; },
    RegisterUnitEvent(f, e, ...u) { if (!w.validEvents(e)) bad('unknown event ' + e); if (!u.length || u.some((x) => typeof x !== 'string')) bad('RegisterUnitEvent: bad unit'); f.events.add(e); (f.unitEvents = f.unitEvents || {})[e] = u; return [true]; },
    UnregisterEvent(f, e) { f.events.delete(e); },
    SetTexture(f, p) { if (p !== undefined && typeof p !== 'string' && typeof p !== 'number') bad('SetTexture: bad argument'); f.tex = p; f.solid = false; if (p === undefined) return [true]; const file = p.replace(/^Interface\\AddOns\\GifStrike\\/, '').replace(/\\/g, '/'); if (/^Interface/.test(file)) return [!w.missing.has(p)]; if (!fs.existsSync(path.join(ADDON, file))) bad('missing texture file ' + p); return [true]; },
    SetColorTexture(f, r, g, b, a = 1) { [r, g, b].forEach((v) => isnum(v, 'SetColorTexture')); f.solid = true; f.color = [r, g, b, a]; }, SetVertexColor(f, r, g, b, a = 1) { [r, g, b].forEach((v) => isnum(v, 'SetVertexColor')); f.color = [r, g, b, a]; },
    SetTexCoord(f, l, r, t, b) { [l, r, t, b].forEach((v) => { if (isnum(v, 'SetTexCoord') < 0 || v > 1) bad('texcoord out of range ' + v); }); f.tc = [l, r, t, b]; }, SetBlendMode(f, m) { f.blend = m; }, SetTextureSliceMargins(f, ...m) { need(m, 4, 'SetTextureSliceMargins'); f.slice = m[0]; },
    SetFontObject(f) { f.font = ['Fonts\\FRIZQT__.TTF', 12]; }, GetFont: (f) => (f.font ? [...f.font, ''] : [undefined]), SetFont(f, p, s, fl) { if (!p || typeof fl !== 'string') bad('SetFont: bad arguments'); f.font = [p, isnum(s, 'SetFont')]; return [true]; },
    SetText(f, t) { if (f === GameTooltip) { f.lines_ = [t]; return; } if (f.kind === 'FontString' && !f.font) bad('SetText(): Font not set'); if (t !== undefined && typeof t !== 'string' && typeof t !== 'number') bad('SetText: bad argument'); t = t === undefined ? '' : Lua.tostr(t); const ch = f.text !== t; f.text = t; if (f.kind === 'EditBox' && ch) run(f, 'OnTextChanged', false); },
    GetText: (f) => [f.text], SetTextColor(f, r, g, b, a = 1) { f.color = [r, g, b, a]; }, SetJustifyH(f, j) { f.just = j; }, SetShadowOffset() {}, SetWordWrap(f, v) { f.wrap = v; }, SetMaxLines(f, n) { f.maxLines = n; }, GetStringWidth: (f) => [measure(f, 0).w], GetUnboundedStringWidth: (f) => [measure(f, 0).w], GetStringHeight: (f) => [measure(f, f.wrap ? f.w || 0 : 0).h],
    SetAutoFocus() {}, SetTextInsets(f, l) { f.inset = l; }, SetMaxLetters() {}, SetCursorPosition() {}, HighlightText() {}, HasFocus: (f) => [w.focus === f],
    SetFocus(f) { if (w.focus === f) return; if (w.focus) { const o = w.focus; w.focus = null; run(o, 'OnEditFocusLost'); } w.focus = f; run(f, 'OnEditFocusGained'); },
    ClearFocus(f) { if (w.focus === f) { w.focus = null; run(f, 'OnEditFocusLost'); } },
    SetOrientation(f, o) { f.orient = o; }, SetMinMaxValues(f, a, b) { f.min = isnum(a, 'SetMinMaxValues'); f.max = isnum(b, 'SetMinMaxValues'); if (f.val < a) w.slide(f, a, false); if (f.val > b) w.slide(f, b, false); }, SetValueStep(f, s) { f.step = s; }, SetObeyStepOnDrag() {}, SetValue(f, v) { w.slide(f, isnum(v, 'SetValue'), false); }, GetValue: (f) => [f.val],
    SetThumbTexture(f, t) { f.thumb = t; w.place(f); }, SetScrollChild(f, c) { f.scrollChild = c; if (!c.pts.size) c.pts.set('TOPLEFT', ['TOPLEFT', f, 'TOPLEFT', 0, 0]); }, SetVerticalScroll(f, v) { f.scroll = isnum(v, 'SetVerticalScroll'); },
    SetOwner(f, o) { if (!(o instanceof Table)) bad('SetOwner: bad owner'); f.owner = o; }, AddLine(f, t) { f.lines_.push(t); },
  });
  w.place = (f) => { if (!f.thumb) return; const p = f.max > f.min ? (f.val - f.min) / (f.max - f.min) : 0, r = w.rect(f); if (!r) return; f.thumb.pts.clear(); if (f.orient === 'HORIZONTAL') f.thumb.pts.set('CENTER', ['CENTER', f, 'LEFT', f.thumb.w / 2 + p * (r.r - r.l - f.thumb.w), 0]); else f.thumb.pts.set('CENTER', ['CENTER', f, 'TOP', 0, -(f.thumb.h / 2 + p * (r.t - r.b - f.thumb.h))]); };
  w.slide = (f, v, user) => { v = Math.max(f.min, Math.min(f.max, v)); const ch = v !== f.val; f.val = v; w.place(f); if (ch) run(f, 'OnValueChanged', v, user); };
  w.validEvents = opts.validEvents || (() => true);

  const UIParent = region('Frame'); UIParent.w = W; UIParent.h = H;
  const Minimap = region('Frame', UIParent); Minimap.w = Minimap.h = 140; Minimap.pts.set('TOPRIGHT', ['TOPRIGHT', UIParent, 'TOPRIGHT', -20, -20]);
  const GameTooltip = region('Frame', UIParent); GameTooltip.shown = false; GameTooltip.lines_ = [];
  const g = (o) => { for (const k in o) G.set(k, o[k]); }, T = (o) => { const t = new Table(); for (const k in o) t.set(/^\d+$/.test(k) ? +k : k, o[k]); return t; };
  g({
    UIParent, Minimap, GameTooltip, GameFontNormal: region('Font'), STANDARD_TEXT_FONT: 'Fonts\\FRIZQT__.TTF', UISpecialFrames: T({}), SlashCmdList: T({}),
    CreateFrame(kind, name, parent) { if (!['Frame', 'Button', 'EditBox', 'Slider', 'ScrollFrame'].includes(kind)) bad('unknown frame type ' + kind); const f = region(kind, parent); if (name) G.set(name, f); return [f]; },
    GetLocale: () => [opts.locale || 'enUS'], GetTime: () => [w.now], GetCursorPosition: () => w.cursor, IsInGroup: () => [w.inGroup], IsInInstance: () => w.instance,
    UnitGUID: (u) => [w.units[u]], UnitIsDeadOrGhost: () => [w.dead], InCombatLockdown: () => [!!w.combat], UnitCanAttack: () => [w.canAttack],
    PlaySound(id, ch) { if (typeof id !== 'number') bad('PlaySound: bad id'); w.sounds.push([id, ch]); }, PlaySoundFile(f, ch) { w.sounds.push([f, ch]); },
    SOUNDKIT: T({ IG_MAINMENU_OPTION_CHECKBOX_ON: 856, UI_70_ARTIFACT_FORGE_TRAIT_FIRST_TRAIT: 54126, READY_CHECK: 8960, RAID_WARNING: 8959, LOOT_WINDOW_COIN_SOUND: 120, IG_QUEST_LIST_COMPLETE: 878, ALARM_CLOCK_WARNING_3: 12889, UI_EPICLOOT_TOAST: 31578, AUCTION_WINDOW_OPEN: 5274 }),
    C_AddOns: T({ GetAddOnMetadata: (a, k) => [k === 'Version' ? fs.readFileSync(path.join(ADDON, 'GifStrike.toc'), 'utf8').match(/^## Version: (\S+)/m)[1] : undefined] }), C_EventUtils: T({ IsEventValid: (e) => [w.validEvents(e)] }), C_Timer: T({ After: (s, f) => { w.timers.push([w.now + s, f]); } }),
    C_Spell: T({ GetSpellName: (id) => [w.spells[id]] }), C_Item: T({ GetItemQualityByID: (l) => { const m = /item:(\d+)/.exec(l); return [m ? +m[1] % 10 : undefined]; } }),
    ITEM_QUALITY_COLORS: T({ 2: T({ hex: '|cff1eff00' }), 3: T({ hex: '|cff0070dd' }), 4: T({ hex: '|cffa335ee' }), 5: T({ hex: '|cffff8000' }) }), ITEM_QUALITY2_DESC: 'Uncommon', ITEM_QUALITY3_DESC: 'Rare', ITEM_QUALITY4_DESC: 'Epic', ITEM_QUALITY5_DESC: 'Legendary',
    LOOT_ITEM_SELF: 'You receive loot: %s.', LOOT_ITEM_SELF_MULTIPLE: 'You receive loot: %sx%d.', LOOT_ITEM_PUSHED_SELF: 'You receive item: %s.', LOOT_ITEM_PUSHED_SELF_MULTIPLE: 'You receive item: %sx%d.',
    print: (...a) => { log.push(a.map(Lua.tostr).join(' ')); },
  });
  Object.assign(w, opts.globals ? (g(opts.globals), {}) : {});
  const ns = new Table(); w.ns = ns; w.T = T;
  const get = (o, ...ks) => ks.reduce((a, k) => a.get(k), o); w.get = (...ks) => get(ns, ...ks);
  w.lua = (code, name = 'test') => Lua.load(code, name, G)('GifStrike', ns);
  if (opts.saved) w.lua('GifStrikeDB = ' + opts.saved);
  if (opts.library) w.lua(opts.library, 'Library.lua');
  const toc = fs.readFileSync(path.join(ADDON, 'GifStrike.toc'), 'utf8');
  for (const f of toc.split('\n').map((s) => s.trim()).filter((s) => s && s[0] !== '#')) Lua.load(fs.readFileSync(path.join(ADDON, f.replace(/\\/g, '/')), 'latin1'), f, G, used)('GifStrike', ns);
  w.fire = (e, ...a) => { for (const f of [...w.frames]) if (f.events.has(e)) { const u = f.unitEvents && f.unitEvents[e]; if (u && !u.includes(a[0])) continue; run(f, 'OnEvent', e, ...a); } };
  w.tick = (dt = 1 / 60) => { w.now += dt; for (const t of [...w.timers]) if (t[0] <= w.now) { w.timers.splice(w.timers.indexOf(t), 1); R.call(t[1], [], 'timer'); } for (const f of [...w.frames]) if ((f.scripts.OnUpdate || []).length && visible(f)) run(f, 'OnUpdate', dt); };
  w.click = (f, b = 'LeftButton') => { if (!visible(f)) throw new Error('click on a hidden frame'); run(f, 'OnClick', b, false); };
  w.enter = (f) => run(f, 'OnEnter'); w.leave = (f) => run(f, 'OnLeave'); w.run = run; w.visible = visible;
  w.type = (e, t) => { w.focus = e; run(e, 'OnEditFocusGained'); e.text = t; run(e, 'OnTextChanged', true); };
  // opts.greet: show the window that opens after an installation or update
  w.start = () => { w.fire('ADDON_LOADED', 'GifStrike'); if (!opts.greet) w.lua('GifStrikeDB.seen = C_AddOns.GetAddOnMetadata("GifStrike", "Version")'); w.fire('PLAYER_LOGIN'); w.fire('PLAYER_ENTERING_WORLD', true, false); };
  w.each = (f, fn) => { fn(f); f.regions.forEach((r) => fn(r)); f.kids.forEach((k) => w.each(k, fn)); };
  w.byText = (root, text) => { let hit; w.each(root, (r) => { if (!hit && r.kind === 'FontString' && utf8(r.text) === text && visible(r)) hit = r; }); return hit && hit.parent; };

  /* Every visible region as absolutely positioned HTML. imgs: path -> data URI */
  w.html = (img) => (w.frames.forEach(w.place), withRects(() => {
    const out = [], order = [];
    const strataOf = (f) => { for (; f; f = f.parent) if (f.strata) return STRATA.indexOf(f.strata); return 2; };
    const walk = (f, alpha, clip) => { if (!f.shown) return; const r = rect(f); alpha *= f.alpha; if (f.kind === 'ScrollFrame') clip = r; const z = strataOf(f) * 1e5 + f.level * 40;
      for (const x of f.regions) if (x.shown) order.push([z + LAYERS.indexOf(x.layer) * 9 + (x.sub || 0) * 0.5, x, alpha * x.alpha, clip]);
      if (f.kind === 'EditBox' && f.text) order.push([z + 30, f, alpha, clip]); for (const k of f.kids) walk(k, alpha, clip); };
    walk(UIParent, 1, null); order.sort((a, b) => a[0] - b[0]);
    const css = (c) => `rgba(${c.slice(0, 3).map((v) => Math.round(v * 255)).join()},${c[3]})`;
    for (const [, x, a, clip] of order) {
      const r = rect(x); if (!r) continue; let l = r.l, t = H - r.t; const ww = r.r - r.l, hh = r.t - r.b; let s = `left:${l}px;top:${t}px;width:${ww}px;height:${hh}px;opacity:${a};`, inner = '';
      if (x.kind === 'Texture') {
        if (x.solid) s += `background:${css(x.color)};`; else if (!x.tex) continue;
        else if (/round\.tga/.test(x.tex)) s += `background:${css(x.color)};border-radius:8px;`; else if (/border\.tga/.test(x.tex)) s += `border:1.2px solid ${css(x.color)};border-radius:8px;box-sizing:border-box;`;
        else if (/circle\.tga/.test(x.tex)) s += `background:${css(x.color)};border-radius:50%;`; else if (/shadow\.tga/.test(x.tex)) { s = `left:${l + 26}px;top:${t + 26}px;width:${ww - 52}px;height:${hh - 52}px;box-shadow:0 0 26px rgba(0,0,0,.6);`; }
        else if (/icon-/.test(x.tex)) s += `background:${css(x.color)};-webkit-mask:url(${img(x.tex)}) 0 0/100% 100%;`;
        else { const [L, Rr, Tt, B] = x.tc, fw = Math.abs(Rr - L), sx = ww / fw, sy = hh / (B - Tt); s += `background:url(${img(x.tex)}) ${-Math.min(L, Rr) * sx}px ${-Tt * sy}px/${sx}px ${sy}px no-repeat;${L > Rr ? 'transform:scaleX(-1);' : ''}${x.blend === 'ADD' ? 'mix-blend-mode:screen;' : ''}`; }
      } else {
        const size = x.font[1], esc = utf8(x.text).replace(/[&<>]/g, (c) => `&#${c.charCodeAt(0)};`).replace(/\|cff([0-9a-fA-F]{6})/g, '<span style="color:#$1">').replace(/\|r/g, '</span>').replace(/\n/g, '<br>'); if (!esc) continue;
        const edit = x.kind === 'EditBox', one = edit || !x.wrap;
        s += `font-size:${size}px;line-height:${edit ? hh : size * 1.2}px;color:${css(x.color)};text-align:${edit ? 'left' : x.just.toLowerCase()};${one ? `white-space:nowrap;overflow:hidden;text-overflow:ellipsis;` : ''}${edit ? `padding-left:${x.inset || 0}px;box-sizing:border-box;` : ''}${x.maxLines ? `display:-webkit-box;-webkit-line-clamp:${x.maxLines};-webkit-box-orient:vertical;overflow:hidden;` : ''}`; inner = esc;
        if (one && !x.w && x.kind === 'FontString' && ![...x.pts.keys()].some((k) => /LEFT/.test(k) && [...x.pts.keys()].some((q) => /RIGHT/.test(q)))) s += 'overflow:visible;';
      }
      const d = (dx, dy) => `<div style="${s.replace(`left:${l}px`, `left:${l - dx}px`).replace(`top:${t}px`, `top:${t - dy}px`)}">${inner}</div>`;
      out.push(clip ? `<div style="left:${clip.l}px;top:${H - clip.t}px;width:${clip.r - clip.l}px;height:${clip.t - clip.b}px;overflow:hidden">${d(clip.l, H - clip.t)}</div>` : d(0, 0));
    }
    return out.join('\n');
  }));
  /* Text that does not fit: [text, needed, available] */
  w.overflow = (root) => withRects(() => { const bad = []; w.each(root, (r) => { if (r.kind !== 'FontString' || !r.text || !visible(r)) return; const q = rect(r); if (!q) return bad.push([utf8(r.text), 'no anchor']); measure(r, r.wrap ? r.w || q.r - q.l : 0); if (!r.wrap && r.need > q.r - q.l + 1) bad.push([utf8(r.text), Math.round(r.need), Math.round(q.r - q.l)]); if (r.cut) bad.push([utf8(r.text), 'lines', r.lines, r.maxLines]); }); return bad; });
  w.UIParent = UIParent; w.tooltip = GameTooltip;
  return w;
}
module.exports = { client, Secret, Lua, utf8, bytes, ADDON, W, H };
