/* Puts the converter page together, checks the package and writes dist/GifStrike-<version>.zip */
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const C = require('./converter-core.js'), { KEYS, T } = require('./converter-texts.js'), { png } = require('./art.js');
const root = path.join(__dirname, '..'), addon = path.join(root, 'GifStrike');
for (const l in T) if (T[l].length !== KEYS.length || T[l].some((s) => !s)) throw new Error('converter texts incomplete: ' + l);

const b = fs.readFileSync(path.join(addon, 'Media', 'logo.tga')), S = 128, px = new Uint8ClampedArray(S * S * 4);
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) { const s = 18 + ((S - 1 - y) * S + x) * 4, o = (y * S + x) * 4; px[o] = b[s + 2]; px[o + 1] = b[s + 1]; px[o + 2] = b[s]; px[o + 3] = b[s + 3]; }
const read = (f) => fs.readFileSync(path.join(__dirname, f), 'utf8');
const html = read('converter.html').replace('%LOGO%', () => 'data:image/png;base64,' + png(px, S, S).toString('base64')).replace('%CORE%', () => read('converter-core.js')).replace('%TEXTS%', () => read('converter-texts.js'));
fs.mkdirSync(path.join(addon, 'Converter'), { recursive: true });
fs.writeFileSync(path.join(addon, 'Converter', 'GifStrike-Converter.html'), html);

fs.copyFileSync(path.join(root, 'LICENSE'), path.join(addon, 'LICENSE.txt'));

const files = [], walk = (d) => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) walk(p); else files.push(p); } };
walk(addon);
const allowed = /\.(lua|toc|tga|blp|html|txt)$/; // no executables or scripts, as CurseForge requires
const odd = files.filter((f) => !allowed.test(f)); if (odd.length) throw new Error('not allowed in the package: ' + odd);
const toc = fs.readFileSync(path.join(addon, 'GifStrike.toc'), 'utf8'), version = toc.match(/^## Version: (.+)$/m)[1].trim();
// Every change gets a new version, noted everywhere.
for (const [f, start] of [['CHANGELOG.txt', version], ['README.txt', 'GifStrike ' + version]]) if (fs.readFileSync(path.join(addon, f), 'utf8').split(/\r?\n/)[0] !== start) throw new Error(f + ' does not start with ' + start);
for (const l of toc.split('\n').map((s) => s.trim()).filter((s) => s && s[0] !== '#')) if (!fs.existsSync(path.join(addon, l.replace(/\\/g, '/')))) throw new Error('missing ' + l);
const zip = C.zip(files.map((f) => ({ name: path.relative(root, f).replace(/\\/g, '/'), data: new Uint8Array(fs.readFileSync(f)) })), (d) => new Uint8Array(zlib.deflateRawSync(d, { level: 9 })));
fs.mkdirSync(path.join(root, 'dist'), { recursive: true });
const out = path.join(root, 'dist', `GifStrike-${version}.zip`); fs.writeFileSync(out, zip);
console.log(out, files.length + ' files', (zip.length / 1048576).toFixed(2) + ' MB');
