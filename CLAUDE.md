# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repo Is

Personal dotfiles and system configuration for a Fedora Linux laptop. There is no build system or test suite — changes take effect by symlinking config files into place or reloading the relevant tool.

## Deploying Changes

Symlinks are set up via `scripts/do-symlink.sh`, which wires the three main configs into `~/`:

```sh
ln -sf ~/badal/my-config/config/zsh/.zshrc ~/
ln -sf ~/badal/my-config/config/vim/.vimrc ~/
ln -sf ~/badal/my-config/config/tmux/.tmux.conf ~/
```

Neovim and other configs under `config/` must be symlinked to their expected locations manually (e.g. `~/.config/nvim` → `config/nvim`).

**Reload shortcuts:**
- tmux: `prefix + R` sources `~/.tmux.conf`
- zsh: `src` alias (`source ~/.zshrc`)
- i3: `$mod+Shift+c` reloads; `$mod+Shift+r` restarts
- sway: `$mod+Shift+c` reloads

## Repository Structure

```
aliases/zsh/          # zsh aliases sourced by .zshrc
  base-aliases        # nav, editor shortcuts, common aliases
  git-aliases         # git shortcuts + gcp() function
  yazi-aliases        # yazi terminal file manager: y() wrapper that cd's the shell on quit
config/
  nvim/               # Neovim config (Lua)
  tmux/               # tmux config + layout scripts
  zsh/.zshrc          # zsh entry point; sources aliases, sets BADAL_HOME
  vim/.vimrc
  yazi/              # yazi keymap + plugins
  alacritty/
  i3wm/
  sway/
  waybar/
scripts/              # one-shot install scripts (Fedora-targeted)
```

## Keymap Reference

A flat index of every binding these configs add, for orientation. The *why* behind each
one lives in the per-tool sections below — this table is the "what", not the rationale.

### Neovim (leader = `<Space>`)

Bound in `config/nvim/lua/badal/core/keymaps.lua` unless noted.

| Key | Action |
| --- | --- |
| `jj` (insert) | exit to normal mode |
| `<Esc>` (normal) | clear search highlight (`:nohl`) |
| `<leader>sv` / `<leader>sh` | split vertically / horizontally |
| `<leader>se` / `<leader>sx` | equalize splits / close current split |
| `<C-h/j/k/l>` | move between splits, continuing into tmux panes at the edge |
| `<leader>to` / `<leader>tx` | new tab / close tab |
| `<leader>tn` / `<leader>tp` | next tab / previous tab |
| `<leader>tf` | open current buffer in a new tab |
| `<leader>1` | toggle/focus the netrw sidebar (`file_explorer.lua`) |
| `<leader>e` | reveal the current file in the netrw tree |
| `<leader>ff` | find files |
| `<leader>fr` | recently visited files (this session, scoped to cwd) |
| `<leader>fd` | find a directory and reveal it in netrw |
| `<leader>fs` | grep across cwd (normal, or pre-filled from a visual selection) |
| `<leader>fw` | grep for the word under the cursor |
| `<leader>gd` | toggle side-by-side git diff of the current file |
| `<leader>gn` / `<leader>gp` | next / previous diff hunk (same as `]c` / `[c`) |
| `<leader>gs` | pick from files changed since HEAD |
| `<leader>mp` / `<leader>mc` | open / close the `glow` markdown preview tmux pane |
| `<leader>mo` | open the current file in PyCharm LightEdit |
| `<leader>po` | open cwd as a project in an installed GUI IDE |
| `<leader>oo` | open the current file in its OS-default app (`xdg-open`) |
| `<leader>yr` | copy a `path:L50` / `path:L1-L10` reference to the `+` register |
| `<leader>cf` | format the buffer (`format.lua`; also runs on save — `:FormatOnSaveToggle`) |
| `[d` / `]d` | previous / next diagnostic |
| `<leader>dd` / `<leader>dl` | diagnostic under the cursor in a float / all of the buffer's in the loclist |

