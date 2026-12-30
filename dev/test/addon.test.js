/* Runs the real add-on files in the stand-in client. node dev/test/addon.test.js */
'use strict';
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const { client, Secret, Lua, utf8, bytes, ADDON } = require('./wow.js');
const C = require('../converter-core.js');
const { R } = Lua;
const up = (o) => { const w = client(o); w.start(); return w; };
const active = (w) => w.get('Player', 'active').n;
const names = (w) => { const a = w.get('Player', 'active'), o = []; for (let i = 1; i <= a.n; i++) o.push(a.get(i).get('gif').get('id')); return o; };
const trig = (w, k) => w.get('db', 'triggers', k);
const on = (w, k, o = {}) => { const t = trig(w, k); t.set('enabled', true); t.set('cooldown', 0); for (const f in o) t.set(f, o[f]); return t; };
const clear = (w) => { w.lua('local _, ns = ... ns.Player:StopAll()'); w.now += 200; };
const LOCALES = ['enUS', 'deDE', 'frFR', 'esES', 'esMX', 'itIT', 'ptBR', 'ruRU', 'koKR', 'zhCN', 'zhTW'];

test('starts, preloads, plays login only when switched on', () => {
  const w = up(); assert.equal(active(w), 0); on(w, 'login');
  for (let i = 0; i < 150; i++) w.tick(); assert.deepEqual(names(w), ['bolt']);
  assert.ok(w.get('Player', 'held').n >= 5);
});

test('killing blows: mine, pet, others, secret', () => {
  const w = up(), S = (v) => new Secret(v);
  w.fire('PARTY_KILL', 'Player-1-AAAA', 'Creature-0-1'); assert.deepEqual(names(w), ['skull']); clear(w);
  w.fire('PARTY_KILL', 'Pet-1', 'Creature-0-1'); assert.equal(active(w), 1); clear(w);
  w.fire('PARTY_KILL', 'Player-1-BBBB', 'Creature-0-1'); assert.equal(active(w), 0);
  w.fire('PARTY_KILL', S('x'), S('y')); assert.equal(active(w), 1, 'alone, a hidden killer is me'); clear(w);
  w.inGroup = true; w.fire('PARTY_KILL', S('x'), S('y')); assert.equal(active(w), 1); clear(w);
  trig(w, 'kill').set('group', false); w.fire('PARTY_KILL', S('x'), S('y')); assert.equal(active(w), 0);
  w.fire('PARTY_KILL', 'Player-1-AAAA', S('y')); assert.equal(active(w), 1); clear(w);
  w.fire('PARTY_KILL', 'Player-1-AAAA', 'Player-2-CCC'); assert.equal(w.get('Player', 'active').get(1).get('w'), 300, 'player kill has its own look');
});

test('kill streak', () => {
  const w = up(); on(w, 'multikill'); trig(w, 'kill').set('enabled', false);
  const kill = () => w.fire('PARTY_KILL', 'Player-1-AAAA', 'Creature-0-1');
  kill(); w.now += 4; kill(); assert.equal(active(w), 0); w.now += 4; kill(); assert.deepEqual(names(w), ['crown']);
  clear(w); kill(); w.now += 8; kill(); w.now += 8; kill(); assert.equal(active(w), 0, 'too slow');
});

test('hits: crits, misses, heals, groups, secrets', () => {
  const w = up(), hit = (u, a, f) => w.fire('UNIT_COMBAT', u, a, f, new Secret(1234), 1);
  hit('target', 'WOUND', 'CRITICAL'); assert.deepEqual(names(w), ['impact']); clear(w);
  hit('target', 'WOUND', ''); hit('target', 'HEAL', 'CRITICAL'); assert.equal(active(w), 0);
  w.canAttack = false; hit('target', 'WOUND', 'CRITICAL'); assert.equal(active(w), 0); w.canAttack = new Secret(true); hit('target', 'WOUND', 'CRITICAL'); assert.equal(active(w), 1); clear(w); w.canAttack = true;
  w.inGroup = true; hit('target', 'WOUND', 'CRITICAL'); assert.equal(active(w), 0, 'somebody else in the group');
  w.fire('UNIT_SPELLCAST_SUCCEEDED', 'player', 'g', new Secret(133)); w.now += 0.5; hit('target', 'WOUND', 'CRITICAL'); assert.equal(active(w), 1); clear(w);
  trig(w, 'crit').set('group', true); hit('target', 'WOUND', 'CRITICAL'); assert.equal(active(w), 1); clear(w);
  for (const [k, u, a, f, g] of [['critTaken', 'player', 'WOUND', 'CRITICAL', 'alert'], ['healCrit', 'player', 'HEAL', 'CRITICAL', 'ascend'], ['avoid', 'player', 'DODGE', '', 'shield'], ['miss', 'target', 'PARRY', '', 'heartbreak']]) { on(w, k); hit(u, a, f); assert.deepEqual(names(w), [g], k); clear(w); }
  w.fire('UNIT_COMBAT', 'target', new Secret('WOUND'), new Secret('CRITICAL'), new Secret(1), 1); assert.equal(active(w), 0);
});

