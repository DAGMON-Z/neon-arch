-- Multiple cursors, like VS Code:
--   Ctrl + D              select the word, press again to add the next match
--   Ctrl + Shift + L      add a cursor on every match
--   Ctrl + Alt + Up/Down  add a cursor on the line above / below
--   Esc                   back to one cursor
-- With several cursors, type as usual: every cursor types the same thing.
return {
  {
    "jake-stewart/multicursor.nvim",
    branch = "1.0",
    event = "VeryLazy",
    config = function()
      local mc = require("multicursor-nvim")
      mc.setup()
      local map = vim.keymap.set

      -- Ctrl + D: the first press selects the word under the cursor, the
      -- next ones add a cursor (with a selection) on the next match
      map("i", "<C-d>", "<Esc>lviw", { desc = "Select word" })
      map("n", "<C-d>", "viw", { desc = "Select word" })
      map("x", "<C-d>", function() mc.matchAddCursor(1) end, { desc = "Add next match" })
      map("s", "<C-d>", "<C-g><Cmd>lua require('multicursor-nvim').matchAddCursor(1)<CR>", { desc = "Add next match" })
      map({ "n", "x" }, "<C-S-l>", mc.matchAllAddCursors, { desc = "Select all matches" })
      map("i", "<C-S-l>", "<Esc>lviw<Cmd>lua require('multicursor-nvim').matchAllAddCursors()<CR>", { desc = "Select all matches" })
      map({ "n", "x" }, "<C-M-Up>", function() mc.lineAddCursor(-1) end, { desc = "Add cursor above" })
      map({ "n", "x" }, "<C-M-Down>", function() mc.lineAddCursor(1) end, { desc = "Add cursor below" })
      map("i", "<C-M-Up>", "<Esc><Cmd>lua require('multicursor-nvim').lineAddCursor(-1)<CR>a", { desc = "Add cursor above" })
      map("i", "<C-M-Down>", "<Esc><Cmd>lua require('multicursor-nvim').lineAddCursor(1)<CR>a", { desc = "Add cursor below" })

      -- While there are several cursors: typing a letter on a selection
      -- replaces it on every cursor (like VS Code), Esc goes back to one cursor
      mc.addKeymapLayer(function(layer)
        layer("n", "<Esc>", mc.clearCursors)
      end)
    end,
  },
}
