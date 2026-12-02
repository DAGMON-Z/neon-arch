# 9. Neovim with LazyVim

**Neovim** is a keyboard-driven code editor. **LazyVim** is a ready-made Neovim
setup with file search, completion and syntax colors already configured.
(In this setup, autocomplete is turned off on purpose. See
[below](#autocomplete-is-off-on-purpose).)

Config: `~/.config/nvim/` (started from the
[LazyVim starter](https://github.com/LazyVim/starter))

## My changes to the starter

| File | Change |
| --- | --- |
| `lua/config/lazy.lua` | Turns on LazyVim's clangd extra for C and C++ |
| `lua/config/options.lua` | Relative line numbers, and no reformatting when saving |
| `lua/plugins/colorscheme.lua` | tokyonight, "night" style |
| `lua/plugins/cpp.lua` | Uses the system `clangd` instead of downloading another copy |
| `~/.config/clangd/config.yaml` | Treats single `.cpp` files as C++20, and doesn't complain about arrays sized at run time (`int a[n];`, `int a[n] = {};`), which g++ accepts |
| `lua/plugins/competitest.lua` | Receives problems from the browser and runs sample tests ([below](#get-problems-from-brave-competitive-companion)) |
| `templates/cp.cpp` | The starting code for every received problem |
| `lua/arabic_keys.lua` | Makes Neovim work with the Arabic layout ([below](#arabic-keyboard-layout)) |
| `lua/cp/server.lua` | Talks to the browser extensions on port 27121: receives problems and submits with `F7` ([below](#submit-with-f7-cph-submit)) |
| `lua/plugins/no-autocomplete.lua` | Turns off autocomplete popups, for practice ([below](#autocomplete-is-off-on-purpose)) |

## First start

The first time you run `nvim`, it downloads its plugins. That needs internet and
takes a minute. It also needs these packages, which `install.sh` installs:

- `git`: downloads plugins
- `tree-sitter-cli` and `gcc`: build the parsers for syntax colors
- `unzip`: unpacks tools that LazyVim's tool installer, Mason, downloads
- `ripgrep`, `fd` and `fzf`: fast searching
- `clang`: provides `clangd`, the C++ language server
- `gdb`: the debugger (see below)

## C++ for competitive programming

`#include <bits/stdc++.h>` works because `clangd` uses GCC's standard library
headers. `~/.config/clangd/config.yaml` adds `-std=c++20` for single files, so
there's no project setup.

Try it:

```bash
mkdir -p ~/cp && cd ~/cp && nvim a.cpp
```

**The quick way:** press **`F6`**. It saves, compiles like VS Code's Code Runner (plain `g++`)
and runs your program in a terminal at the bottom. Type the input and press
Enter: the answers appear right away, line by line. When the program ends,
press any key to close the terminal. `F6` also runs C, Java and Python files.

- **Answers appear right away**, even with fast I/O (`cin.tie(0)` and `'\n'`
  instead of `endl`). Normally fast I/O keeps all output until the program
  ends, which looks like nothing is happening while you type. F6 adds a small
  header when compiling (`-include ~/.config/nvim/runner/flush.hpp`) that
  prints every output immediately. It's only for F6: your code, `F5` and
  submissions are unchanged.
- **If the program crashes**, F6 says so with its exit code: `139` is a crash
  such as reading outside an array, `136` is a division by zero.
- **Compile errors** are shown, with a reminder to fix them and press F6 again.
- `Ctrl + D` means "end of input". You only need it when your program reads
  until the input ends, such as `while (cin >> x)`.

**By hand:** press `` Ctrl + ` `` to open a terminal, then:

```bash
g++ -std=c++20 -O2 -Wall a.cpp -o a && ./a
```

## Competitive programming: compile, test, debug

### Autocomplete is off on purpose

**Autocomplete is turned off in this setup, to learn better.** Suggestions
don't pop up while you type, and no grey text guesses the rest of the line. In
contests and interviews you have to remember function names, headers and
syntax yourself, so practising without help builds that memory much faster.

What still works:

- **Error checking:** `clangd` still underlines mistakes, so you learn from them
  right away.
- **`Ctrl + Space`:** shows suggestions **on purpose**, when you're really
  stuck. Try to remember first!
- **`K`:** shows the documentation of the function under the cursor.

To turn autocomplete back on, delete
`~/.config/nvim/lua/plugins/no-autocomplete.lua` and restart Neovim.

### Saving doesn't change your code

LazyVim normally runs a **formatter** (`clang-format`) every time you save. It
rearranges your code into its own style: for example, it splits a long
`#define` over several lines with `\` at the ends, and moves `{` up next to
`int main()`. That's confusing while learning, so it's turned off with
`vim.g.autoformat = false` in `lua/config/options.lua`.

- **`Space c f`**: format the file on purpose, when you want it tidied.
- **`Space u f`**: turn format-on-save back on (or off) for now.


### Get problems from Brave (Competitive Companion)

The fastest way: one click in the browser creates the `.cpp` file **and** all
the sample tests. Two pieces work together:

- **[Competitive Companion](https://chromewebstore.google.com/detail/competitive-companion/cjnmckjndlpiamhfimnnjmnckgghkjbl)**,
  a browser extension (Brave, Chrome, Firefox). It reads the problem page and
  sends the problem to your computer.
- **[competitest.nvim](https://github.com/xeluxee/competitest.nvim)**, a Neovim
  plugin (already in this setup). It receives the problem on port 27121, the
  port Competitive Companion sends to.

**One-time setup:** install Competitive Companion from the link above. A green
plus icon appears in Brave's toolbar. Pin it with the puzzle-piece menu so it's
always visible.

**For each problem:**

1. In the terminal, go to the folder for your problems and open Neovim there.
   It starts listening for problems by itself:

   ```bash
   mkdir -p ~/cp/sheet4 && cd ~/cp/sheet4 && nvim
   ```

   - `mkdir -p` creates the folder (and any missing parent folders). If it
     already exists, it does nothing.
   - `cd` goes into it, and `nvim` opens Neovim there.
   - `&&` runs the next command only if the one before it worked.

2. In Brave, open the problem page (Codeforces, AtCoder, CSES, and many more)
   and click the green **+** icon.
3. The file opens in Neovim with the [template](#the-template), and the sample
   tests are saved next to it. No keys and no questions.

Keep Neovim open and click **+** on the next problem: it opens too. On a contest
page, **+** sends the whole contest, and every problem gets its own file.

**Where the files go:** in the folder you opened Neovim in. If that folder isn't
meant for problems, Neovim asks where to save instead, and suggests
`~/cp/<site>/<contest>/`. Press Enter to accept, or type another path. These
count as "not for problems":

- your home folder itself (`~`), which is where Neovim starts if you open it
  from the app menu,
- hidden folders such as `~/.config` and `~/.local`, and everything inside them,
- the standard folders themselves: Desktop, Documents, Downloads, Music,
  Pictures, Videos, Public and Templates (folders *inside* them are fine),
- anything outside your home folder, such as `/tmp`.

> **Two Neovim windows open?** Only one program can listen on a port, so the
> first Neovim you opened receives the problems. If you close it, press
> `Space C r` in another one to make it listen. `Space C s` shows whether the
> current Neovim is listening.
>
> If a problem's file already exists, Neovim asks before replacing it, so your
> code is never overwritten by surprise.

**File names and folders:** each problem is saved under its title only,
without the problem letter, quotes or characters that can't be in file names.
`A. Is It Frequency` becomes `Is It Frequency.cpp`. Everything else goes in a
**`cph files`** folder next to it: the sample tests (`Is It Frequency_input0.txt`,
`Is It Frequency_output0.txt`) and the compiled program from `F5` and `F6`. So
the problem folder only shows your solutions:

```text
~/cp/Codeforces/Round 1000/
├── Is It Frequency.cpp
├── Make It Equal.cpp
└── cph files/
    ├── Is It Frequency_input0.txt
    ├── Is It Frequency_output0.txt
    └── Is It Frequency          (the compiled program)
```

**Auto save:** your code is saved by itself, 1 second after you stop typing,
and when you leave the file, switch to another app or quit Neovim
(`~/.config/nvim/lua/autosave.lua`). Close a problem, open it later, and your
code is there. `Ctrl + S` still works too.

**Test your solution:** press **`F5`** (or `Ctrl + Alt + B`, like VS Code's
CPH, or `Space C t`). Neovim compiles exactly like CPH in VS Code
(`g++ file -D DEBUG -D CPH`, no `-O2`), runs every sample test, and shows the
results in a panel on the right, each test passed or failed with your output
next to the expected output. A test that runs longer than 3 seconds is stopped,
like in CPH. Press `q` to close the results, `Ctrl + Alt + D` to show them again.

**Check for hidden bugs:** `Space C c` runs the tests again with bug checks
(`-fsanitize=address,undefined -D_GLIBCXX_DEBUG`). Reading past the end of an
array (like `arr[i+1]` when `i` is the last index), an `int` that overflows, or
a vector index out of range can print a different answer on each computer,
editor or judge, or even look right. The check names the problem and the line
(`a.cpp:20: runtime error: index 3 out of bounds`). VS Code has no such key:
use it when a test fails and the code looks right, or before submitting.

### VS Code shortcuts

These work like in VS Code (kitty passes the `Ctrl + Shift` ones to Neovim;
see "Keys for Neovim" in `kitty.conf`).

| Keys | Action |
| --- | --- |
| `Ctrl + Alt + B` / `F5` | Run the sample tests (CPH) |
| `Ctrl + Alt + N` / `F6` | Run the code in a terminal, you type the input (Code Runner) |
| `Ctrl + Alt + M` | Stop the running program |
| `Ctrl + Alt + D` | Show the test results again |
| `Ctrl + Alt + S` / `F7` | Submit |
| `Ctrl + S` | Save (auto save also works) |
| `Ctrl + Z` / `Ctrl + Y` | Undo / redo |
| `Ctrl + C` / `X` / `V` | Copy / cut / paste (the whole line when nothing is selected) |
| `Ctrl + A` | Select all |
| `Ctrl + D` | Select the word, again: add the next match (multiple cursors) |
| `Ctrl + Shift + L` | A cursor on every match |
| `Ctrl + Alt + Up / Down` | Add a cursor above / below (`Esc` = one cursor again) |
| `Ctrl + /` | Comment / uncomment |
| `Alt + Up / Down` | Move the line |
| `Shift + Alt + Up / Down` | Copy the line up / down |
| `Ctrl + Shift + K` | Delete the line |
| `Ctrl + L` | Select the line |
| `Ctrl + Enter` / `Ctrl + Shift + Enter` | New line below / above |
| `Tab` / `Shift + Tab` | Indent / unindent |
| `Home` | First character of the line, again: the very start |
| `Ctrl + F` / `F3` / `Shift + F3` | Find / next / previous |
| `Ctrl + H` | Replace |
| `Ctrl + G` | Go to line |
| `Ctrl + P` | Open a file |
| `Ctrl + Shift + P` | Command palette |
| `Ctrl + Shift + F` | Search in all files |
| `Ctrl + B` / `Ctrl + Shift + E` | File sidebar |
| `Ctrl + W` | Close the tab |
| `Ctrl + Tab` / `Ctrl + PageDown / PageUp` | Next / previous tab |
| `` Ctrl + ` `` / `` Ctrl + Shift + ` `` | Terminal / new terminal |
| `F2` | Rename |
| `F12` / `Shift + F12` | Go to definition / find references |
| `Ctrl + .` | Quick fix |
| `Ctrl + Shift + O` | Go to a function |
| `Shift + Alt + F` | Format the file |
| `Ctrl + Shift + [` / `]` | Fold / unfold |
| `Ctrl + Space` | Show suggestions (they don't pop up by themselves, like your VS Code) |

Errors and warnings appear under the code while you type, like VS Code's red
squiggles (clangd).

| Keys | Action |
| --- | --- |
| (nothing) | Problems and contests from the browser arrive by themselves |
| `Space C r` | Make this Neovim listen (only if another one was listening) |
| `Space C s` | Show whether this Neovim is listening |
| `F5`, `Ctrl + Alt + B` or `Space C t` | Save, compile and run all sample tests |
| `Space C c` | Run the tests with bug checks |
| `F6` | Save, compile and run normally: type the input yourself |
| `F7` | Save and submit the solution ([CPH Submit](#submit-with-f7-cph-submit)) |
| `Space C a` | Add your own test |
| `Space C e` | Edit a test |
| `Space C d` | Delete a test |

### Submit with F7 (CPH Submit)

**[CPH Submit](https://chromewebstore.google.com/detail/cph-submit/ekplnobooikgpdbobcciehbhcmlklgnc)**
is a browser extension that submits your solution for you. It works on
**Codeforces** and **CSES**. It was made for CPH, a VS Code extension, and
this setup makes Neovim talk to it the same way CPH does.

**One-time setup:**

1. Install CPH Submit in Brave from the link above.
2. Log in to Codeforces (and CSES, if you use it) in Brave.

**To submit:** press **`F7`** in your solution. Keep Brave open (it can be in
the background). Within a few seconds, Brave opens the problem's submit page,
fills in your code and the language, and clicks Submit. Then you see the
verdict on the page.

Languages it submits as:

| File | Codeforces compiler |
| --- | --- |
| `.cpp` | GNU G++20 13.2 (64 bit) |
| `.c` | GNU GCC C11 5.1.0 |
| `.java` | Java 21 64bit |
| `.py` | PyPy 3.10 (64 bit) |

**How it knows the problem:** when a problem arrives from Competitive
Companion, Neovim remembers its link. For a file you made yourself, F7 asks for
the problem's link once (copy it from Brave's address bar).

> **How it works:** CPH Submit asks `localhost:27121` every 3 seconds whether
> there's something to submit. That's the same port Competitive Companion
> sends problems to, so `~/.config/nvim/lua/cp/server.lua` listens there and
> handles both: problems are passed on to competitest (on port 27122), and F7
> hands your solution to CPH Submit. Only the first Neovim you open listens;
> F7 in other Neovims sends the solution to that one.

> **Nothing happens after F7?** After 10 seconds Neovim warns you. Check that
> Brave is open, CPH Submit is installed and turned on, and you're logged in.
> If you closed the Neovim that was listening, press `Space C r` in the one
> you're using.

### The template

Every received problem starts from `~/.config/nvim/templates/cp.cpp`:

```cpp
#include <bits/stdc++.h>
using namespace std;

#define elgayar ios::sync_with_stdio(0); cin.tie(0); cout.tie(0)
#define endl '\n'

int main()
{
  elgayar;
  
}
```

- `#include <bits/stdc++.h>` includes the whole standard library at once.
- `#define` creates a shortcut: before compiling, the compiler replaces the
  name with the text after it.
- `elgayar` stands for the three fast input/output lines:
  `ios::sync_with_stdio(0)` stops `cin`/`cout` from syncing with C's
  `scanf`/`printf`, and `cin.tie(0)` and `cout.tie(0)` stop them from flushing
  each other before every read. Together they make reading big inputs much
  faster.
- `#define endl '\n'` makes `endl` print a plain newline. The real `endl` also
  *flushes* the output every time, which is slow when printing many lines.

Edit the file to change the starting code for future problems. Files you
already received keep their old code.

### Without the extension

The steps below work for any problem, even without Competitive Companion.

### 1. Put the sample input in a file

Copy the sample input from the problem into `in.txt`, next to your code:

```bash
nvim in.txt
```

### 2. Compile and run like the judge

```bash
g++ -std=c++20 -O2 -Wall a.cpp -o a && ./a < in.txt
```

- `g++` is the C++ compiler.
- `-std=c++20` uses the C++20 standard, which most judges support.
- `-O2` optimizes the program, like most judges do.
- `-Wall` shows warnings about suspicious code. Read them!
- `-o a` names the program `a`.
- `&&` runs the program only if compiling worked.
- `./a < in.txt` runs it, reading `in.txt` as if you typed it.

### 3. When the answer is wrong or it crashes: a debug build

```bash
g++ -std=c++20 -g -O0 -Wall -Wextra -fsanitize=address,undefined a.cpp -o a_dbg && ./a_dbg < in.txt
```

- `-g` keeps line numbers in the program, so errors point to your code.
- `-O0` turns optimization off, so the program runs exactly as written.
- `-Wextra` turns on even more warnings.
- `-fsanitize=address,undefined` adds checks that stop the program at the exact
  line of common bugs: reading outside an array, using freed memory, integer
  overflow, and more.

For example, a loop that goes one step too far, `for (int i = 0; i <= n; i++)`,
stops with a message like this instead of giving a random wrong answer:

```text
Assertion '__n < this->size()' failed.
```

That means "an index was not smaller than the vector's size".

The debug build is slower, so use it to find bugs, not to submit.

### 4. Step through the code with gdb

`gdb` lets you pause the program and look at your variables:

```bash
g++ -std=c++20 -g -O0 a.cpp -o a_gdb
gdb ./a_gdb
```

Then type these commands at the `(gdb)` prompt:

| Command | What it does |
| --- | --- |
| `break 10` | Pause when the program reaches line 10 |
| `run < in.txt` | Start the program, reading `in.txt` as input |
| `next` (or `n`) | Run the current line, then pause again |
| `step` (or `s`) | Like `next`, but go *into* a function call |
| `print sum` (or `p sum`) | Show a variable. Works on vectors too: `p a` |
| `info locals` | Show all variables in the current function |
| `continue` (or `c`) | Run until the next pause point |
| `bt` | After a crash: show which functions led there |
| `quit` (or `q`) | Leave gdb |

Example session:

```text
(gdb) break 10
(gdb) run < in.txt
Breakpoint 1, main () at a.cpp:10
(gdb) p a
$1 = std::vector of length 3, capacity 3 = {1, 2, 3}
(gdb) next
(gdb) p sum
$2 = 6
```

### Java

Java is installed for competitive programming (`jdk-openjdk`, the newest
version). Open a `.java` file and press **`F6`**: it compiles with `javac` and
runs it. Name the file after its class: `public class Main` goes in `Main.java`.

Check it's installed:

```bash
java -version
```

### PC2 contests

Many university and ICPC contests use **PC2** to submit solutions. Your team
gets a **kit** from the contest admin: a folder with `bin/` and `lib/` in it.
PC2 is a Java program, so it needs **Java**. This setup installs it
(`jdk-openjdk`). To install it yourself:

```bash
sudo pacman -S --needed jdk-openjdk
```

- `pacman -S` installs a package, and `--needed` skips it if it's already
  installed.
- `jdk-openjdk` is Java (the newest version). The kit's README asks for Java
  17, but PC2 works with the newest Java too.

**Setup (once per contest):**

1. Unzip the kit to `~/cp/PC2-team-contest`:

   ```bash
   mkdir -p ~/cp && unzip ~/Downloads/PC2-team-contest.zip -d ~/cp
   ```

   - `unzip <file> -d <folder>` extracts the zip into that folder.
   - Check that you now have `~/cp/PC2-team-contest/bin`. If the zip made an
     extra folder level, move things so `bin` and `lib` are directly inside
     `PC2-team-contest`.

2. Set the server address the admin gives you, in `bin/pc2v9.ini`:

   ```bash
   nvim ~/cp/PC2-team-contest/bin/pc2v9.ini
   ```

   Find the `server=` line, for example `server=192.168.1.30:50002`. Keep
   `:50002` at the end unless the admin says otherwise.

3. Connect to the contest Wi-Fi.

**Start PC2:** open the app launcher (click the Arch logo on the bar) and choose
**PC2 Team**, or type `pc2` in a terminal. Log in with the team name and
password from the admin.

The `pc2` command runs the long Java command from the kit's README for you. If
your kit is somewhere else, pass its folder:

```bash
pc2 ~/Desktop/PC2-team-contest
```

The kit's `.bat` files are for Windows. Ignore them.

PC2 looks sharp but a bit smaller than other apps on a 125% or 133% screen.
That's on purpose: Java can't scale by 1.33, and stretching it made it blurry.
See [troubleshooting](11-troubleshooting.md#java-apps-pc2-cant-run-on-wayland).

> **PC2 doesn't open?** Run `pc2` in a terminal to see its messages. "Contacting
> server" that never finishes means the computer can't reach the contest
> server: check the Wi-Fi and the address in `pc2v9.ini`. PC2 also writes logs
> in the kit's `bin/logs` folder.

## VS Code shortcuts

`~/.config/nvim/lua/config/keymaps.lua` adds the main VS Code shortcuts, so
Neovim feels familiar. They work in normal mode, while typing, and on selected
text:

| Keys | Action |
| --- | --- |
| `Ctrl + Z` | Undo |
| `Ctrl + Shift + Z` or `Ctrl + Y` | Redo |
| `Ctrl + S` | Save |
| `Ctrl + A` | Select all |
| `Ctrl + C` / `Ctrl + X` / `Ctrl + V` | Copy / cut / paste (system clipboard). With nothing selected, copy and cut take the whole line |
| `Shift + arrows`, `Shift + Home/End` | Select text. You stay in typing mode: typing replaces the selection, and a plain arrow cancels it |
| `Alt + Up` / `Alt + Down` | Move the line (or selection) up / down |
| `Shift + Alt + Up` / `Down` | Copy the line (or selection) up / down |
| `Ctrl + /` | Comment / uncomment |
| `Ctrl + F` | Find (then `n` for the next match) |
| `Ctrl + Backspace` | Delete the previous word |
| `Ctrl + [` / `Ctrl + ]` | Go to the beginning (first character that isn't a space) / end of the line |
| `Tab` / `Shift + Tab` | Indent / unindent, like VS Code: the selected lines (the selection stays), or the current line. While typing, `Tab` adds indentation and `Shift + Tab` removes it |
| `` Ctrl + ` `` | Open / hide the terminal |
| `F5` | Save and run the sample tests (works while typing too) |
| `F6` | Save, compile and run the code normally, typing the input yourself |
| `F7` | Save and submit with CPH Submit |

The Neovim keys still work as well. For example, `u` is undo, `Ctrl + R` is
redo, `y` copies and `p` pastes.

**How `Shift + arrows` works:** `options.lua` sets `keymodel` and `selectmode`,
which turn on Neovim's **select mode**. It behaves like selecting in VS Code: the
bottom-left corner shows `SELECT`, typing replaces the selected text, and a
plain arrow key cancels the selection. (Neovim's other selection mode, *visual*
mode, uses `v`, and there typing runs commands instead.)

**Why `Ctrl + Z` needed fixing:** in a terminal, `Ctrl + Z` normally *pauses*
the running program and drops you back to the shell. If that ever happens (for
example in another program), type `fg` to bring the program back.

**kitty:** kitty uses `Ctrl + Shift + Z` for its own scrolling, so
`kitty.conf` frees it with `map kitty_mod+z`. Without that line, Neovim never
receives the key.

## Files open in insert mode

Files open ready for typing (insert mode), like in VS Code. Press `Esc` when
you want normal mode, and `i` to type again. The start screen, file finder,
test results and terminal work as usual.

This is an autocmd in `~/.config/nvim/lua/config/autocmds.lua`. To start in
normal mode again, delete the block under "Open files in insert mode".

**Only `Esc` takes you to normal mode.** Some things used to leave insert mode
on their own: `F5` and `F6` (when you closed their window), `Ctrl + S`, and
copying a selection. Now you're back to typing afterwards, with the cursor
where it was. If you pressed `Esc` yourself, you stay in normal mode.
`~/.config/nvim/lua/stay_insert.lua` does this.

**Indentation is 4 spaces**, like VS Code (`shiftwidth`, `tabstop` and
`softtabstop` in `options.lua`; LazyVim's default is 2). The CP template uses
4 spaces too. Formatting with `Space c f` follows `~/.clang-format`, which is
VS Code's default C++ style: 4 spaces, opening braces on their own line, and no
line-length limit. clang-format uses the nearest `.clang-format` in the file's
folder or any folder above it, so the one in your home folder covers all your
code there.

**Selections stop before the cursor**, like VS Code, where the cursor sits
between characters (`vim.opt.selection = "exclusive"` in `options.lua`).
Neovim's default includes the character under the cursor, so `Shift + End`
also selected the invisible line break, and cutting the line pulled the next
line up into it.

> With text selected using `Shift + arrows` while typing, the first `Esc`
> cancels the selection and you keep typing (like VS Code). A second `Esc`
> goes to normal mode.

## Arabic keyboard layout

With the Arabic layout on, every key types an Arabic letter: `q` types `ض`,
and `Ctrl + A` sends `Ctrl + ش`. Neovim's commands are English letters, so
nothing worked. `~/.config/nvim/lua/arabic_keys.lua` fixes this in two ways:

1. **The layout switches by itself.** When you press `Esc` to stop typing, the
   keyboard switches to **English**, so commands such as `q`, `:q`, `dd` and
   the `Space` keys work. When you start typing again (`i`), it switches back
   to **Arabic**, if that's what you were typing in. When you go to another
   app or quit Neovim, you get your layout back. It uses `hyprctl`, so it only
   works on Hyprland.
2. **`Ctrl` shortcuts work while typing Arabic.** `Ctrl + ش` does what
   `Ctrl + A` does, `Ctrl + س` what `Ctrl + S` does, and so on for every key.

You can still switch by hand with `Alt + Shift`. The bar shows `us` or `ara`.

## Survival keys

| Keys | Action |
| --- | --- |
| `i` | Start typing |
| `Esc` | Stop typing |
| `:w` | Save |
| `:q` | Quit (`:q!` quits without saving) |
| `Space` (then wait) | Menu of commands |
| `Space Space` | Find a file |
| `Space s g` | Search text in all files |
| `g d` | Go to definition |
| `K` | Show documentation |
| `Space u h` | Toggle the gray hints in code |

Relative line numbers show how far each line is from the cursor, so `5j` jumps
down exactly to the line marked 5.