test('spells by name and id, secret ids are ignored', () => {
  const w = up(); on(w, 'spell', { spells: ' fireball ; 116' }); const cast = (id) => w.fire('UNIT_SPELLCAST_SUCCEEDED', 'player', 'g', id);
  cast(133); assert.equal(active(w), 1); clear(w); cast(116); assert.equal(active(w), 1); clear(w); cast(999); cast(new Secret(133)); assert.equal(active(w), 0);
  w.fire('UNIT_SPELLCAST_SUCCEEDED', 'party1', 'g', 133); assert.equal(active(w), 0);
});

test('interrupts', () => {
  const w = up(); on(w, 'interrupt'); const f = (e, by) => w.fire(e, 'target', 'g', 1, by);
  f('UNIT_SPELLCAST_INTERRUPTED', 'Player-1-AAAA'); assert.equal(active(w), 1); clear(w);
  f('UNIT_SPELLCAST_CHANNEL_STOP', 'Pet-1'); assert.equal(active(w), 1); clear(w);
  f('UNIT_SPELLCAST_INTERRUPTED', 'Player-9'); f('UNIT_SPELLCAST_CHANNEL_STOP', undefined); f('UNIT_SPELLCAST_INTERRUPTED', new Secret('Player-1-AAAA')); assert.equal(active(w), 0);
});

test('loot in several languages', () => {
  const link = (id) => `|cffa335ee|Hitem:${id}:0:0|h[Sword (1.5) of +5%]|h|r`;
  for (const [self, multi, text, textM] of [['You receive loot: %s.', 'You receive loot: %sx%d.', 'You receive loot: $.', 'You receive loot: $x3.'], ['Ihr erhaltet Beute: %s.', 'Ihr erhaltet Beute: %sx%d.', 'Ihr erhaltet Beute: $.', 'Ihr erhaltet Beute: $x20.'], [bytes('%1$s을(를) 획득했습니다.'), bytes('%1$s을(를) %2$d개 획득했습니다.'), bytes('$을(를) 획득했습니다.'), bytes('$을(를) 2개 획득했습니다.')]]) {
    const w = up({ globals: { LOOT_ITEM_SELF: self, LOOT_ITEM_SELF_MULTIPLE: multi } }), say = (t, id) => w.fire('CHAT_MSG_LOOT', t.replace('$', () => link(id)));
    say(text, 104); assert.equal(active(w), 1, text); clear(w); say(textM, 105); assert.equal(active(w), 1, textM); clear(w);
    say(text, 103); say('Bob receives loot: $.', 105); w.fire('CHAT_MSG_LOOT', new Secret('x')); assert.equal(active(w), 0);
  }
});

