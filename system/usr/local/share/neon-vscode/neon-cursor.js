// Neon Arch: kitty's cursor trail in VS Code, for the same typing feel as
// Neovim in kitty (see docs/19-vscode.md).
//
// Like kitty (kitty.conf: cursor_trail 3, cursor_trail_decay 0.1 0.4):
// - the cursor itself jumps straight to its new place (VS Code's own gliding
//   cursor is turned off in the settings), and a trail does the motion
// - the trail is the cursor's 4 corners: each one slides from the old place
//   to the new one. Corners in front arrive in 0.1 s, corners behind in 0.4 s,
//   so the cursor stretches into a thin streak and snaps back
// - only jumps of more than 2 characters or 2 lines get a trail (kitty's
//   cursor_trail_start_threshold): typing and single arrow presses don't
// Loaded into VS Code's window by /usr/local/bin/vscode-neon-glow.

(function () {
  const FAST = 0.1, SLOW = 0.4; // seconds: cursor_trail_decay
  const START = 2;              // characters / lines: cursor_trail_start_threshold
  const MIN = 4;                // pixels: a trail shorter than this isn't drawn

  const canvas = document.createElement("canvas");
  canvas.id = "neon-arch-cursor-trail";
  canvas.style.cssText = "position:fixed;inset:0;pointer-events:none;z-index:2000";
  const ctx = canvas.getContext("2d");
  let corners = null; // where the trail's 4 corners are now: [x, y] each
  let last = null;    // the cursor in the previous frame
  let then = 0;
  let drawn = false;
  let gone = 0;       // when the cursor disappeared (0 = it's there)
  let active = false; // a trail is running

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
    // x, y: on screen. tx, ty: in the text (VS Code's own numbers for the
    // cursor's place, which don't change when the page scrolls)
    return { x: b.left, y: b.top, w: Math.max(b.width, 2), h: b.height, tx: parseFloat(el.style.left) || 0, ty: parseFloat(el.style.top) || 0, el };
  }

  // Corners in order: top-left, top-right, bottom-right, bottom-left
  function cornersOf(c) {
    return [[c.x, c.y], [c.x + c.w, c.y], [c.x + c.w, c.y + c.h], [c.x, c.y + c.h]];
  }

  function clear() {
    if (drawn) ctx.clearRect(0, 0, innerWidth, innerHeight);
    drawn = false;
  }

  function frame(now) {
    const dt = Math.min((now - then) / 1000 || 0, 0.05);
    then = now;
    const c = cursor();
    if (!c) {
      // VS Code hides the cursor for a few frames during a jump: remember
      // where it was, and forget only after it's been gone for a while
      if (!gone) gone = now;
      if (now - gone > 300) corners = last = null;
      clear();
      return requestAnimationFrame(frame);
    }
    gone = 0;
    const target = cornersOf(c);
    if (!last || !corners) corners = target;
    else if (c.tx !== last.tx || c.ty !== last.ty) {
      // The cursor moved in the text: a trail only for a jump, like kitty.
      // A small move (typing, one arrow press): no trail.
      const font = parseFloat(getComputedStyle(c.el.closest(".monaco-editor")?.querySelector(".view-lines") || c.el).fontSize) || 14;
      const cols = Math.abs(c.tx - last.tx) / (font * 0.6);
      const rows = Math.abs(c.ty - last.ty) / c.h;
      if (cols <= START && rows <= START) corners = target;
    } else if ((c.x !== last.x || c.y !== last.y) && !active) {
      // Only the page scrolled (smooth scrolling slides it over a few
      // frames): the cursor moves with the text, no smear. A trail that's
      // already running (after a jump) keeps going on the screen, like kitty.
      corners = target;
    }
    last = c;

    // Slide each corner toward the cursor: in front fast, behind slowly
    let mx = 0, my = 0;
    corners.forEach(([x, y]) => { mx += x / 4; my += y / 4; });
    const dx = c.x + c.w / 2 - mx, dy = c.y + c.h / 2 - my; // the direction of travel
    let moving = false;
    corners = corners.map(([x, y], i) => {
      const [tx, ty] = target[i];
      const ahead = (tx - (c.x + c.w / 2)) * dx + (ty - (c.y + c.h / 2)) * dy > 0;
      const k = 1 - Math.exp((-4.6 * dt) / (ahead ? FAST : SLOW)); // 99% there after FAST / SLOW
      const nx = x + (tx - x) * k, ny = y + (ty - y) * k;
      // Like kitty, only a trail that reaches outside the cursor is drawn:
      // VS Code nudges the cursor by a pixel when it redraws a line, and
      // drawing for that would put a second, non-blinking cursor on top
      if (Math.hypot(tx - nx, ty - ny) > MIN) moving = true;
      return [nx, ny];
    });

    active = moving;
    clear();
    if (moving) {
      ctx.beginPath();
      corners.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
      ctx.closePath();
      ctx.fillStyle = getComputedStyle(c.el).backgroundColor || "#c0caf5";
      ctx.fill();
      drawn = true;
    } else {
      corners = target;
    }
    requestAnimationFrame(frame);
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
