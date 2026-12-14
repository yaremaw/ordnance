// Synthesises every sound effect as 16-bit mono WAV.  node tools/audio/make_sounds.js
const fs = require('fs'), path = require('path');
const SR = 32000, OUT = path.join(__dirname, '..', '..', 'assets', 'audio');
fs.mkdirSync(OUT, { recursive: true });
let seed = 1;
const noise = () => { seed = (seed * 16807) % 2147483647; return seed / 1073741823.5 - 1; };
function wav(name, secs, fn, gain = 0.8) {
  const n = Math.floor(secs * SR), b = Buffer.alloc(44 + n * 2), d = new Float32Array(n);
  let pk = 1e-6; for (let i = 0; i < n; i++) { d[i] = fn(i / SR, i); pk = Math.max(pk, Math.abs(d[i])); }
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.round(d[i] / pk * gain * 32767), 44 + i * 2);
  fs.writeFileSync(path.join(OUT, name + '.wav'), b);
}
const lp = (k) => { let y = 0; return x => y += k * (x - y); };
const S = (f, t) => Math.sin(2 * Math.PI * f * t), E = (t, d) => Math.exp(-t / d), A = (t, a) => Math.min(1, t / a);
const chord = (fs_, gap, dec) => t => fs_.reduce((s, f, i) => { const u = t - i * gap; return u < 0 ? s : s + (S(f, u) + 0.25 * S(2 * f, u)) * A(u, .004) * E(u, dec); }, 0);
wav('click', .06, t => S(1500, t) * E(t, .008) + noise() * .3 * E(t, .003), .35);
wav('hover', .03, t => S(2200, t) * E(t, .006), .12);
{ const l = lp(.12); wav('place', .4, t => S(95 - 60 * t, t) * E(t, .08) + l(noise()) * 2.2 * E(t, .05) + S(820, t) * .15 * E(t - .02, .05), .75); }
wav('connect', .25, t => S(660, t) * E(t, .04) + (t > .07 ? S(990, t) * E(t - .07, .06) : 0), .4);
{ const l = lp(.25); wav('demolish', .6, t => l(noise()) * E(t, .13) + S(60, t) * E(t, .15), .7); }
wav('error', .22, t => (S(210, t) + .4 * S(420, t)) * (t < .09 || t > .12 ? 1 : 0) * E(t, .2), .4);
wav('cash', .5, chord([1318, 1760], .07, .12), .35);
wav('success', 1.3, chord([523, 659, 784, 1046], .11, .35), .45);
wav('alert', .7, chord([740, 587], .16, .16), .45);
{ const l = lp(.5), m = lp(.06); wav('shot', .35, t => l(noise()) * E(t, .02) + m(noise()) * 2 * E(t, .07), .6); }
{ const l = lp(.09), m = lp(.02); wav('cannon', 1.6, t => l(noise()) * 1.6 * E(t, .09) + m(noise()) * 5 * E(t, .4) + S(48, t) * .7 * E(t, .16), .9); }
{ const l = lp(.06), m = lp(.015); wav('boom', 2.2, t => l(noise()) * 2 * A(t, .01) * E(t, .18) + m(noise()) * 7 * E(t, .6) + S(38, t) * .9 * E(t, .3), .95); }
{ const l = lp(.04); wav('launch', 2.4, t => (S(196, t) + S(247, t) + S(294, t)) * .4 * A(t, .15) * Math.min(1, (2.4 - t) / .5) + l(noise()), .5); }
// seamless loops: fade the tail into the head
function loop(name, secs, gen, g) { const n = Math.floor(secs * SR), f = Math.floor(.5 * SR), d = []; for (let i = 0; i < n + f; i++) d.push(gen(i / SR)); wav(name, secs, (t, i) => i < f ? d[i] * i / f + d[n + i] * (1 - i / f) : d[i], g); }
{ const a = lp(.012), b = lp(.05); loop('ambient', 8, t => a(noise()) * 6 * (.7 + .3 * S(.125, t)) + b(noise()) * .5 * (.5 + .5 * S(.25, t)), .35); }
{ const a = lp(.05); loop('factory', 6, t => S(50, t) * .5 + S(100, t) * .3 + a(noise()) * 1.6 + a(noise()) * 2.5 * Math.pow(Math.max(0, S(1, t)), 12), .35); }
console.log('audio done');