test('every other event reaches its trigger', () => {
  const cases = { combatStart: ['PLAYER_REGEN_DISABLED'], combatEnd: ['PLAYER_REGEN_ENABLED'], duelEnd: ['DUEL_FINISHED'], bossStart: ['ENCOUNTER_START', 1, 'x', 1, 5], bossKill: ['ENCOUNTER_END', 1, 'x', 1, 5, 1], wipe: ['ENCOUNTER_END', 1, 'x', 1, 5, 0], readyCheck: ['READY_CHECK', new Secret('Bob'), 30], queuePop: ['LFG_PROPOSAL_SHOW'], groupJoin: ['GROUP_JOINED', 1, 'g'], levelUp: ['PLAYER_LEVEL_UP', 12], questDone: ['QUEST_TURNED_IN', 1, 2, 3], questAccept: ['QUEST_ACCEPTED', 1], achievement: ['ACHIEVEMENT_EARNED', 1, false], mount: ['NEW_MOUNT_ADDED', 1], death: ['PLAYER_DEAD'], whisper: ['CHAT_MSG_WHISPER', new Secret('hi'), new Secret('Bob')], honorKill: ['PLAYER_PVP_KILLS_CHANGED', 'player'], control: ['LOSS_OF_CONTROL_ADDED', 'player', 1] };
  const w = up(); for (const k in cases) { clear(w); for (const o in cases) trig(w, o).set('enabled', false); on(w, k); w.fire(...cases[k]); assert.equal(active(w), 1, k); }
  clear(w); on(w, 'revive'); w.dead = true; w.fire('PLAYER_ALIVE'); assert.equal(active(w), 0, 'released, still a ghost'); w.dead = false; w.fire('PLAYER_UNGHOST'); assert.equal(active(w), 1);
  clear(w); w.fire('PLAYER_ALIVE'); assert.equal(active(w), 0, 'only once');
  assert.equal(w.get('TriggerList').n, 31);
});

test('chance, cooldown, master switch, places', () => {
  const w = up(), kill = () => w.fire('PARTY_KILL', 'Player-1-AAAA', 'Creature-1'), t = on(w, 'kill', { cooldown: 5 });
  kill(); w.now += 1; kill(); assert.equal(active(w), 1); w.now += 5; kill(); assert.equal(active(w), 2); clear(w);
  t.set('cooldown', 0); t.set('chance', 30); let n = 0; for (let i = 0; i < 2000; i++) { w.now += 1; kill(); n += active(w); w.lua('local _, ns = ... ns.Player:StopAll()'); } assert.ok(n > 480 && n < 720, 'chance ' + n); t.set('chance', 100);
  w.lua('SlashCmdList.GIFSTRIKE("off")'); kill(); assert.equal(active(w), 0); w.lua('SlashCmdList.GIFSTRIKE("on")');
  for (const [inst, key] of [[[true, 'raid'], 'inRaid'], [[true, 'party'], 'inParty'], [[true, 'pvp'], 'inPvp'], [[true, 'arena'], 'inPvp'], [[false, 'none'], 'inWorld']]) { w.instance = inst; w.now += 1; w.get('db').set(key, false); kill(); assert.equal(active(w), 0, key); w.get('db').set(key, true); kill(); assert.equal(active(w), 1, key); clear(w); }
});

test('groups: random, shuffle, order, missing GIFs', () => {
  const w = up(); w.lua(`local _, ns = ... local g = ns.Groups:Create("Mix") for _, k in ipairs({"gs:skull","gs:gone","gs:bolt","gs:crown"}) do ns.Groups:Toggle(g, k) end G1 = g
    function Seq(mode, n) g.mode = mode ns.Groups.state = {} local o = {} for i = 1, n do o[i] = ns.Groups:Resolve("group:1").id end return table.concat(o, ",") end`);
  const seq = (m, n) => R.one(w.lua(`return Seq("${m}", ${n})`)).split(',');
  assert.deepEqual(seq('order', 7), ['skull', 'bolt', 'crown', 'skull', 'bolt', 'crown', 'skull']);
  const r = seq('random', 3000); assert.ok(r.every((v, i) => !i || v !== r[i - 1]), 'never twice in a row'); for (const k of ['skull', 'bolt', 'crown']) { const c = r.filter((x) => x === k).length; assert.ok(c > 850 && c < 1150, k + c); }
  for (let k = 0; k < 50; k++) { const s = seq('shuffle', 30); for (let i = 0; i < 30; i += 3) assert.equal(new Set(s.slice(i, i + 3)).size, 3); assert.ok(s.every((v, i) => !i || v !== s[i - 1])); }
  assert.equal(R.one(w.lua('local _, ns = ... return ns.Groups:Resolve("group:9")')), undefined); assert.equal(R.one(w.lua('local _, ns = ... return ns.Groups:Resolve("mine")')), undefined);
  w.lua('local _, ns = ... ns.db.triggers.kill.source = "group:1" ns.Groups:Delete(1)'); w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.equal(active(w), 0, 'a deleted group shows nothing');
});

