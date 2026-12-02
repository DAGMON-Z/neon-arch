-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua

-- VS Code style shortcuts, so Neovim feels familiar.
-- The normal Neovim keys still work too (u = undo, Ctrl+R = redo, y = copy...).
-- Modes: "n" normal, "i" typing (insert), "v" selection (visual).
local map = vim.keymap.set

-- Undo / redo. Ctrl+Z would otherwise pause Neovim and drop you to the shell.
-- Save with Ctrl+S while typing, and keep typing (LazyVim's version pressed Esc)
map("i", "<C-s>", "<Cmd>write<CR>", { desc = "Save File" })

map("n", "<C-z>", "u", { desc = "Undo" })
map("i", "<C-z>", "<Cmd>undo<CR>", { desc = "Undo" })
map("v", "<C-z>", "<Esc>u", { desc = "Undo" })
map({ "n", "i" }, "<C-S-z>", "<Cmd>redo<CR>", { desc = "Redo" })
map({ "n", "i" }, "<C-y>", "<Cmd>redo<CR>", { desc = "Redo" })

-- Select all. <C-g> switches to Select mode, so typing replaces everything.
map({ "n", "i", "v" }, "<C-a>", "<Esc>ggVG<C-g>", { desc = "Select all" })

-- Copy / cut / paste with the system clipboard (the "+ register).
-- With nothing selected, copy and cut take the whole line, like VS Code.
map("v", "<C-c>", '"+y', { desc = "Copy" })
map("n", "<C-c>", '"+yy', { desc = "Copy line" })
map("v", "<C-x>", '"+d', { desc = "Cut" })
map("n", "<C-x>", '"+dd', { desc = "Cut line" })
map("n", "<C-v>", '"+P', { desc = "Paste" })
map("v", "<C-v>", '"_d"+P', { desc = "Paste over selection" })
map("i", "<C-v>", "<C-r><C-o>+", { desc = "Paste" })

-- Select with Shift + arrows: handled by the keymodel and selectmode settings
-- in options.lua, which work like VS Code (typing replaces the selection).

-- Move lines with Alt + Up/Down
map("n", "<A-Up>", "<A-k>", { remap = true, desc = "Move line up" })
map("n", "<A-Down>", "<A-j>", { remap = true, desc = "Move line down" })
map("i", "<A-Up>", "<Esc><A-k>gi", { remap = true, desc = "Move line up" })
map("i", "<A-Down>", "<Esc><A-j>gi", { remap = true, desc = "Move line down" })
map("v", "<A-Up>", "<A-k>", { remap = true, desc = "Move selection up" })
map("v", "<A-Down>", "<A-j>", { remap = true, desc = "Move selection down" })

-- Copy the line up/down with Shift + Alt + Up/Down
map("n", "<S-A-Down>", "<Cmd>t.<CR>", { desc = "Copy line down" })
map("n", "<S-A-Up>", "<Cmd>t-1<CR>", { desc = "Copy line up" })
map("i", "<S-A-Down>", "<Cmd>t.<CR>", { desc = "Copy line down" })
map("i", "<S-A-Up>", "<Cmd>t-1<CR>", { desc = "Copy line up" })
map("v", "<S-A-Down>", ":t'><CR>gv", { silent = true, desc = "Copy selection down" })
map("v", "<S-A-Up>", ":t'<-1<CR>gv", { silent = true, desc = "Copy selection up" })

-- Comment / uncomment with Ctrl + /
map("n", "<C-/>", "gcc", { remap = true, desc = "Toggle comment" })
map("v", "<C-/>", "gcgv", { remap = true, desc = "Toggle comment" })
map("i", "<C-/>", "<Esc>gcca", { remap = true, desc = "Toggle comment" })

-- Terminal with Ctrl + ` (like VS Code), since Ctrl + / is now comment
map({ "n", "t" }, "<C-`>", function()
  Snacks.terminal.focus(nil, { cwd = LazyVim.root() })
end, { desc = "Toggle terminal" })

-- Run the sample tests with F5: save, then run (works while typing too)
local function run_tests()
  require("stay_insert").pause() -- back to typing after closing the results
  vim.cmd("stopinsert")
  vim.cmd("silent! write")
  vim.cmd("CompetiTest run")
end
map({ "n", "i", "v" }, "<F5>", run_tests, { desc = "Save and run sample tests" })

-- Run the code normally with F6: save, compile, and run it in a terminal where
-- you type the input yourself. Press any key at the end to close the terminal.
local function run_command()
  local file = vim.fn.expand("%:t")     -- name.cpp
  local name = vim.fn.expand("%:t:r")   -- name
  local q = vim.fn.shellescape
  -- Small headers that make output appear right away (see ~/.config/nvim/runner)
  local runner = vim.fn.stdpath("config") .. "/runner/"
  local build = {
    -- the compiled program goes in "cph files", next to the test files
    -- plain g++ / gcc like VS Code's Code Runner (no -O2), so the program
    -- behaves the same as there
    cpp = "mkdir -p 'cph files' && g++ -include " .. q(runner .. "flush.hpp") .. " " .. q(file) .. " -o " .. q("cph files/" .. name),
    c = "mkdir -p 'cph files' && gcc -include " .. q(runner .. "flush.h") .. " " .. q(file) .. " -o " .. q("cph files/" .. name),
    java = "javac -d 'cph files' " .. q(file),
  }
  local run = {
    cpp = q("./cph files/" .. name),
    c = q("./cph files/" .. name),
    java = "java -cp 'cph files' " .. q(name),
    python = "python3 -u " .. q(file), -- -u: print output right away
  }
  local ft = vim.bo.filetype
  if not run[ft] then
    return nil
  end
  local lines = {}
  if build[ft] then
    table.insert(lines, build[ft] .. [[ || { echo; echo '--- compile errors above: fix them and press F6 again. Any key closes ---'; read -rsn1; exit; }]])
  end
  table.insert(lines, [[echo '--- running: type the input (Ctrl+D = end of input) ---']])
  table.insert(lines, run[ft])
  table.insert(lines, [[code=$?; echo]])
  table.insert(lines, [[if [ $code -eq 0 ]; then echo '--- finished: press any key to close ---'; ]]
    .. [[else echo "--- stopped with exit code $code (139 = crash, e.g. out of bounds; 136 = division by zero). Any key closes ---"; fi]])
  table.insert(lines, "read -rsn1")
  return table.concat(lines, "\n")
end

local function run_code()
  require("stay_insert").pause() -- back to typing after the program finishes
  vim.cmd("stopinsert")
  vim.cmd("silent! write")
  local cmd = run_command()
  if not cmd then
    vim.notify("F6 can run C, C++, Java and Python files", vim.log.levels.WARN)
    return
  end
  -- Run it with bash: the "press any key" part (read -rsn1) is bash syntax,
  -- and Neovim's own shell may be zsh, which doesn't understand it
  -- Open it a moment later: stopinsert only takes effect after this function
  -- ends, and it would otherwise stop the terminal from taking your input
  local cwd = vim.fn.expand("%:p:h")
  vim.schedule(function()
    Snacks.terminal.open({ "bash", "-c", cmd }, { cwd = cwd, auto_close = true, start_insert = true, auto_insert = true })
  end)
end
map({ "n", "i", "v" }, "<F6>", run_code, { desc = "Save, compile and run" })

-- F7: save and submit with the CPH Submit browser extension (see lua/cp/server.lua)
map({ "n", "i", "v" }, "<F7>", function()
  require("cp.server").submit()
end, { desc = "Submit (CPH Submit)" })

-- Find with Ctrl + F
map("n", "<C-f>", "/", { desc = "Find" })

-- Delete the previous word with Ctrl + Backspace
map("i", "<C-BS>", "<C-w>", { desc = "Delete word" })
map("i", "<C-H>", "<C-w>", { desc = "Delete word" }) -- some terminals send this for Ctrl+Backspace

-- Tab / Shift + Tab like VS Code: indent / unindent, keeping the selection.
-- (While typing, Tab still inserts indentation as usual.)
map("n", "<Tab>", ">>", { desc = "Indent line" })
map("n", "<S-Tab>", "<<", { desc = "Unindent line" })
map("i", "<S-Tab>", "<C-d>", { desc = "Unindent line" })
map("x", "<Tab>", ">gv", { desc = "Indent" })
map("x", "<S-Tab>", "<gv", { desc = "Unindent" })
-- Selections made with Shift + arrows are "Select mode": indent, then select again
map("s", "<Tab>", "<C-o>>gv<C-g>", { desc = "Indent" })
map("s", "<S-Tab>", "<C-o><gv<C-g>", { desc = "Unindent" })

-- Ctrl + ] : end of the line. Ctrl + [ : beginning of the line (the first
-- character that isn't a space). kitty sends Ctrl + [ differently from Esc
-- (see kitty.conf), so Esc still works as usual.
local function line_keys(lhs_end, lhs_start)
  map({ "n", "o" }, lhs_end, "$", { desc = "End of line" })
  map("x", lhs_end, "g_", { desc = "End of line" })
  map("i", lhs_end, "<End>", { desc = "End of line" })
  map({ "n", "x", "o" }, lhs_start, "^", { desc = "Beginning of line" })
  map("i", lhs_start, "<Cmd>normal! ^<CR>", { desc = "Beginning of line" })
end
line_keys("<C-]>", "<C-[>")
line_keys("<C-د>", "<C-ج>") -- the same keys with the Arabic layout

--------------------------------------------------------------------------
-- More VS Code shortcuts. The kitty terminal passes the Ctrl + Shift ones
-- to Neovim (see kitty.conf: "keys for Neovim").
--------------------------------------------------------------------------

-- Competitive Programming Helper (CPH) and Code Runner keys
map({ "n", "i", "v" }, "<C-M-b>", run_tests, { desc = "Run test cases (CPH)" })
map({ "n", "i", "v" }, "<C-M-n>", run_code, { desc = "Run code (Code Runner)" })
map({ "n", "i", "v" }, "<C-M-d>", "<Cmd>CompetiTest show_ui<CR>", { desc = "Show test results again" })
map({ "n", "i", "v" }, "<C-M-s>", function()
  require("cp.server").submit()
end, { desc = "Submit (CPH Submit)" })
-- Stop the running program (Code Runner's Ctrl + Alt + M): like Ctrl + C
map("t", "<C-M-m>", "<C-c>", { desc = "Stop the program" })

-- Space C c: run the sample tests again with bug checks turned on (reading
-- past the end of an array, int overflow, vector index out of range). VS Code
-- doesn't have this: use it when a test fails and the code looks right.
local function check_bugs()
  vim.cmd("stopinsert")
  vim.cmd("silent! write")
  local dir, file, name = vim.fn.expand("%:p:h"), vim.fn.expand("%:t"), vim.fn.expand("%:t:r")
  if vim.bo.filetype ~= "cpp" then
    vim.notify("Space C c checks C++ files", vim.log.levels.WARN)
    return
  end
  local q = vim.fn.shellescape
  local bin = q("cph files/" .. name .. ".check")
  local cmd = table.concat({
    "mkdir -p 'cph files' && g++ -g -fno-omit-frame-pointer -fsanitize=address,undefined -D_GLIBCXX_DEBUG -D DEBUG -D CPH "
      .. q(file) .. " -o " .. bin .. " || { echo; echo '--- compile errors above. Any key closes ---'; read -rsn1; exit; }",
    "found=0; bad=0",
    "for f in " .. q("cph files/" .. name) .. "_input*.txt; do [ -e \"$f\" ] || continue; found=1",
    "  echo \"--- ${f#cph files/} ---\"",
    "  if ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=print_stacktrace=1 " .. bin .. " < \"$f\" > /dev/null 2> 'cph files/.check.err' && ! grep -q 'runtime error' 'cph files/.check.err'; then echo 'no bugs found'",
    "  else bad=1; grep -E 'runtime error|ERROR: AddressSanitizer|SUMMARY|^    #0 ' 'cph files/.check.err' | head -6; fi",
    "done",
    "rm -f " .. bin .. " 'cph files/.check.err'",
    "[ $found = 0 ] && echo 'No test cases found for this file.'",
    "echo; [ $bad = 1 ] && echo '--- a bug was found: see the line number (file.cpp:LINE) above. Any key closes ---' || echo '--- all clean. Any key closes ---'",
    "read -rsn1",
  }, "\n")
  vim.schedule(function()
    Snacks.terminal.open({ "bash", "-c", cmd }, { cwd = dir, auto_close = true, start_insert = true, auto_insert = true })
  end)
end
map("n", "<leader>Cc", check_bugs, { desc = "Check for hidden bugs" })

-- Files, commands and the sidebar
map({ "n", "i", "v" }, "<C-p>", function() Snacks.picker.files() end, { desc = "Go to file" })
map({ "n", "i", "v" }, "<C-S-p>", function() Snacks.picker.commands() end, { desc = "Command palette" })
map({ "n", "i", "v" }, "<C-b>", function() Snacks.explorer() end, { desc = "Toggle sidebar" })
map({ "n", "i", "v" }, "<C-S-e>", function() Snacks.explorer() end, { desc = "Explorer" })
map({ "n", "i", "v" }, "<C-S-f>", function() Snacks.picker.grep() end, { desc = "Search in files" })
map({ "n", "i", "v" }, "<C-S-o>", function() Snacks.picker.lsp_symbols() end, { desc = "Go to symbol" })

-- Tabs (the open files at the top)
map({ "n", "i" }, "<C-w>", function() Snacks.bufdelete() end, { desc = "Close tab" })
map({ "n", "i" }, "<C-Tab>", "<Cmd>bnext<CR>", { desc = "Next tab" })
map({ "n", "i" }, "<C-S-Tab>", "<Cmd>bprevious<CR>", { desc = "Previous tab" })
map({ "n", "i" }, "<C-PageDown>", "<Cmd>bnext<CR>", { desc = "Next tab" })
map({ "n", "i" }, "<C-PageUp>", "<Cmd>bprevious<CR>", { desc = "Previous tab" })

-- Find, replace, go to line
map("i", "<C-f>", "<Esc>/", { desc = "Find" })
map({ "n", "i" }, "<F3>", "<Cmd>normal! n<CR>", { desc = "Next match" })
map({ "n", "i" }, "<S-F3>", "<Cmd>normal! N<CR>", { desc = "Previous match" })
map({ "n", "i", "v" }, "<C-h>", function()
  require("grug-far").open({ prefills = { paths = vim.fn.expand("%") } })
end, { desc = "Replace" })
map({ "n", "i", "v" }, "<C-g>", function()
  vim.ui.input({ prompt = "Go to line: " }, function(n)
    n = tonumber(n)
    if n then
      vim.api.nvim_win_set_cursor(0, { math.max(1, math.min(n, vim.api.nvim_buf_line_count(0))), 0 })
      vim.cmd("normal! ^")
    end
  end)
end, { desc = "Go to line" })

-- Lines
map({ "n", "i" }, "<C-S-k>", "<Cmd>delete _<CR>", { desc = "Delete line" })
map("v", "<C-S-k>", '"_d', { desc = "Delete lines" })
map("n", "<C-l>", "V", { desc = "Select line" })
map("i", "<C-l>", "<Esc>V", { desc = "Select line" })
map("v", "<C-l>", "j", { desc = "Select next line too" })
map({ "n", "i" }, "<C-CR>", "<Cmd>normal! o<CR><Cmd>startinsert!<CR>", { desc = "New line below" })
map({ "n", "i" }, "<C-S-CR>", "<Cmd>normal! O<CR><Cmd>startinsert!<CR>", { desc = "New line above" })
map("i", "<C-Del>", "<C-o>dw", { desc = "Delete next word" })

-- Home: first character of the line, press again for the very start
local function smart_home()
  local col = vim.fn.col(".")
  local first = vim.fn.indent(".") + 1
  vim.fn.cursor(vim.fn.line("."), col == first and 1 or first)
end
map({ "n", "i" }, "<Home>", smart_home, { desc = "Beginning of line" })

-- Code: rename, go to definition, quick fix, format, fold
map({ "n", "i" }, "<F2>", vim.lsp.buf.rename, { desc = "Rename" })
map({ "n", "i" }, "<F12>", vim.lsp.buf.definition, { desc = "Go to definition" })
map({ "n", "i" }, "<S-F12>", function() Snacks.picker.lsp_references() end, { desc = "Find references" })
map({ "n", "i", "v" }, "<C-.>", vim.lsp.buf.code_action, { desc = "Quick fix" })
map({ "n", "i", "v" }, "<S-M-f>", function() LazyVim.format({ force = true }) end, { desc = "Format document" })
map({ "n", "i" }, "<C-S-[>", "<Cmd>normal! zc<CR>", { desc = "Fold" })
map({ "n", "i" }, "<C-S-]>", "<Cmd>normal! zo<CR>", { desc = "Unfold" })

-- A new terminal with Ctrl + Shift + `
map({ "n", "i", "t" }, "<C-S-`>", function()
  Snacks.terminal.open(nil, { cwd = vim.fn.expand("%:p:h") })
end, { desc = "New terminal" })

-- Arabic layout: Ctrl + an Arabic letter works like Ctrl + the English letter
-- on that key, so the shortcuts above also work while typing Arabic
require("arabic_keys").map_ctrl_keys()
