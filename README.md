# VGit

> **V2 is available for testing.** This README covers the [v2.0.0 release candidate](https://github.com/tanvirtin/vgit.nvim/tree/v2.0.0). Installing from `main` still gives you v1. To keep using v1, leave your configuration unchanged and follow the [v1 setup guide](https://github.com/tanvirtin/vgit.nvim/blob/2598a88ff2aab370f194b6c6708593262a0dd52f/README.md).

Git views for Neovim: status and commits, diffs, hunk actions, blame, history, stashes, branches and worktrees, remotes, permalinks, conflict resolution, multi-repository workspaces, and an API for diffing in-memory text. File icons for status views are built in.

## Requirements

- Neovim >= 0.10
- Git >= 2.18.0
- Linux (`linux-gnu*`) or macOS (`Darwin`)

No additional Neovim plugins are required. The libgit2 backend is optional.

## Installation

These examples select the `v2.0.0` release candidate branch. The default branch still runs v1. Call `setup()` once.

vim-plug:

```vim
call plug#begin()
Plug 'tanvirtin/vgit.nvim', { 'branch': 'v2.0.0' }
call plug#end()

lua require('vgit').setup()
```

packer.nvim:

```lua
use {
  'tanvirtin/vgit.nvim',
  branch = 'v2.0.0',
  config = function() require("vgit").setup() end,
}
```

lazy.nvim:

```lua
{
  'tanvirtin/vgit.nvim',
  branch = 'v2.0.0',
  config = function() require("vgit").setup() end,
}
```

Run `:checkhealth vgit` to check Neovim, Git, plugin status and configuration.

## Setup

```lua
require('vgit').setup()
```

Configuration is optional. Run `:help vgit-configuration` for all settings and defaults; defaults are defined in `lua/vgit/settings/`. Common options:

```lua
require('vgit').setup({
  keymaps = {
    ['n <C-k>'] = 'hunk_up',
    ['n <C-j>'] = 'hunk_down',
    ['n <leader>gs'] = 'buffer_hunk_stage',
    ['n <leader>gr'] = 'buffer_hunk_reset',
    ['n <leader>gu'] = 'buffer_reset',
    ['n <leader>gx'] = 'toggle_diff_preference',
  },
  settings = {
    live_blame = {
      enabled = true,
      debounce_ms = 200,
    },
    live_gutter = {
      enabled = true,
      debounce_ms = 200,
      edge_navigation = true,
    },
    scene = {
      disable_diagnostics = false, -- diff buffers and unresolved conflicts
      diff_preference = 'unified', -- unified or split
    },
    hunks = {
      confirm_reset = true, -- single hunk discards in diff views
    },
    git = {
      cmd = 'git',
      algorithm = 'myers',
      auto_repository_detection = true,
      repository_scan_max_depth = 1,
      repository_scan_ignored_folders = { 'node_modules' },
    },
  },
})
```

## Commands

| Command                                                                    | Description                                                                                                                                                  |
| -------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `:VGit status`                                                             | Staged, unstaged and untracked changes. Stage, unstage, reset, commit and stash files or hunks.                                                              |
| `:VGit diff [--staged] [--buffer] [<ref>[..<ref>]] [-- <files>]`           | Changes of the workspace, of a file, or between refs. `--buffer` opens the current file at the hunk under the cursor.                                        |
| `:VGit hunk`                                                               | The hunk under the cursor in a lens below the cursor line. `s` stages it, `r` resets it, `<enter>` jumps to it.                                              |
| `:VGit blame [--screen] [<file>] [<line>]`                                 | Blame of the line under the cursor; `<enter>` opens its commit. `--screen` opens whole-file blame.                                                           |
| `:VGit log [--buffer \| <file>]`                                           | Searchable history of the current branch. Mark commits with `<Tab>` to open them together. With a file, shows every revision of that file.                   |
| `:VGit show [<commit>...] [-- <files>]`                                    | Changes of one or more commits (default `HEAD`), optionally only `<files>`.                                                                                  |
| `:VGit commit`                                                             | Commit staged changes with `:write` or `<C-s>`.                                                                                                              |
| `:VGit stash [add \| apply [n] \| pop [n] \| drop [n] \| clear]`           | Open the stash view or run a stash action directly. In the view, `<Esc>` leaves search, `j`/`k` pick a stash, and `a`/`p`/`d`/`C` apply, pop, drop or clear. |
| `:10,20VGit blame`                                                         | Show blame for the selected lines.                                                                                                                           |
| `:10,20VGit log`                                                           | List commits that changed those lines with `git log -L`.                                                                                                     |
| `:[range]VGit link [copy \| open] [remote]`                                | Copy or open a GitHub.com or GitLab.com permalink for the current line or range at `HEAD`. Defaults to `origin`.                                             |
| `:VGit remote [list]`                                                      | List remotes. Use `add NAME URL`, `rename OLD NEW`, or `remove NAME` to manage them.                                                                         |
| `:VGit remote fetch \| pull \| push [remote] [refspec]`                    | Exchange changes with a remote, for example `:VGit remote fetch origin`.                                                                                     |
| `:VGit branch`                                                             | Show repository branches.                                                                                                                                    |
| `:VGit worktree [add <path> [<branch>] \| remove <path> \| switch <path>]` | Manage repository worktrees.                                                                                                                                 |
| `:VGit debug on \| off \| status \| open`                                  | Debug logging.                                                                                                                                               |

## Default keymaps

Global hunk navigation is configured through `setup({ keymaps = ... })`. Each view has its own defaults under `settings.<view>.keymaps`:

| View                               | Default keys                                                                                                                                                                                                                |
| ---------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Status (`status_diff_view`)        | `s`/`u`/`r` file · `gs`/`gu`/`gr` hunk · `S`/`U`/`R` all · `<Tab>` switch focus · `C` commit · `S` confirm in normal mode · `<C-s>` save · `q` cancel · `J`/`K` next/previous file · `t` toggle staged/unstaged · `n` stash |
| File diff (`file_diff_view`)       | `S`/`U`/`R` stage/unstage/reset file · `s`/`u`/`r` stage/unstage/reset hunk · `t` toggle staged/unstaged                                                                                                                    |
| Log (`commit_picker`)              | `<Esc>` leave search · `-`/`=` previous/next page in normal mode                                                                                                                                                            |
| Project diff (`project_diff_view`) | `<cr>` jump to file · `x` toggle split/unified · `b` blame                                                                                                                                                                  |
| Hunk lens (`hunk_lens`)            | `s` stage hunk · `r` reset hunk · `<enter>` jump to hunk                                                                                                                                                                    |
| Blame screen (`blame_view`)        | `<CR>` parent commit · `<BS>` child commit · `d` commit diff · `D` project diff · `<C-j>`/`<C-k>` next/previous segment                                                                                                     |
| Stash (`stash_view`)               | `A` add · `a` apply · `p` pop · `d` drop · `C` clear all                                                                                                                                                                    |
| Hunks (`hunks`)                    | `<C-j>` next hunk · `<C-k>` previous hunk                                                                                                                                                                                   |
| Scene (`scene`)                    | `<esc>` quit the current view                                                                                                                                                                                               |

## Functions

Every function is also a `:VGit` subcommand and can be named as a string in `keymaps`.

| Function                          | Description                                                     |
| --------------------------------- | --------------------------------------------------------------- |
| `help`                            | Help for the open view, or `:help vgit`.                        |
| `setup`                           | Initialize VGit. Must be called before using the plugin.        |
| `hunk_up` / `hunk_down`           | Move to the previous / next hunk or conflict.                   |
| `buffer_hunk_stage`               | Stage the hunk under the cursor.                                |
| `buffer_hunk_reset`               | Reset the hunk under the cursor to HEAD.                        |
| `buffer_stage` / `buffer_unstage` | Stage / unstage all changes in the current buffer.              |
| `buffer_reset`                    | Reset the buffer to HEAD, discarding changes.                   |
| `buffer_conflict_accept_both`     | Accept both changes from the conflict under the cursor.         |
| `buffer_conflict_accept_current`  | Accept the current changes from the conflict under the cursor.  |
| `buffer_conflict_accept_incoming` | Accept the incoming changes from the conflict under the cursor. |
| `toggle_diff_preference`          | Switch between `split` and `unified` diff.                      |
| `toggle_live_gutter`              | Toggle Git gutter signs.                                        |
| `toggle_live_blame`               | Toggle live blame.                                              |

## Multiple repositories

VGit detects the repository of the working directory, repositories in child folders, and repositories of open buffers. Detection is configured under `settings.git`:

- `auto_repository_detection`: `true` (default), `'sub_folders'`, `'open_buffers'`, or `false`.
- `repository_scan_max_depth`: folder levels below the working directory to search. Default `1`.
- `repository_scan_ignored_folders`: folder names never searched. Default `{ 'node_modules' }`.

`:VGit status` groups changes by repository. `:VGit diff` shows changes from every repository with each path prefixed by its repository name. Single-repository commands such as `:VGit log` use the repository of the open file, or ask which repository to use when no file is open. `g:vgit_branch` follows the repository of the focused buffer.

## Library API

`require('vgit.api')` provides diffing and read-only diff views for any two texts. It needs no Git repository and works before `setup()`. Run `:help vgit-library` for the full schema and options.

```lua
local api = require('vgit.api')

local diff = api.diff(old_lines, new_lines, { layout = 'split' })

local patch = api.patch({
  { filename = 'a.lua', old_lines = old_lines, new_lines = new_lines },
}, {
  header = false, -- omit file name rows
  context = 3,    -- context lines around each change
  syntax = true,  -- include treesitter captures
  groups = true,  -- map semantic roles to Git* groups
})

local text = api.patch_text({
  { filename = 'a.lua', old_lines = old_lines, new_lines = new_lines },
})

api.show({
  files = {
    { filename = 'a.lua', old_lines = old_lines, new_lines = new_lines },
  },
  layout = 'split', -- defaults to settings.scene.diff_preference
})
```

## Status line

Use `b:vgit_status`, a table with the current buffer's `added`, `removed` and `changed` line counts. Example showing `+added ~changed -removed` in Git buffers:

```vim
set statusline+=%{exists('b:vgit_status')?printf('+%d\ ~%d\ -%d',b:vgit_status.added,b:vgit_status.changed,b:vgit_status.removed):''}
```

## Upgrading from v1

v1 configurations still work. Deprecated names show a one-time notice with the replacement command. Use these commands to keep the same starting focus and keyboard controls.

| v1 function             | Replacement              |
| ----------------------- | ------------------------ |
| `project_diff_preview`  | `:VGit status --preview` |
| `project_logs_preview`  | `:VGit log --preview`    |
| `project_stash_preview` | `:VGit stash --preview`  |

With `--preview`, status opens on the diff and quitting from the current side jumps to the selected line. Log and stash open in normal mode so you can act on results immediately. Without the flag, status starts on the file list and the pickers start in search.

Run `:help vgit-upgrading` for function and setting mappings and default keymaps.

## Development

```bash
make test-unit          # unit specs
make test-scenario      # real-editor scenario tests
make architecture       # module boundary checks
make check              # luacheck and stylua format check
make test               # unit and scenario tests
```

## License

MIT