test('player: frames, length, limits, pooling', () => {
  const w = up(); w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); const f = w.get('Player', 'active').get(1); let last = 0, max = 0;
  while (active(w)) { w.tick(1 / 60); const i = f.get('index'); assert.ok(i >= last || !active(w), 'frames run forward'); last = i; max = Math.max(max, i); } assert.equal(max, 25);
  const shown = w.now; w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.equal(w.get('Player', 'active').get(1), f, 'reused'); while (active(w)) w.tick(); assert.ok(Math.abs(w.now - shown - 1.25) < 0.05);
  for (const enter of ['none', 'fade', 'pop', 'zoom', 'rise', 'drop', 'shake']) for (const exit of ['none', 'fade', 'shrink', 'rise']) { on(w, 'kill', { enter, exit, mode: 'time', time: 0.5, copies: 12, spread: 100, mirror: true, glow: true }); w.now += 1; w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.equal(active(w), 12); let n = 0; while (active(w)) { w.tick(1 / 30); assert.ok(++n < 200); } }
  on(w, 'kill', { copies: 1 }); w.get('db').set('maxActive', 3); for (let i = 0; i < 5; i++) { w.now += 0.06; w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); } assert.equal(active(w), 3); w.get('db').set('full', 'skip'); w.now += 0.06; w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.equal(active(w), 3);
});

test('damaged saved settings are repaired', () => {
  const w = up({ saved: '{ enabled = "yes", opacity = 0/0, maxActive = 1e9, groups = { 5, { id = 2, name = 7, mode = "x", items = { 1, "gs:bolt" } }, { id = 2, name = "dup" } }, triggers = { kill = { size = -5, enter = "boom", source = {}, enabled = true }, crit = 3 } }' });
  const db = w.get('db'); assert.equal(db.get('enabled'), true); assert.equal(db.get('opacity'), 100); assert.equal(db.get('maxActive'), 20); assert.equal(db.get('groups').n, 1); assert.equal(db.get('nextGroup'), 3);
  assert.equal(trig(w, 'kill').get('size'), 40); assert.equal(trig(w, 'kill').get('enter'), 'pop'); assert.equal(trig(w, 'kill').get('source'), 'gs:skull'); w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.equal(active(w), 1);
});

test('library: converter output loads, malformed entries do not', () => {
  const m = C.readManifest(JSON.stringify({ gifs: [{ id: 'cat', name: 'Katze "ü" \\ |cff', file: 'cat.blp', w: 100, h: 60, sw: 256, sh: 256, cols: 2, d: [100, 50, 70] }], sounds: [{ id: 'boom', name: 'Boom', file: 'boom.ogg' }] }));
  const lib = Buffer.from(C.libraryFiles(m)[1].data).toString('latin1'), w = up({ library: lib });
  const cat = w.get('Media', 'gifs', 'my:cat'); assert.equal(utf8(cat.get('name')), 'Katze "ü" \\ cff'); assert.ok(Math.abs(cat.get('length') - 0.22) < 1e-9); assert.ok(w.get('Media', 'sounds', 'my:boom'));
  on(w, 'kill', { source: 'mine', sound: 'my:boom' }); w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.deepEqual(names(w), ['cat']); assert.match(w.sounds.pop()[0], /GifStrike_Library\\boom\.ogg$/);
  const bad = up({ library: 'GifStrikeLibrary = { gifs = { 1, {}, { id = "a", file = "../x.blp" }, { id = "b", file = "b.blp", w = 10, h = 10, sw = 64, sh = 64, cols = 99, n = 5, d = 10 }, { id = "c", file = "c.blp", w = 10, h = 10, sw = 64, sh = 64, cols = 2, n = 2, d = { 10 } } }, sounds = 5 }' }); assert.equal(bad.get('Media', 'order').n, 10);
  up({ library: 'GifStrikeLibrary = "nope"' });
  const url = 'file:///E:/World%20of%20Warcraft/_forever_/Interface/AddOns/GifStrike/Converter/GifStrike-Converter.html', lua = (converter) => Buffer.from(C.libraryFiles(C.readManifest(JSON.stringify({ converter })))[1].data).toString('latin1');
  const v = up({ library: lua(url) }); assert.equal(v.get('Media', 'converter'), url); v.lua('local _, ns = ... ns.UI.Open("add")'); const win = v.G.get('GifStrikeWindow'); v.click(v.byText(win, 'Copy link')); assert.equal(v.focus.text, url); assert.ok(v.byText(win, utf8(v.get('L', 'ADD_LINK_HINT')))); assert.deepEqual(v.overflow(win), []);
  for (const u of ['https://x.com/AddOns/GifStrike/Converter/GifStrike-Converter.html', 'file:///E:/a"/AddOns/GifStrike/Converter/GifStrike-Converter.html', 5]) assert.ok(!lua(u).includes('converter ='));
  assert.equal(up({ library: 'GifStrikeLibrary = { converter = "javascript:alert(1)" }' }).get('Media', 'converter'), undefined);
});