Buffer-local additions:

- **netrw** (`file_explorer.lua`): `a` creates a file or directory via popup, `zR` expands
  every directory in the tree, `<Esc>` jumps back to the previous window, `<leader>mo` opens
  the entry under the cursor in PyCharm, and `<C-h/j/k/l>` are re-bound (netrw claims `<C-l>`
  for its own refresh).
- **git diff** (`git_diff.lua`): `q` in the left (committed-version) window closes the diff.
- **changed-files picker** (`git_status.lua`): `<C-g>` opens the entry *and* drops into the
  side-by-side diff; `<CR>` just opens it.
- **terminal buffers**: `q` closes the terminal buffer (`TermOpen` autocmd in `keymaps.lua`).
- **LSP-attached buffers** (`lsp.lua`): `gd`/`gD`/`gi` definition/declaration/implementation,
  `gr` references, `K` hover, `<leader>rn` rename, `<leader>ca` code action, `<C-Space>`
  (insert) completion, `<C-s>` (insert) signature help. In markdown, marksman makes `gd`
  follow links and heading references.
- **markdown** (`markdown.lua`, via `after/ftplugin/markdown.lua`): `<CR>` at the end of a
  list item / quote continues it (`<CR>` on an empty item ends the list), `o` likewise,
  `<leader>mx` toggles a checkbox (normal or visual), `<leader>mh` picks a heading to jump
  to; `j`/`k` move by screen line when there's no count.

