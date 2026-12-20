// Finds the two silver ends of the flute in a grey image. The body points only
// say where to look: the flute passes the mouth and the right hand.

// Set on photos: silver flutes scored 1.13 to 1.53. Other long straight edges
// near the mouth, such as a microphone stand, can also pass.
const CLEAR = 1;

// `grey` holds width * height brightness values from 0 to 255. `mouth` and
// `hand` are [x, y] pixels. Returns the {crown, foot} ends in pixels, or null
// when no long straight tube is visible.
export function findFlute(grey, width, height, mouth, hand) {
  const reach = Math.hypot(hand[0] - mouth[0], hand[1] - mouth[1]);
  if (!(reach > 40)) return null;

  // How strongly the picture has an edge along direction (ux, uy) at a point.
  const edge = (x, y, ux, uy) => {
    const i = Math.round(x);
    const j = Math.round(y);
    if (i < 1 || j < 1 || i >= width - 1 || j >= height - 1) return 0;
    const k = j * width + i;
    const up = k - width;
    const down = k + width;
    const gx =
      grey[up + 1] + 2 * grey[k + 1] + grey[down + 1] -
      grey[up - 1] - 2 * grey[k - 1] - grey[down - 1];
    const gy =
      grey[down - 1] + 2 * grey[down] + grey[down + 1] -
      grey[up - 1] - 2 * grey[up] - grey[up + 1];
    const size = Math.hypot(gx, gy);
    const across = Math.abs(gy * ux - gx * uy);
    return size < 1 ? 0 : (across / size) ** 4 * (size / (size + 60));
  };

  const base = Math.atan2(hand[1] - mouth[1], hand[0] - mouth[0]);
  const narrow = Math.max(2, 0.022 * reach);
  const wide = Math.max(5, 0.085 * reach);
  const steps = 64;
  const from = -0.1;
  const to = 1.6;
  let best = null;

  const search = (angle) => {
    const ux = Math.cos(angle);
    const uy = Math.sin(angle);
    const low = Math.floor(-0.3 * reach);
    const high = Math.ceil(0.3 * reach);
    // Edge strength of every parallel line near the mouth.
    const lines = [];
    for (let off = low; off <= high; off++) {
      const x0 = mouth[0] - uy * off;
      const y0 = mouth[1] + ux * off;
      let near = 0;
      let far = 0;
      for (let s = 0; s < steps; s++) {
        const t = from + ((to - from) * s) / (steps - 1);
        const e = edge(x0 + ux * t * reach, y0 + uy * t * reach, ux, uy);
        if (t < 1) near += e;
        else far += e;
      }
      lines.push(near / 41 + far / 23);
    }
    // A tube is two parallel edges.
    for (let a = 0; a < lines.length; a++) {
      for (let w = Math.ceil(narrow); w <= wide && a + w < lines.length; w++) {
        const score = Math.min(lines[a], lines[a + w]) + 0.3 * Math.max(lines[a], lines[a + w]);
        if (!best || score > best.score) best = { score, angle, ux, uy, a: low + a, w };
      }
    }
  };
  const degree = Math.PI / 180;
  for (let turn = -32; turn <= 32; turn++) search(base + turn * degree);
  const rough = best.angle;
  for (const turn of [-0.6, -0.3, 0.3, 0.6]) search(rough + turn * degree);
  if (best.score < CLEAR) return null;

  // Follow the tube outwards until it stops.
  const { ux, uy, a, w } = best;
  const tube = (t) => {
    let sum = 0;
    for (const off of [a, a + w]) {
      let top = 0;
      for (let d = -1; d <= 1; d++) {
        const x = mouth[0] - uy * (off + d) + ux * t * reach;
        const y = mouth[1] + ux * (off + d) + uy * t * reach;
        top = Math.max(top, edge(x, y, ux, uy));
      }
      sum += top;
    }
    return sum / 2;
  };
  const follow = (start, end) => {
    const step = Math.sign(end - start) / reach;
    let total = 0;
    let most = 0;
    let at = start;
    for (let t = start; Math.abs(t - start) < Math.abs(end - start); t += step) {
      total += tube(t) - 0.4;
      if (total > most) [most, at] = [total, t];
      // A clear gap is the end; anything after it is background.
      else if (most - total > 0.04 * reach) break;
    }
    return at;
  };
  const middle = a + w / 2;
  const point = (t) => [
    mouth[0] - uy * middle + ux * t * reach,
    mouth[1] + ux * middle + uy * t * reach,
  ];
  const foot = follow(0.9, 2.1);
  // The player's lips hide part of the tube, so this may stop at the mouth.
  const crown = follow(0, -0.6);
  // The foot always reaches past the right hand.
  if (foot < 1.08) return null;
  return { crown: point(crown), foot: point(foot), score: best.score };
}