test('pictures made for XP Atelier show up as own GIFs, once if saved in both', () => {
  const gif = (id, w = 64) => `{ id = "${id}", name = "${id}", file = "${id}.blp", w = ${w}, h = 32, sw = 256, sh = 64, cols = 2, n = 2, d = 100 }`;
  const w = up({ library: `GifStrikeLibrary = { gifs = { ${gif('both')}, ${gif('other')} } } XPAtelierLibrary = { gifs = { ${gif('both')}, ${gif('other', 100)}, ${gif('bar')}, 5, { id = "x", file = "../x.blp" } } }` }), gifs = w.get('Media', 'gifs');
  assert.equal(w.get('Media', 'order').n, 14); assert.equal(gifs.get('xp:both'), gifs.get('my:both')); assert.notEqual(gifs.get('xp:other'), gifs.get('my:other')); assert.equal(gifs.get('xp:x'), undefined); assert.equal(gifs.get('xp:bar').get('own'), true); assert.match(gifs.get('xp:bar').get('path'), /XPAtelier_Library\\bar\.blp$/);
  on(w, 'kill', { source: 'xp:bar' }); w.fire('PARTY_KILL', 'Player-1-AAAA', 'x'); assert.deepEqual(names(w), ['bar']);
  w.lua('SlashCmdList.GIFSTRIKE("") local _, ns = ... ns.UI.Open("library")'); assert.ok(w.byText(w.G.get('GifStrikeWindow'), 'bar')); for (const lib of ['5', '{ gifs = 5 }', '{}']) up({ library: 'XPAtelierLibrary = ' + lib });
  const still = up({ library: 'XPAtelierLibrary = { gifs = { { id = "pic", name = "Pic", file = "pic.blp", w = 256, h = 248, sw = 256, sh = 256, cols = 1, n = 1, d = 100 } } }' }); assert.equal(still.get('Media', 'gifs', 'xp:pic').get('length'), 2);
});