Picker keys are shared across all six pickers — see [Picker conventions](#picker-conventions).

Commands: `:GitDiff [rev]` (defaults to `HEAD`), `:GitChanged`, `:Format`, `:FormatOnSaveToggle`,
`:LspStatus`.

### tmux (prefix = `C-b`, the default)

| Key | Action |
| --- | --- |
| `C-h/j/k/l` (no prefix) | move between panes, forwarded into nvim when a vim-like process owns the pane |
| `C-1`..`C-4` (no prefix) | jump straight to pane 1-4, preserving zoom |
| `M-j` / `M-k` (no prefix) | previous / next window |
| `M-1`..`M-9` (no prefix) | jump straight to window 1-9 |
| prefix `h/j/k/l` | select pane left/down/up/right |
| prefix `-` / `\|` | split horizontally / vertically, in the current pane's directory |
| prefix `c` | new window in the current pane's directory |
| prefix `a` / `/` | last window / last pane |
| prefix `L` | toggle to the previously focused window (MRU, via `last-pane-track.sh`) |
| prefix `w` | fzf window picker across all sessions, MRU-sorted (`window-picker.sh`) |
| prefix `s` | fzf session picker |
| prefix `t` | popup terminal (85%×85%) in the current pane's directory |
| prefix `S` | sync every other pane in the window to this pane's cwd (shell panes only) |
| prefix `N` / `W` | apply the laptop / widescreen layout |
| prefix `R` | reload `~/.tmux.conf` |
| prefix `X` | kill the session (with confirmation) |

Settings worth knowing: windows and panes are both 1-indexed (`base-index`,
`pane-base-index`), `renumber-windows` is on, mouse mode is on, copy mode is vi-style,
`escape-time` is 0, and the pane border shows `[index] title`.

### yazi

Only two overrides (`config/yazi/keymap.toml`); everything else is stock:

| Key | Action |
| --- | --- |
| `y` | copy selection, mirrored to the Wayland clipboard |
| `x` | cut selection, mirrored to the Wayland clipboard |

### Shell (`aliases/zsh/`)

| Alias | Expands to |
| --- | --- |
| `myconfig` / `myalias` / `myscripts` | cd into this repo / its `aliases/` / its `scripts/` |
| `code` / `badal` / `dc` / `dw` | cd to `$BADAL_HOME/code`, `$BADAL_HOME/badal`, `~/Documents`, `~/Downloads` |
| `..` / `pd` / `ppd` | `cd ..`, `pushd`, `popd` |
| `src` / `ezshrc` / `ealias` | reload `~/.zshrc` / edit it / cd to the aliases dir |
| `lsl` / `cl` / `suspend` | `ls -al`, `clear`, `systemctl suspend` |
| `gst` / `gpl` / `gl` / `gcm` | `git status`, `git pull`, `git log`, `git checkout main` |
| `gaddp` / `gitpush` | `git add -p`, `git push` |
| `gcp "msg"` | function: `git add .` + commit + push |
| `y` | function: yazi, cd'ing the shell to wherever you quit |

`.zshrc` sets `BADAL_HOME=$HOME/Documents`, `EDITOR=nvim`, a vcs-aware prompt, and sources
fzf's key bindings and SDKMAN.

### i3 / sway (`$mod` = Super)

Both configs are close to stock defaults (`$mod+Return` terminal, `$mod+d` launcher,
`$mod+Shift+q` kill, `$mod+1..0` workspaces, `$mod+hjkl` focus). Deviations worth noting:
splits are `$mod+-` (horizontal) and `$mod+|` (vertical) rather than i3's stock `$mod+h`/`$mod+v`,
and `$mod+Shift+semicolon` moves a container right.

## External Tools The Configs Assume

None of these are installed by the configs themselves; a missing one degrades or disables
the feature that uses it.

| Tool | Used by |
| --- | --- |
| `rg` (ripgrep) | `grep_search.lua` — **required**, the picker is inert without it |
| `fd` | `file_search.lua` / `dir_search.lua` — optional, falls back to `find` |
| `glow` | `md_preview.lua` markdown preview |
| `tmux` | `md_preview.lua` and `tmux_navigate.lua` (both check `$TMUX`) |
| `git` | `git.lua`, `git_diff.lua`, `git_status.lua` |
| `fzf` | tmux window/session pickers, zsh key bindings |
| `wl-copy` | yazi's `system-clipboard` plugin (Wayland only) |
| `xdg-open` | `open_external.lua` |
| `pycharm` / `idea` / `goland` / `webstorm` / `code` | `ide_open.lua`, `<leader>mo` — whichever are on `PATH` |
| `gcc` | nvim-treesitter compiles the parsers in `treesitter.lua` on first start |
| `prettier`, `ruff`/`black`, `goimports`/`gofmt`, `shfmt`, `stylua`, `jq`, `google-java-format`, `ktfmt` | `format.lua` — first one present per filetype, else the language server |
| `marksman`, `vscode-json-language-server`, `bash-language-server`, `pyright-langserver`, `gopls`, `jdtls`, `kotlin-language-server` | `lsp.lua` — each started only if on `PATH`; `:LspStatus` prints the install hint |

## Neovim Config Architecture

Entry point: `config/nvim/init.lua` → `require("badal.core")`

- `lua/badal/core/init.lua` — loads `options`, `keymaps`, `file_explorer`, `file_search`, `recent_files`, `dir_search`, `grep_search`, `ide_open`, `open_external`, `copy_ref`, `md_preview`, `git_diff`, `git_status`, `tmux_navigate`, `format`, `lsp`
- `lua/badal/core/options.lua` — vim options (tabs, search, UI); also sets `diffopt` (histogram + `linematch:60`, so changed hunks are re-aligned and `DiffText` marks the words that actually differ) and the `diff:╱` fillchar used by `git_diff.lua`; folding is by syntax tree via nvim's built-in `vim.treesitter.foldexpr()` (`foldlevelstart=99`, so files open unfolded)
- `lua/badal/core/keymaps.lua` — leader key (`<Space>`), splits, tabs, markdown preview; also where the search keymaps are bound
- `lua/badal/core/file_explorer.lua` — netrw config; `<leader>1` toggles/focuses it; `a` in netrw creates files/dirs via popup; a `VimEnter` autocmd opens the explorer on startup (skipped for `--headless`, piped stdin, and `nvim <dir>`, where netrw already owns the main window — that case is detected by the buffer *name*, since the netrw filetype is not set yet at `VimEnter`)
- `lua/badal/core/file_search.lua` — plugin-free file finder; `<leader>ff` opens floating prompt with live filtering; uses `fd` if available, falls back to `find`
- `lua/badal/core/recent_files.lua` — MRU file picker; `<leader>fr` opens the same floating prompt over files visited this session, scoped to cwd
- `lua/badal/core/mru.lua` — session-local visited-files tracker backing `recent_files.lua`; hooks `BufEnter` because `v:oldfiles` only loads once at startup and never reflects files opened during the running session
- `lua/badal/core/grep_search.lua` — plugin-free string search across the cwd; `<leader>fs` (normal or visual), `<leader>fw` for the word under the cursor; requires `rg`
- `lua/badal/core/ide_open.lua` — opens the cwd as a project in a GUI IDE; `<leader>po` offers whichever of PyCharm/IDEA/GoLand/WebStorm/VS Code are installed via `vim.ui.select`
- `lua/badal/core/open_external.lua` — opens the current file with `xdg-open`, which resolves to the OS-default app per extension (browser for `.html`, viewer for `.pdf`, etc.) via the desktop's `mimeapps.list`; `<leader>oo`
- `lua/badal/core/copy_ref.lua` — copies a `path:L50` reference to the current line, or `path:L1-L10` for a visual selection, to the `+` register for pasting into a Claude Code prompt; `<leader>yr` in normal or visual mode. The path is relative to nvim's cwd. In visual mode the range comes from `line("v")`/`line(".")` while the selection is still active, then the mapping sends `<Esc>`
- `lua/badal/core/md_preview.lua` — previews the current markdown file with `glow` in a dedicated, zoomed tmux pane rather than a vim split, so it's reachable via the `Ctrl+1..4` pane jumps; `<leader>mp` opens it (or re-focuses/re-zooms an already-open preview), `<leader>mc` kills it. Requires `$TMUX` to be set; shells out to `tmux split-window`/`select-pane`/`resize-pane -Z`/`kill-pane` and tracks the preview's `pane_id` in module state
- `lua/badal/core/git_diff.lua` — side-by-side git diff of the current file in nvim's built-in diff mode; `<leader>gd` toggles it, `<leader>gn`/`<leader>gp` (or `]c`/`[c`) walk the hunks, `q` in the left window closes. Opens a `leftabove vsplit` holding `git show <rev>:<path>` in a `nofile`/`bufhidden=wipe` scratch buffer and `:diffthis`-es both windows, so the right side is the live *buffer* and unsaved edits appear in the diff. `:GitDiff [rev]` diffs against any revision (defaults to `HEAD`); toggling with a different rev while open re-opens rather than closes. Locating the repo is `git.lua`'s job
- `lua/badal/core/git.lua` — shared git plumbing: `root(dir)`, `repo_path(file)` (→ repo root + path relative to it) and `status(root)`, each cached for a second because the netrw decorations ask far more often than any of it can change. Paths are `resolve()`d before being handed to git, because these configs are used through symlinks (`~/.config/nvim` → repo) while `rev-parse --show-toplevel` answers with the real path. `status` shells out with `--porcelain -z`, since without `-z` git quotes and escapes any path with unusual characters in it; note `systemlist()` hands NUL back *inside* one list item rather than splitting on it, so the stream has to be split again
- `lua/badal/core/git_status.lua` — what has changed since the last commit, in two places: `<leader>gs` (`:GitChanged`) opens a picker over `git status` where `<CR>` opens the file and `<C-g>` opens it and drops straight into `git_diff.lua`'s side-by-side view; and the netrw tree colours changed entries in place, tagging files with their status letter (`M`, `A`, `D`, `?`) and directories with how many changed files sit below them. The netrw marks are extmarks, so they work on netrw's nomodifiable buffer and disappear on redraw; entries' paths are rebuilt by walking the depth-prefixed lines (see `expand_all` in `file_explorer.lua`, which exports the `DEPTH` indent both walks use), skipping the banner, `../` and the root line, and stripping netrw's `ls -F` type suffixes (`/@*=`) plus the ` --> target` a symlink line carries. netrw redraws with no event of its own, so a `CursorMoved` autocmd is what catches a directory being expanded — `decorate()` is throttled and checks `changedtick` first to keep that cheap
- `lua/badal/core/tmux_navigate.lua` — plugin-free vim-tmux-navigator replacement behind `Ctrl+hjkl` (bound in `keymaps.lua`): runs `wincmd <dir>`, and if the window did not change it was an edge, so it shells out to `tmux select-pane`. `.tmux.conf`'s `is_vim` check forwards these keys into nvim, so without this module they are swallowed. netrw claims `<C-l>` buffer-locally for its refresh command, so `file_explorer.lua` re-binds all four keys in netrw buffers — otherwise the cursor is stuck in the sidebar
- `lua/badal/core/window_utils.lua` — shared picker scaffold (`open_picker`) plus float helpers (`make_closer`, `find_target_win`, `open_file`) used by `file_search.lua`, `recent_files.lua`, `dir_search.lua`, `grep_search.lua`, and `git_status.lua`
- `lua/badal/core/fuzzy.lua` — plugin-free fzf-style fuzzy matcher (`score`, `filter`): case-insensitive subsequence matching with bonuses for consecutive runs and word-boundary starts, plus a large flat bonus when the query also appears as a real substring (so an exact hit always outranks a scattered one). Used by all six pickers
- `lua/badal/core/format.lua` — plugin-free formatter runner. Per filetype, an ordered list of candidates: an argv (usable if its binary is on `PATH`; `%` becomes the file path) or `"lsp"` (usable if an attached server can format). Pipes the buffer through via `jobstart` (stdout and stderr kept apart, run in the file's directory) and applies only the changed hunks from `vim.diff(..., {result_type = "indices"})`, bottom-up, so marks and the cursor survive. `BufWritePre` formats on save, silently skipping filetypes with nothing available; `vim.g.format_on_save` / `vim.b.format_on_save = false` turn it off. JSON prefers prettier and the language server over `jq`, because jq 1.6 rounds large integers
- `lua/badal/core/lsp.lua` — language servers on nvim 0.9's built-in client, no nvim-lspconfig or mason: a `servers` table (cmd, filetypes, root markers, settings, an install hint) and a `FileType` autocmd that calls `vim.lsp.start()` for each server whose binary is on `PATH` (it reuses a running client for the same name and root). `LspAttach` sets buffer-local keys and forces `omnifunc` to the LSP one, since ftplugins like python's set their own. Completion is manual omni-completion (`<C-Space>`), not as-you-type. `:LspStatus` stands in for lspconfig's `:LspInfo`
- `lua/badal/core/markdown.lua` — markdown editing helpers bound per buffer from `after/ftplugin/markdown.lua`: list/quote continuation, checkbox toggling, and a heading-outline picker. All three skip fenced code blocks
- `after/ftplugin/*.lua` — per-filetype settings. They live in `after/` because nvim's bundled ftplugins load *after* any `FileType` autocmd in init.lua and would override it (markdown's sets `shiftwidth=4`). markdown: soft wrap, spell, screen-line `j`/`k`; json/jsonc: no quote concealing; go: hard tabs; python/java/kotlin: 4 spaces
- `lua/badal/lazy.lua` — bootstraps lazy.nvim and loads plugins from `badal.plugins`

Plugin specs live under `lua/badal/plugins/` and are tracked in this repo, pinned by
`config/nvim/lazy-lock.json`. Currently: treesitter (parsers for markdown, json, bash, python, go,
java, kotlin and nvim's own languages), render-markdown, and the tokyonight colorscheme. Note that nvim 0.9's built-in default colorscheme renders floats on a `#FF00FF`
background once `termguicolors` is on, so a real colorscheme must load eagerly
(`lazy = false`, `priority = 1000`) or lazy.nvim's own UI comes up magenta.

### Picker conventions

All six pickers (`file_search.lua`, `recent_files.lua`, `dir_search.lua`, `grep_search.lua`,
`git_status.lua`, `markdown.lua`'s heading outline) are built on `window_utils.lua`'s `open_picker()`, which owns the two-float
layout (input on top, results below) and all of the navigation. A picker module just supplies a
data source and two callbacks (`on_query`, `on_select`); `on_close` is available for cleanup like
`grep_search.lua`'s in-flight ripgrep job. A picker that wants an extra key binds it on the
returned `picker.ibuf`/`picker.rbuf` itself, the way `git_status.lua` adds `<C-g>`.

Keys (both floats, insert and normal mode in the prompt): type to filter live, `<C-j>`/`<C-n>`
and `<C-k>`/`<C-p>` to move the highlighted result, `j`/`k` (with counts), `<C-d>`/`<C-u>`,
`gg`/`G` in normal mode, `<CR>` to open the highlighted result, `<Esc>`/`<C-c>` to cancel.
`<Down>`/`<Tab>` moves focus into the results list and `<Tab>`/`<S-Tab>`/`i`/`a` come back;
any upward motion from the first result returns to the prompt, and `q` closes from the list.

All filtering goes through `fuzzy.lua`'s `filter`/`score`, so typed text doesn't need to be a
contiguous substring and results are ranked (best match first), not just filtered in list order.

Gotchas worth knowing before editing them:

- Target nvim is **0.9.5** — no `vim.uv` (that's 0.10+).
- `rg` reads **stdin** when given no path, and `jobstart()` hands it a pipe that never closes, so the command must end in an explicit `.` or the search hangs forever.
- Picker keys are bound in **normal mode as well as insert** (via `open_picker()`) — the global `jj` → `<Esc>` mapping can drop you out of insert inside the prompt, and insert-only bindings would leave the picker inert.
- `grep_search.lua` runs `rg --vimgrep -- '^' .` **once** per picker open to dump every line of every file into an in-memory corpus (`^` matches zero-width at the start of each line, so every line appears exactly once), capped at `CORPUS_CAP` lines; every keystroke after that just fuzzy-filters/ranks that cached corpus in Lua rather than re-invoking `rg`. Space-separated terms are still ANDed — each must fuzzy-match — and scores add up per term. Scoring is done against the parsed line **text** field, not the `file:lnum:` `display` string, specifically so a query can't fuzzy-match the file path instead of the actual content (a short query like `todo` can subsequence-match almost any moderately long path).
- `git_status.lua` fuzzy-matches the **path** only, never the `M  path` display string — otherwise every modified file would answer to a query of `m`. Its highlight groups (`BadalGitModified` and friends) are `default` links to the standard `Added`/`Changed`/`Removed` groups, and are redefined on `ColorScheme` because loading one clears every group.
- `markdown.lua`'s insert-mode `<CR>` must **not** be an `<expr>` mapping. When keys are queued (macros, fast typing), insert mode reads ahead to batch plain characters and evaluates the next `<expr>` mapping before the previous one's marker reaches the buffer. It's a Lua mapping that feeds its keys with `nvim_feedkeys(..., "in")` — `i` puts them at the *front* of typeahead; without it they'd land behind already-typed keys. The continuation keys rely on the new line holding only the autoindent (hence `formatoptions-=ro`); `<C-u>` can't be used to clear it, since at column 0 with `backspace=eol` it joins the lines
- `v:oldfiles` is a load-time-only snapshot — it never updates during a running session. `recent_files.lua` reads from `mru.lua`'s live `BufEnter` tracker instead, so files just opened (edited or not) show up immediately.

## tmux Config Notes

- Layout scripts: `prefix+N` (laptop), `prefix+W` (widescreen) run `config/tmux/layouts/laptop.sh` and `widescreen.sh`
- Pane jumping is `Ctrl+1`..`Ctrl+4` (no prefix). This depends on `config/alacritty/alacritty.toml`: terminals have no native encoding for Ctrl+digit, so Alacritty is bound to emit the CSI-u form (`ESC [ 49 ; 5 u` for Ctrl+1) which tmux parses back into `C-1`. Change one side and the other must follow. Note the deployed `~/.config/alacritty/alacritty.toml` is a real file, not a symlink to this repo, so it has to be edited too
- Pane 4 is not part of the standing layout (`laptop.sh`/`widescreen.sh` only manage panes 1-3: agent/editor/terminal) — it's created on demand by `md_preview.lua` for the markdown preview and only exists while that preview is open; `Ctrl+4` is a no-op otherwise
- Last-window toggle (`prefix+L`) uses `config/tmux/last-pane-track.sh` via a `pane-focus-in` hook. That same script also maintains `TMUX_WIN_MRU`, a global tmux environment variable holding every visited window id newest-first, which `config/tmux/window-picker.sh` (`prefix+w`) sorts its fzf list by — windows not yet visited since the server started fall in behind, ordered by `#{window_activity}`, and the current window is pushed to the bottom. Its fields are tab-separated end to end because session names may contain spaces
- Paths in `.tmux.conf` are hardcoded to `~/Documents/badal/my-config/` — update these if the repo moves
- Uses TPM for plugins: tmux-resurrect, tmux-continuum (auto-restore on), tmux-yank
- `Ctrl+hjkl` moves between nvim splits and tmux panes without prefix. tmux uses the vim-tmux-navigator `is_vim` protocol, but the plugin itself is not installed — the nvim side is `lua/badal/core/tmux_navigate.lua`. Testing note: `tmux send-keys` injects into the pane and bypasses tmux's own key table, so root-table bindings can only be exercised by a real client (nest a tmux inside a tmux pane and feed raw bytes with `send-keys -H`)

## yazi Config Notes

`~/.config/yazi` is a symlink to `config/yazi/`. `keymap.toml` holds only overrides —
`prepend_keymap` under `[mgr]` merges over yazi's built-in defaults, so anything not listed
keeps its stock binding.

- `y`/`x` are rebound to `plugin system-clipboard`, which mirrors the yank onto the Wayland
  clipboard so files copied/cut here can be pasted into Thunar and GUI file dialogs. The
  payload is `x-special/gnome-copied-files` (a `copy`/`cut` verb line, then one `file://`
  URI per line) — that is what Thunar reads, and the only format carrying the cut-vs-copy
  verb, since a bare `text/uri-list` always pastes as a copy. `wl-copy` serves one MIME type
  per invocation, so only that one is offered
- **The plugin emits the yank itself; do not chain `run = ["yank", "plugin ..."]` in the
  keymap.** `yank` clears the selection, and the plugin's `ya.sync` block runs after it has
  gone, so the chained form silently falls back to just the hovered file. Reversing the order
  loses the same race
- yazi 26 ships a built-in `clipboard` plugin that does this properly over an extended
  *terminal* protocol (`ReadClipboard`, `AgreeDrag`), which Alacritty does not implement —
  hence shelling out to `wl-copy`. `clipboard` is also a reserved plugin name now, so the
  local one is `system-clipboard`
- `wl-copy` reads until EOF: `child:flush()` alone hangs it, `ya.drop(child:take_stdin())` is
  what actually closes the pipe
- Testing note: yazi ignores keystrokes fed through `script -qec ... < file` — stdin has to be
  a real pty. Drive it with a `pty.fork()` harness, and put a fake `wl-copy` earlier on `PATH`
  to capture the payload without needing a Wayland session

## zsh / Aliases

`$BADAL_HOME` is set to `$HOME/Documents` in `.zshrc`. Quick navigation aliases: `myconfig`, `myscripts`, `myalias` cd into this repo's subdirs.
