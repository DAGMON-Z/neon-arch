// Neon Arch: kitty's cursor trail in VS Code, for the same typing feel as
// Neovim in kitty (see docs/19-vscode.md).
//
// kitty.conf has:  cursor_trail 3   cursor_trail_decay 0.1 0.4
// When the cursor jumps (a click, a new line, Ctrl+End...), a "smear" in the
// cursor's color stretches from the old place to the new one and shrinks into
// the cursor. The corners in front catch up fast (0.1 s), the ones behind
// slowly (0.4 s), exactly like kitty. Small moves (typing, one arrow press)
// get no trail, like kitty (it starts at a jump of more than 2 characters).
// Loaded into VS Code's window by /usr/local/bin/vscode-neon-glow.

(function () {
  const FAST = 0.1, SLOW = 0.4; // seconds: cursor_trail_decay
  const START = 2;              // characters: kitty's cursor_trail_start_threshold

  const canvas = document.createElement("canvas");
  canvas.id = "neon-arch-cursor-trail";
  canvas.style.cssText = "position:fixed;inset:0;pointer-events:none;z-index:2000";
  const ctx = canvas.getContext("2d");
  let corners = null; // the trail's 4 corners now: [x, y] each
  let last = null;    // the cursor's rectangle in the previous frame
  let then = 0;

  function fit() {
    const r = window.devicePixelRatio || 1;
    canvas.width = innerWidth * r;
    canvas.height = innerHeight * r;
    ctx.setTransform(r, 0, 0, r, 0, 0);
  }

  // The cursor of the editor you're typing in
  function cursor() {
    const el = document.querySelector(".monaco-editor.focused .cursors-layer .cursor");
    if (!el) return null;
    const b = el.getBoundingClientRect();
    if (!b.height) return null;
    return { x: b.left, y: b.top, w: Math.max(b.width, 2), h: b.height, color: getComputedStyle(el).backgroundColor, el };
  }

  // A character's width, to know what counts as a jump
  function charWidth(el) {
    const lines = el.closest(".monaco-editor")?.querySelector(".view-lines");
    const size = lines ? parseFloat(getComputedStyle(lines).fontSize) : 14;
    return size * 0.6;
  }

  function cornersOf(c) {
    return [[c.x, c.y], [c.x + c.w, c.y], [c.x + c.w, c.y + c.h], [c.x, c.y + c.h]];
  }

  function frame(now) {
    const dt = Math.min((now - then) / 1000 || 0, 0.05);
    then = now;
    const c = cursor();
    ctx.clearRect(0, 0, innerWidth, innerHeight);
    if (!c) {
      corners = null;
      last = null;
      requestAnimationFrame(frame);
      return;
    }
    const target = cornersOf(c);
    if (last && corners) {
      const jump = Math.hypot(c.x - last.x, c.y - last.y);
      if (jump > 0 && jump <= START * charWidth(c.el) && Math.abs(c.y - last.y) < 1) corners = target; // a small move: no trail
    }
    if (!corners) corners = target;
    // Move each corner toward the cursor: the ones in front fast, behind slowly
    const cx = c.x + c.w / 2, cy = c.y + c.h / 2;
    let px = 0, py = 0;
    corners.forEach(([x, y]) => { px += x / 4; py += y / 4; });
    const dx = cx - px, dy = cy - py; // where the trail is heading
    let moving = false;
    corners = corners.map(([x, y], i) => {
      const [tx, ty] = target[i];
      const ahead = (tx - cx) * dx + (ty - cy) * dy > 0;
      const k = 1 - Math.exp(-dt / (ahead ? FAST : SLOW) * 3);
      const nx = x + (tx - x) * k, ny = y + (ty - y) * k;
      if (Math.abs(tx - nx) > 0.5 || Math.abs(ty - ny) > 0.5) moving = true;
      return [nx, ny];
    });
    if (moving) {
      // Draw the outline around the old corners and the cursor (a convex hull)
      const pts = hull(corners.concat(target));
      ctx.beginPath();
      pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
      ctx.closePath();
      ctx.fillStyle = c.color || "#c0caf5";
      ctx.globalAlpha = 0.75;
      ctx.fill();
      ctx.globalAlpha = 1;
    } else {
      corners = target;
    }
    last = c;
    requestAnimationFrame(frame);
  }

  // Smallest shape around the points (monotone chain)
  function hull(p) {
    p = p.slice().sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    const cross = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    const lower = [], upper = [];
    for (const q of p) { while (lower.length >= 2 && cross(lower[lower.length - 2], lower[lower.length - 1], q) <= 0) lower.pop(); lower.push(q); }
    for (const q of p.reverse()) { while (upper.length >= 2 && cross(upper[upper.length - 2], upper[upper.length - 1], q) <= 0) upper.pop(); upper.push(q); }
    return lower.slice(0, -1).concat(upper.slice(0, -1));
  }

  function start() {
    document.body.appendChild(canvas);
    fit();
    addEventListener("resize", fit);
    requestAnimationFrame(frame);
  }
  if (document.body) start();
  else addEventListener("DOMContentLoaded", start);
})();