test('window: every page and control works', () => {
  const w = up({ library: 'GifStrikeLibrary = { gifs = { { id = "one", name = "One", file = "one.blp", w = 64, h = 32, sw = 64, sh = 64, cols = 1, n = 2, d = 100 } } }' }); w.lua('SlashCmdList.GIFSTRIKE("")'); const win = w.G.get('GifStrikeWindow'); assert.ok(w.visible(win));
  const page = (k) => w.lua(`local _, ns = ... ns.UI.Open("${k}")`);
  const visit = () => { const list = []; w.each(win, (f) => { if (['Button', 'Slider'].includes(f.kind) && w.visible(f)) list.push(f); }); return list; };
  const L = w.get('L'); for (let i = 1; i <= 31; i++) { const key = w.get('TriggerList').get(i).get('key'); w.click(w.byText(win, utf8(L.get('T_' + key)))); for (const s of visit()) if (s.kind === 'Slider' && s.orient === 'HORIZONTAL') { w.slide(s, s.max, true); w.slide(s, s.min, true); } }
  const db = w.get('db'); for (const [k, t] of db.get('triggers').m) for (const [f, v] of t.m) if (typeof v === 'number') assert.ok(v === v, k + f);
  w.click(w.byText(win, 'Killing blow')); w.lua('local _, ns = ... ns.Database:ResetTrigger("kill")'); page('triggers'); w.click(w.byText(win, 'Skull')); w.click(w.byText(win, 'One')); assert.equal(trig(w, 'kill').get('source'), 'my:one');
  // typed spells are stored for the spell trigger even if another one is opened next
  w.click(w.byText(win, 'Spell cast')); let edit; w.each(win, (f) => { if (f.kind === 'EditBox' && w.visible(f)) edit = f; }); w.type(edit, 'Fireball'); w.click(w.byText(win, 'Killing blow')); assert.equal(trig(w, 'spell').get('spells'), 'Fireball'); w.fire('UNIT_SPELLCAST_SUCCEEDED', 'player', 'g', 133);
  trig(w, 'kill').set('size', 555); w.click(w.byText(win, 'Copy look to all')); w.click(w.byText(win, 'Apply')); assert.equal(trig(w, 'login').get('size'), 555); assert.equal(trig(w, 'login').get('source'), 'gs:bolt');
  w.click(w.byText(win, 'Reset')); const yes = []; w.each(win, (r) => { if (r.kind === 'FontString' && r.text === 'Reset' && w.visible(r)) yes.push(r.parent); }); w.click(yes.pop()); assert.equal(trig(w, 'kill').get('size'), 180);
  page('groups'); w.click(w.byText(win, 'New group')); w.click(w.byText(win, 'Skull')); w.click(w.byText(win, 'Crown')); assert.equal(db.get('groups').get(1).get('items').n, 2); w.click(w.byText(win, 'Skull')); assert.equal(db.get('groups').get(1).get('items').n, 1);
  let name; w.each(win, (f) => { if (f.kind === 'EditBox' && w.visible(f)) name = f; }); w.type(name, bytes('Größe |cff')); w.lua('local _, ns = ... ns.UI.focus:ClearFocus()'); assert.equal(utf8(db.get('groups').get(1).get('name')), 'Größe cff');
  w.click(w.byText(win, 'Random')); w.click(w.byText(win, 'In order')); assert.equal(db.get('groups').get(1).get('mode'), 'order');
  page('library'); w.click(w.byText(win, 'One')); assert.equal(active(w), 1); let q; w.each(win, (f) => { if (f.kind === 'EditBox' && w.visible(f)) q = f; }); w.type(q, 'zzz'); assert.ok(w.byText(win, 'Nothing found.'));
  page('settings'); for (const f of visit()) if (f.kind === 'Slider' && f.orient === 'HORIZONTAL') w.slide(f, f.min, true); else if (f.w === 38) { w.click(f); w.click(f); } page('add');
  for (const k of ['triggers', 'library', 'groups', 'settings', 'add', 'news']) { page(k); for (const f of visit()) { w.enter(f); w.tick(); w.leave(f); } }
  w.lua('GifStrikeWindow:Hide()'); assert.ok(!w.visible(win)); w.click(w.G.get('GifStrikeMinimapButton')); assert.ok(w.visible(win)); w.click(w.G.get('GifStrikeMinimapButton'), 'RightButton'); assert.equal(db.get('enabled'), false);
});

test('mover: drag, snap, wheel, save, cancel', () => {
  const w = up(); w.lua('SlashCmdList.GIFSTRIKE("")'); const win = w.G.get('GifStrikeWindow'), t = trig(w, 'kill'); w.click(w.byText(win, 'Position')); const f = w.get('Mover', 'frame'), box = f.get('box'); assert.ok(!w.visible(win));
  w.cursor = [683, 554]; w.run(box, 'OnDragStart'); w.cursor = [783, 454]; w.tick(); w.run(box, 'OnDragStop'); w.run(f, 'OnMouseWheel', 1); w.click(w.byText(f, 'Save')); assert.deepEqual([t.get('x'), t.get('y'), t.get('size')], [100, 70, 190]); assert.ok(w.visible(win));
  w.click(w.byText(win, 'Position')); w.cursor = [0, 0]; w.run(box, 'OnDragStart'); w.cursor = [-96, -65]; w.tick(); assert.deepEqual([f.get('x'), f.get('y')], [0, 0], 'snaps to the centre'); w.click(w.byText(f, 'Cancel')); assert.equal(t.get('x'), 100);
  for (const [k] of w.get('Triggers').m) w.lua(`local _, ns = ... ns.Mover:Open(ns.db.triggers.${k}) ns.Mover:Close(true)`);
});

