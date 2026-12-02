// Neon Arch: makes the SynthWave '84 theme glow in VS Code.
//
// VS Code can't add a glow with a setting, so this small script is added to
// VS Code's own window (workbench.html) by /usr/local/bin/vscode-neon-glow,
// which runs again by itself after every VS Code update (pacman hook).
// It only does something while the SynthWave '84 theme is on: with Tokyo
// Night or any other theme it removes the glow.

(function () {
  // SynthWave '84 colors that glow: red, yellow, green, cyan, pink, orange
  const GLOW = ["#fe4450", "#fede5d", "#72f1b8", "#36f9f6", "#ff7edb", "#ff8b39"];
  const ID = "neon-arch-glow";

  function update() {
    // VS Code puts the colors of the code in <style class="vscode-tokens-styles">
    // as rules like ".mtk7 { color: #fede5d; }"
    const tokens = document.querySelector(".vscode-tokens-styles");
    const text = tokens ? tokens.textContent.toLowerCase() : "";
    let css = "";
    // SynthWave '84 is on when its colors are there
    if (text.includes("#fede5d") && text.includes("#36f9f6") && text.includes("#fe4450")) {
      const rule = /\.mtk(\d+)\s*\{\s*color:\s*(#[0-9a-f]{6})/g;
      let m;
      while ((m = rule.exec(text))) {
        if (GLOW.includes(m[2])) {
          css += `.monaco-editor .mtk${m[1]} { text-shadow: 0 0 2px #000c, 0 0 5px ${m[2]}, 0 0 11px ${m[2]}aa; }\n`;
        }
      }
      // a glowing pink cursor and current tab
      css += ".monaco-editor .cursor { box-shadow: 0 0 6px #ff7edb, 0 0 14px #ff7edb88; }\n";
      css += ".tab.active { box-shadow: inset 0 -2px 0 #ff7edb, 0 0 12px #ff7edb33; }\n";
    }
    let el = document.getElementById(ID);
    if (!el) {
      el = document.createElement("style");
      el.id = ID;
      document.head.appendChild(el);
    }
    if (el.textContent !== css) el.textContent = css;
  }

  // Run again whenever VS Code changes its styles (switching theme, opening
  // files). Writing only when something changed stops it from looping.
  new MutationObserver(update).observe(document.head, { childList: true, subtree: true, characterData: true });
  update();
})();
