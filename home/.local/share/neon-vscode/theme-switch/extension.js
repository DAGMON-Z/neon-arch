// Neon Arch Theme Switch: Ctrl+Alt+T (or the button in the status bar)
// switches VS Code between Tokyo Night and SynthWave '84 (with its glow).
const vscode = require("vscode");

function activate(context) {
  const button = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 1000);
  button.command = "neonArch.switchTheme";

  // The button shows which theme is on
  function show() {
    const now = vscode.workspace.getConfiguration("workbench").get("colorTheme");
    const synth = /synthwave/i.test(now || "");
    button.text = synth ? "$(sparkle) Synthwave" : "$(color-mode) Tokyo Night";
    button.tooltip = "Switch theme (Ctrl+Alt+T)";
    button.show();
  }

  const command = vscode.commands.registerCommand("neonArch.switchTheme", async () => {
    const themes = vscode.workspace.getConfiguration("neonArch").get("themes") || [];
    const workbench = vscode.workspace.getConfiguration("workbench");
    const now = workbench.get("colorTheme");
    const next = themes[(themes.indexOf(now) + 1) % themes.length] || themes[0];
    if (next) await workbench.update("colorTheme", next, vscode.ConfigurationTarget.Global);
  });

  context.subscriptions.push(
    button,
    command,
    vscode.workspace.onDidChangeConfiguration((e) => {
      if (e.affectsConfiguration("workbench.colorTheme")) show();
    })
  );
  show();
}

function deactivate() {}

module.exports = { activate, deactivate };