test('slash commands', () => {
  const w = up(); w.lua('SlashCmdList.GIFSTRIKE("play skull")'); assert.deepEqual(names(w), ['skull']); clear(w); w.lua('SlashCmdList.GIFSTRIKE("play Boss defeated")'); assert.deepEqual(names(w), ['crown']); w.lua('SlashCmdList.GIFSTRIKE("stop")'); assert.equal(active(w), 0);
  w.lua('SlashCmdList.GIFSTRIKE("play n%o|cff")'); assert.match(w.log.pop(), /Nothing called "n%ocff"/); w.lua('SlashCmdList.GIFSTRIKE("help")'); assert.ok(w.log.length >= 6); w.lua('SlashCmdList.GIFSTRIKE(nil)');
});

test('opens once after the installation and after each update, never in combat', () => {
  const run = (o, combat) => { const w = up({ greet: true, ...o }); w.combat = combat; const wait = () => { for (let i = 0; i < 400; i++) w.tick(); const win = w.G.get('GifStrikeWindow'); return win && w.visible(win) ? w.get('UI', 'page') : null; }; return { w, wait, first: wait() }; };
  const version = client().get('VERSION');
  const fresh = run(); assert.equal(fresh.first, 'triggers'); assert.equal(fresh.w.get('db', 'seen'), version); fresh.w.lua('GifStrikeWindow:Hide()'); fresh.w.fire('PLAYER_ENTERING_WORLD', false, false); assert.equal(fresh.wait(), null);
  for (const saved of ['{}', '{ seen = "1.0.0" }', '{ seen = 5 }']) assert.equal(run({ saved }).first, 'news', saved);
  assert.equal(run({ saved: `{ seen = "${version}" }` }).first, null);
  const fight = run({ saved: '{}' }, true); assert.equal(fight.first, null); fight.w.combat = false; assert.equal(fight.wait(), 'news');
  fight.w.lua('GifStrikeWindow:Hide() SlashCmdList.GIFSTRIKE("")'); assert.equal(fight.w.get('UI', 'page'), 'triggers');
});

test('news: newest version first, in every language, same as the changelog', () => {
  const w = client(), top = w.get('News').get(1); assert.equal(top.get('version'), w.get('VERSION'));
  const lines = (t) => Array.from({ length: t.n }, (_, i) => utf8(t.get(i + 1)));
  const { notes } = require('../release.js'); assert.deepEqual(lines(top.get('enUS')).map((l) => '- ' + l).join('\n'), notes(fs.readFileSync(path.join(ADDON, 'CHANGELOG.txt'), 'utf8').replace(/\r\n/g, '\n'), top.get('version')));
  for (let i = 1; i <= w.get('News').n; i++) for (const l of LOCALES.filter((l) => l !== 'esMX')) assert.equal(lines(w.get('News').get(i).get(l)).length, w.get('News').get(i).get('enUS').n, l);
});

test('old clients without some events still start', () => { const w = up({ validEvents: (e) => /^(ADDON_LOADED|PLAYER_)/.test(e) }); on(w, 'levelUp'); w.fire('PLAYER_LEVEL_UP', 2); assert.equal(active(w), 1); });

test('translations are complete and formats match', () => {
  const texts = {}; for (const l of LOCALES) { const w = client({ locale: l }); texts[l] = w.get('L').m; }
  const src = fs.readdirSync(path.join(ADDON, 'Locales')).map((f) => [f, new Set([...fs.readFileSync(path.join(ADDON, 'Locales', f), 'utf8').matchAll(/^\t(\w+) = /gm)].map((m) => m[1]))]); const en = src.find(([f]) => f === 'enUS.lua')[1];
  for (const [f, keys] of src) { assert.deepEqual([...en].filter((k) => !keys.has(k)), [], f + ' misses'); assert.deepEqual([...keys].filter((k) => !en.has(k)), [], f + ' extra'); }
  for (const l of LOCALES) for (const [k, v] of texts.enUS) { const fm = (s) => (s.match(/%[.\d]*[a-z]/g) || []).join(); assert.equal(fm(texts[l].get(k)), fm(v), l + k); assert.ok(!/�/.test(utf8(texts[l].get(k)))); }
  const used = new Set(); for (const d of ['Core', 'UI']) for (const f of fs.readdirSync(path.join(ADDON, d))) for (const m of fs.readFileSync(path.join(ADDON, d, f), 'utf8').matchAll(/\bL\.(\w+)/g)) used.add(m[1]); assert.deepEqual([...used].filter((k) => !en.has(k)), [], 'unknown text keys');
  const w = up(); for (let i = 1; i <= 31; i++) assert.ok(en.has('T_' + w.get('TriggerList').get(i).get('key')));
});

