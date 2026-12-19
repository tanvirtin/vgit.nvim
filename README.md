# VGit

Git views for Neovim: status and commits, diffs, hunk actions, blame, history, stashes, branches and worktrees, remotes, permalinks, conflict resolution, multi-repository workspaces, and an API for diffing in-memory text.

## Requirements

- Neovim >= 0.13 (VGit uses `vim.async`)
- Git >= 2.18.0
- Optional: `nvim-web-devicons` for file icons, and `libgit2` for native operations
- Linux (`linux-gnu*`) or macOS (`Darwin`)

## Installation

Load VGit at startup and call `setup()` once. Lazy loading is optional.

vim-plug:

```vim
call plug#begin()
Plug 'nvim-tree/nvim-web-devicons'
Plug 'tanvirtin/vgit.nvim'
call plug#end()

lua require('vgit').setup()
```

packer.nvim:

```lua
use {
  'tanvirtin/vgit.nvim',
  requires = { 'nvim-tree/nvim-web-devicons' },
  config = function() require("vgit").setup() end,
}
```

lazy.nvim:

```lua
{
  'tanvirtin/vgit.nvim',
  dependencies = { 'nvim-tree/nvim-web-devicons' },
  config = function() require("vgit").setup() end,
}
```

Run `:checkhealth vgit` to check Neovim, Git, plugin status, configuration and optional dependencies.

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
| `:VGit stash [add \| apply [n] \| pop [n] \| drop [n] \| clear]`           | Open the stash view or run a stash action directly. In the view, `<Esc>` leaves search, `j`/`k` pick a stash, and `a`/`p`/`d`/`D` apply, pop, drop or clear. |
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
| Status (`status_diff_view`)        | `s`/`u`/`r` stage/unstage/reset file · `<leader>s`/`<leader>u`/`<leader>r` hunk · `S`/`U`/`<leader>R` all · `C` commit · `<C-s>` confirm · `q` cancel · `J`/`K` next/previous file · `t` toggle staged/unstaged · `n` stash |
| File diff (`file_diff_view`)       | `s`/`u`/`r` file · `<leader>s`/`<leader>u`/`<leader>r` hunk · `t` toggle staged/unstaged                                                                                                                                    |
| Project diff (`project_diff_view`) | `<cr>` jump to file · `x` toggle split/unified · `b` blame                                                                                                                                                                  |
| Hunk lens (`hunk_lens`)            | `s` stage hunk · `r` reset hunk · `<enter>` jump to hunk                                                                                                                                                                    |
| Blame screen (`blame_view`)        | `<CR>` parent commit · `<BS>` child commit · `d` commit diff · `D` project diff · `<C-j>`/`<C-k>` next/previous segment                                                                                                     |
| Stash (`stash_view`)               | `n` add · `a` apply · `p` pop · `d` drop · `D` clear all                                                                                                                                                                    |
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

v1 configurations keep working and show a one-time deprecation notice. VGit v2 requires Neovim 0.13+ and no longer needs `plenary.nvim`. Preview functions became `:VGit` commands, and v1 function and setting names are mapped automatically.

Run `:help vgit-upgrading` for function and setting mappings and the default keys that changed.

## Development

```bash
make test-unit          # unit specs
make test-scenario      # real-editor scenario tests
make architecture       # module boundary checks
make check              # luacheck and stylua format check
make test               # unit and scenario tests
```

The scenario harness is documented in [tests/README.md](tests/README.md). Demo recordings are scripted with VHS in `assets/recordings/`; regenerate them with `make recordings`. Outputs go to `assets/recordings/out/` and are ignored by Git.

## License

MIT
