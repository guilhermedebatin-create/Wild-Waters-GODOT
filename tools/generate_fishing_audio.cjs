// SFX originais e determinísticos. Execute com node tools/generate_fishing_audio.cjs.
const fs = require('fs'), path = require('path');
const dir = path.join(__dirname, '../assets/audio');
const rate = 22050;
const specs = {
  popper: [0.42, 180, 1.0, 3], minnow: [0.48, 270, .8, 5],
  jigger: [.55, 105, 1.25, 2], rune: [.65, 420, .85, 7],
  silk_veil: [.43, 330, .60, 4], bright_rapids: [.52, 510, .95, 6],
  bronze_bell: [.64, 155, 1.05, 3],
  fake_bite: [.27, 225, .55, 2], hook: [.44, 680, .85, 3],
  technique: [.20, 880, .60, 2], input: [.10, 620, .40, 1]
};
let seed = 2176;
function noise() { seed = (1664525 * seed + 1013904223) >>> 0; return seed / 2147483648 - 1; }
function wav(name, [duration, freq, gain, bubbles]) {
  const n = Math.floor(rate * duration), pcm = Buffer.alloc(n * 2);
  let lp = 0;
  for (let i = 0; i < n; i++) {
    const t = i / rate, u = t / duration;
    const white = noise(); lp += .13 * (white - lp);
    const water = (white - lp * .65) * Math.exp(-u * 7) * .42;
    let tone = 0;
    for (let b = 0; b < bubbles; b++) {
      const start = .035 + b * duration * .095;
      const d = t - start;
      if (d > 0) {
        const f = freq * (1 + b * .21);
        tone += Math.sin(2 * Math.PI * (f * d + f * 2.8 * d * d)) * Math.exp(-d * (19 + b * 2)) * .16;
      }
    }
    if (name === 'hook' || name === 'technique' || name === 'input')
      tone += Math.sin(2 * Math.PI * freq * t) * Math.exp(-u * 6) * .24;
    const envelope = Math.min(1, t * 900) * Math.min(1, (duration - t) * 60);
    const sample = Math.max(-.9, Math.min(.9, (water + tone) * gain * envelope));
    pcm.writeInt16LE(Math.round(sample * 32767), i * 2);
  }
  const h = Buffer.alloc(44);
  h.write('RIFF'); h.writeUInt32LE(36 + pcm.length, 4); h.write('WAVEfmt ', 8);
  h.writeUInt32LE(16, 16); h.writeUInt16LE(1, 20); h.writeUInt16LE(1, 22);
  h.writeUInt32LE(rate, 24); h.writeUInt32LE(rate * 2, 28); h.writeUInt16LE(2, 32);
  h.writeUInt16LE(16, 34); h.write('data', 36); h.writeUInt32LE(pcm.length, 40);
  fs.writeFileSync(path.join(dir, 'fishing_' + name + '.wav'), Buffer.concat([h, pcm]));
}
for (const [name, spec] of Object.entries(specs)) wav(name, spec);