test('texts fit in every language', () => {
  const all = {}; for (const l of LOCALES) { const w = up({ locale: l }); w.lua('SlashCmdList.GIFSTRIKE("")'); const win = w.G.get('GifStrikeWindow'), bad = new Set(), add = () => w.overflow(win).forEach((b) => bad.add(b.join(' | ')));
    for (const k of ['kill', 'multikill', 'crit', 'spell', 'loot', 'miss']) { w.click(w.byText(win, utf8(w.get('L').get('T_' + k)))); trig(w, k).set('copies', 2); add(); trig(w, k).set('mode', 'time'); add(); } w.lua('local _, ns = ... ns.Groups:Create("x") for _, m in ipairs({"random","shuffle","order"}) do ns.db.groups[1].mode = m ns.UI.Open("groups") end'); add(); for (const k of ['library', 'settings', 'add', 'news', 'groups']) { w.lua(`local _, ns = ... ns.UI.Open("${k}")`); add(); } if (bad.size) all[l] = [...bad]; }
  if (Object.keys(all).length) console.log(JSON.stringify(all, null, 1)); assert.deepEqual(Object.keys(all), []);
});

test('only documented API is used, and no stray globals', () => {
  const w = up(); const g = [...w.used], ok = new Set(['GifStrikeDB', 'GifStrike_OnCompartmentClick', 'GifStrike_OnCompartmentEnter', 'GifStrike_OnCompartmentLeave', 'SLASH_GIFSTRIKE1', 'SLASH_GIFSTRIKE2']);
  assert.deepEqual(g.filter((n) => n[0] === '=' && !ok.has(n.slice(1))), []); assert.deepEqual(g.filter((n) => n[0] !== '=' && w.G.get(n) === undefined && !['GifStrikeLibrary', 'XPAtelierLibrary', 'LibStub', 'GetSpellInfo', 'GetItemInfo', 'GetAddOnMetadata'].includes(n)), []);
  const docs = process.env.APIDOCS; if (!docs) return; const text = fs.readdirSync(docs).map((f) => fs.readFileSync(path.join(docs, f), 'utf8')).join('\n');
  const methods = new Set(); for (const d of ['Core', 'UI']) for (const f of fs.readdirSync(path.join(ADDON, d))) for (const m of fs.readFileSync(path.join(ADDON, d, f), 'utf8').matchAll(/[\w\])]:([A-Z]\w+)\(/g)) methods.add(m[1]);
  const own = new Set(['Refresh', 'SetGif', 'Still', 'Animate', 'SetItems', 'SetContentHeight', 'ScrollToTop', 'Fill', 'Header', 'Slider', 'Toggle', 'Dropdown', 'Edit', 'Buttons', 'Update', 'Open', 'Close', 'List', 'Fetch', 'Load', 'LoadShared', 'AddSound', 'PlaySound', 'Get', 'Find', 'Create', 'Delete', 'IndexOf', 'Resolve', 'SourceName', 'Fire', 'Kill', 'UnitCombat', 'ParseSpells', 'SpellCast', 'Loot', 'Start', 'Show', 'Play', 'StopAll', 'Preload', 'ResetTrigger', 'CopyLook', 'SetOwner', 'AddLine']);
  assert.deepEqual([...methods].filter((m) => !own.has(m) && !text.includes(`Name = "${m}"`)), [], 'methods not in the docs');
  const ev = [...w.get('Engine', 'handlers').m.keys(), ...w.get('Engine', 'unitHandlers').m.keys()]; assert.deepEqual(ev.filter((e) => !text.includes(`LiteralName = "${e}"`)), [], 'events not in the docs');
});
