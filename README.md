<div align="center">
  <h1>VGit</h1>
  
  <table>
      <tr>
          <td>
              <strong>Visual Git Plugin for Neovim to enhance your git experience</strong>
          </tr>
      </td>
  </table>
  
  [![Lua](https://img.shields.io/badge/Lua-blue.svg?style=for-the-badge&logo=lua)](http://www.lua.org)
  [![Neovim](https://img.shields.io/badge/Neovim%200.13+-green.svg?style=for-the-badge&logo=neovim)](https://neovim.io)
  
  <a href="https://github.com/tanvirtin/vgit.nvim/actions?query=workflow%3ACI">
      <img src="https://github.com/tanvirtin/vgit.nvim/workflows/CI/badge.svg?branch=main" alt="CI" />
  </a>
  <a href="https://opensource.org/licenses/MIT">
      <img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="License" />
  </a>
</div>

<br />

<p align="center">
  VGit's feature views are designed to be lightning-fast. Whether you're diving into a file's history, comparing changes, or managing stashes.
</p>

### Status — `:VGit status`
---

Every staged, unstaged and untracked change in the workspace, grouped by repository. Stage, unstage, reset and commit whole files or single hunks without leaving the view. `:VGit diff` shows the same changes read-only, and accepts refs (`:VGit diff main..HEAD`).

![Status](https://github.com/user-attachments/assets/68d7e6bf-06da-4279-95b7-5baea5303c1f)

### Log — `:VGit log`
---

Search the history of the current branch and open any commit. `:VGit show <commit>` opens a commit directly.

![Log](https://github.com/user-attachments/assets/187ec555-47c4-4c43-b52f-aa5cd9f7b04c)

### Stash — `:VGit stash`
---

Preview, apply, pop and drop your stashes in one place.

![Stash](https://github.com/user-attachments/assets/b67b8594-c137-4497-915c-0c64595d8167)

### File Diff — `:VGit diff --buffer`
---

Compare the current buffer with its version in the Git index, opened at the hunk under the cursor. `:VGit hunk` shows just that hunk in a lens under the cursor line.

![File Diff](https://github.com/user-attachments/assets/103122f1-4748-417c-9318-f1934da0186c)

### Blame — `:VGit blame`
---

The author and commit of the line under the cursor. `:VGit blame --screen` opens the whole file's blame, where you can step back through parent commits.

![Blame](https://github.com/user-attachments/assets/990110ac-4ca8-416e-a600-49f903bd93af)

### File History — `:VGit log --buffer`
---

Every commit that touched the current file.

![File History](https://github.com/user-attachments/assets/0c4ddc13-2245-4a49-aa5f-6150f8a2fad1)

### Conflict Management

VGit simplifies conflict resolution by clearly highlighting different segments of a conflict and giving you the flexibility to choose the necessary changes,
making it easy to merge and resolve conflicts efficiently.

![Conflict Management](https://github.com/user-attachments/assets/8b4e2eb6-e0b6-4702-8aad-9c46fd345a71)

### Live Blame
---

Enable live blame annotations directly in your editor to see the author and commit for each line in real time. Perfect for understanding the evolution of code at a glance.

![Live blame](https://github.com/user-attachments/assets/2dc4c57d-c9d1-40d4-9f20-54a5f5cf1743)

**Requirements**
---

> [!IMPORTANT]
> Upgrading from v1? See [Upgrading from v1](#upgrading-from-v1). v1 configurations keep working.

- Neovim `0.13+` (VGit uses `vim.async`)
- Git `2.18.0+`
- Supported Operating Systems:
    - `linux-gnu*`
    - `Darwin`

**Installation**
---

Load VGit at startup and call setup once. Lazy loading is optional.

Using [vim-plug](https://github.com/junegunn/vim-plug) in `init.vim`

```vim
call plug#begin()
Plug 'nvim-tree/nvim-web-devicons'
Plug 'tanvirtin/vgit.nvim'
call plug#end()

lua require('vgit').setup()
```

Run `:PlugInstall` and restart Neovim.

Using [packer.nvim](https://github.com/wbthomason/packer.nvim)

```lua
use {
  'tanvirtin/vgit.nvim',
  requires = { 'nvim-tree/nvim-web-devicons' },
  config = function() require("vgit").setup() end,
}
```

Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  'tanvirtin/vgit.nvim',
  dependencies = { 'nvim-tree/nvim-web-devicons' },
  config = function() require("vgit").setup() end,
}
```

**Setup**
---
You must instantiate the plugin in order for the features to work.
```lua
require('vgit').setup()
```

> [!NOTE]
> Highlights, signs, keymappings are few examples of what can be configured in VGit.
> Advanced setting should only be used if you intend to change functionality 
> provided by default. 

---

<details><summary><b>Show advanced setup</b></summary>

```lua
require('vgit').setup({
  keymaps = {
    ['n <C-k>'] = function() require('vgit').hunk_up() end,
    {
      mode = 'n',
      key = '<C-j>',
      handler = 'hunk_down',
      desc = 'Go down in the direction of the hunk',
    },
    ['n <leader>gs'] = function() require('vgit').buffer_hunk_stage() end,
    ['n <leader>gr'] = function() require('vgit').buffer_hunk_reset() end,
    ['n <leader>gu'] = function() require('vgit').buffer_reset() end,
    ['n <leader>gx'] = function() require('vgit').toggle_diff_preference() end,
    ['n <leader>gp'] = function() vim.cmd('VGit hunk') end,
    ['n <leader>gb'] = function() vim.cmd('VGit blame') end,
    ['n <leader>gf'] = function() vim.cmd('VGit diff --buffer') end,
    ['n <leader>gh'] = function() vim.cmd('VGit log --buffer') end,
    ['n <leader>gd'] = function() vim.cmd('VGit status') end,
    ['n <leader>gl'] = function() vim.cmd('VGit log') end,
  },
  settings = {
    libgit2 = {
      enabled = false,
      path = '<path-to>/libgit2/lib/libgit2.dylib',
    },
    -- You can either allow corresponding mapping for existing hl, or re-define them yourself entirely.
    hls = {
      GitCount = 'Keyword',
      GitSymbol = 'CursorLineNr',
      GitTitle = 'Directory',
      GitSelected = 'QuickfixLine',
      GitBackground = 'Normal',
      GitAppBar = 'StatusLine',
      GitHeader = 'NormalFloat',
      GitFooter = 'NormalFloat',
      GitBorder = 'LineNr',
      GitLineNr = 'LineNr',
      GitComment = 'Comment',
      GitSignsAdd = {
        gui = nil,
        fg = '#d7ffaf',
        bg = nil,
        sp = nil,
        override = false,
      },
      GitSignsChange = {
        gui = nil,
        fg = '#7AA6DA',
        bg = nil,
        sp = nil,
        override = false,
      },
      GitSignsDelete = {
        gui = nil,
        fg = '#e95678',
        bg = nil,
        sp = nil,
        override = false,
      },
      GitSignsAddLn = 'DiffAdd',
      GitSignsDeleteLn = 'DiffDelete',
      GitWordAdd = {
        gui = nil,
        fg = nil,
        bg = '#5d7a22',
        sp = nil,
        override = false,
      },
      GitWordDelete = {
        gui = nil,
        fg = nil,
        bg = '#960f3d',
        sp = nil,
        override = false,
      },
      GitConflictCurrentMark = 'DiffAdd',
      GitConflictAncestorMark = 'Visual',
      GitConflictIncomingMark = 'DiffChange',
      GitConflictCurrent = 'DiffAdd',
      GitConflictAncestor = 'Visual',
      GitConflictMiddle = 'Visual',
      GitConflictIncoming = 'DiffChange',
    },
    live_blame = {
      enabled = true,
      debounce_ms = 200, -- Idle time after cursor movement, independent of updatetime
      format = function(blame, git_config)
        local author = blame.author
        if git_config['user.name'] == author then author = 'You' end
        if not blame.committed then return ' You • Uncommitted changes' end
        return string.format(' %s, %s • %s', author, blame:age().display, blame.commit_message)
      end,
    },
    live_gutter = {
      enabled = true,
      debounce_ms = 200,
      edge_navigation = true, -- This allows users to navigate within a hunk
    },
    git = {
      cmd = 'git',
      algorithm = 'myers', -- passed to git diff --diff-algorithm
    },
    scene = {
      disable_diagnostics = false, -- Hide diagnostics in diff buffers and while conflict markers remain
      diff_preference = 'unified', -- unified or split
      keymaps = {
        quit = '<esc>'
      }
    },
    hunks = {
      confirm_reset = true, -- Prompt before discarding a single hunk in diff views
      keymaps = {
        down = '<C-j>',
        up = '<C-k>',
      },
    },
    file_diff_view = { -- :VGit diff --buffer
      keymaps = {
        stage = 's',
        unstage = 'u',
        reset = 'r',
        stage_hunk = '<leader>s',
        unstage_hunk = '<leader>u',
        reset_hunk = '<leader>r',
        toggle_view = 't',
      },
    },
    hunk_lens = { -- :VGit hunk
      keymaps = {
        stage_hunk = 's',
        reset_hunk = 'r',
        jump = '<enter>',
      },
    },
    status_diff_view = { -- :VGit status
      keymaps = {
        stage = 's',
        unstage = 'u',
        reset = 'r',
        stage_hunk = '<leader>s',
        unstage_hunk = '<leader>u',
        reset_hunk = '<leader>r',
        stage_all = 'S',
        unstage_all = 'U',
        reset_all = '<leader>R',
        commit = 'C',
        commit_confirm = '<C-s>',
        commit_cancel = 'q',
        next_file = 'J',
        previous_file = 'K',
        toggle_view = 't',
        stash = 'n',
      },
    },
    project_diff_view = { -- :VGit diff
      keymaps = {
        jump = '<cr>',
        toggle_diff_preference = 'x',
        blame = 'b',
      },
    },
    stash_view = { -- :VGit stash
      keymaps = {
        add = 'n',
        apply = 'a',
        pop = 'p',
        drop = 'd',
        clear = 'D',
      },
    },
    blame_view = { -- :VGit blame --screen
      keymaps = {
        enter = '<CR>',
        back = '<BS>',
        diff = 'd',
        project_diff = 'D',
        down = '<C-j>',
        up = '<C-k>',
      },
    },
    signs = {
      priority = 10,
      definitions = {
        -- The sign definitions you provide will automatically be instantiated for you.
        GitConflictCurrentMark = {
          linehl = 'GitConflictCurrentMark',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitConflictAncestorMark = {
          linehl = 'GitConflictAncestorMark',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitConflictIncomingMark = {
          linehl = 'GitConflictIncomingMark',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitConflictCurrent = {
          linehl = 'GitConflictCurrent',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitConflictAncestor = {
          linehl = 'GitConflictAncestor',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitConflictMiddle = {
          linehl = 'GitConflictMiddle',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitConflictIncoming = {
          linehl = 'GitConflictIncoming',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitSignsAddLn = {
          linehl = 'GitSignsAddLn',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitSignsDeleteLn = {
          linehl = 'GitSignsDeleteLn',
          texthl = nil,
          numhl = nil,
          icon = nil,
          text = '',
        },
        GitSignsAdd = {
          texthl = 'GitSignsAdd',
          numhl = nil,
          icon = nil,
          linehl = nil,
          text = '┃',
        },
        GitSignsDelete = {
          texthl = 'GitSignsDelete',
          numhl = nil,
          icon = nil,
          linehl = nil,
          text = '┃',
        },
        GitSignsChange = {
          texthl = 'GitSignsChange',
          numhl = nil,
          icon = nil,
          linehl = nil,
          text = '┃',
        },
      },
      usage = {
        -- Please ensure these signs are defined.
        screen = {
          add = 'GitSignsAddLn',
          remove = 'GitSignsDeleteLn',
          conflict_current_mark = 'GitConflictCurrentMark',
          conflict_current = 'GitConflictCurrent',
          conflict_middle = 'GitConflictMiddle',
          conflict_incoming_mark = 'GitConflictIncomingMark',
          conflict_incoming = 'GitConflictIncoming',
          conflict_ancestor_mark = 'GitConflictAncestorMark',
          conflict_ancestor = 'GitConflictAncestor'
        },
        main = {
          add = 'GitSignsAdd',
          remove = 'GitSignsDelete',
          change = 'GitSignsChange',
        },
      },
    },
    symbols = {
      void = '⣿',
      open = '',
      close = '',
    },
  }
})
```

</details>


## Library API

`require('vgit.api')` lets other plugins use vgit's diffing and diff views for any two texts. It needs no git repository and works before `setup()` is called. The data is plain tables with `schema = 1`; `require('vgit.diff')` and `require('vgit.patch')` expose the same projections without the Neovim adapter. The line engine is `vim.diff` inside Neovim and a pure-Lua Myers diff elsewhere; pass `engine = 'lua'` to force the pure engine.

```lua
local api = require('vgit.api')

-- A diff of two line arrays: plain data with schema = 1.
local diff = api.diff(old_lines, new_lines, { layout = 'split' })
-- diff.changes[i]: { lnum, buftype, type }
-- diff.words[i]:   { buftype, lnum, col, texts } -- word_add/word_delete roles
-- diff.stat:       { added, removed }

-- A patch ready to draw into any buffer at any row.
local patch = api.patch({ { filename = 'a.lua', old_lines = old_lines, new_lines = new_lines } }, {
  header = false, -- leave out the file name rows
  context = 3,    -- lines of context around each change
  syntax = true,  -- include Neovim treesitter captures for the file's language
  groups = true,  -- map semantic roles to vgit's Git* groups
})
-- patch.lines:      the text, one entry per row (removed lines have no '-')
-- patch.rows[i]:    { kind = 'context'|'add'|'remove'|'hunk'|'file'|'blank', old_lnum, new_lnum, filename, number }
-- patch.highlights: { row, col_start, col_end, role, line } relative to row 0:
--                   line backgrounds, changed words and syntax
-- patch.words:      { row, col, texts } changed words as overlay virt_text chunks;
--                   texts use word_add/word_delete roles
-- patch.stat:       { added, removed }
-- with groups = true, highlights and words carry Git* names and number is { text, hl }

-- A classic unified diff, for plain-text readers.
local text = api.patch_text({ { filename = 'a.lua', old_lines = old_lines, new_lines = new_lines } })

-- vgit's diff views for in-memory content: one file opens in the file diff view,
-- several in the project diff view. Repository actions (stage, reset, blame) are left out.
api.show({
  files = { { filename = 'a.lua', old_lines = old_lines, new_lines = new_lines } },
  layout = 'split', -- defaults to settings.scene.diff_preference
  keymaps = { { mode = 'n', key = 'a', handler = function(view) end } },
})
```

## Multiple Repositories

Open Neovim in a folder of repositories, or in a repository that contains other repositories, and VGit finds them the way VS Code does: the repository you are in, the repositories in its child folders, and the repositories of open buffers.

- `:VGit status` shows a group for each repository with changes. Staging, resetting and committing act on the repository of the selected file or group.
- `:VGit diff` shows the changes of every repository, with each path prefixed by its repository's name.
- Commands for one repository, such as `:VGit log`, `:VGit branch` and `:VGit stash`, use the repository of the open file. With no file open in a folder of repositories, they ask which one to use.
- `g:vgit_branch` follows the repository of the focused buffer.

Repository detection is configured under `settings.git`:

```lua
git = {
  -- true, 'sub_folders', 'open_buffers' or false
  auto_repository_detection = true,
  -- How many folder levels below the working directory to search
  repository_scan_max_depth = 1,
  -- Folder names that are never searched
  repository_scan_ignored_folders = { 'node_modules' },
},
```

The repository of the working directory and of the current file are always used.

## Status Line

Use `b:vgit_status`, a table containing the current buffer's number of `added`, `removed`, `changed` lines.

Example, showing `+added ~changed -removed` in git buffers and nothing elsewhere:
```viml
set statusline+=%{exists('b:vgit_status')?printf('+%d\ ~%d\ -%d',b:vgit_status.added,b:vgit_status.changed,b:vgit_status.removed):''}
```

## Commands

<img width="350" alt="VGit Commands" src="https://github.com/user-attachments/assets/f9718464-079b-42ea-a04f-084d8de1df18" />
<br />

| Command | Description |
|---------|-------------|
| `:VGit status` | Staged, unstaged and untracked changes. Stage, unstage, reset, commit and stash from one view. |
| `:VGit diff [--staged] [--buffer] [<ref>[..<ref>]] [-- <files>]` | Changes of the workspace, of a file, or between refs. With `--buffer`, the current file opened at the hunk under the cursor. |
| `:VGit hunk` | The hunk under the cursor, in a lens below the cursor line. `s` stages it, `r` resets it in the buffer, `<enter>` jumps to it. |
| `:VGit blame [--screen] [<file>] [<line>]` | Blame of the line under the cursor; `<enter>` opens its commit. `--screen` opens the whole file's blame. |
| `:VGit log [--buffer \| <file>]` | Searchable history of the current branch; mark commits with `<Tab>` to open them together. With a file, every revision of that file in one view. |
| `:VGit show [<commit>...] [-- <files>]` | The changes of one or more commits (default `HEAD`), optionally only `<files>`. |
| `:VGit commit` | Commit staged changes with `:write` or `<C-s>`. |
| `:VGit stash [add \| apply [n] \| pop [n] \| drop [n] \| clear]` | Opens the stash view, or runs the stash action directly. In the view, `<Esc>` leaves the search, `j`/`k` pick a stash, and `a`/`p`/`d`/`D` apply, pop, drop or clear. |
| `:10,20VGit blame` | Show blame for the selected lines. |
| `:10,20VGit log` | List commits that changed those lines using `git log -L`. |
| `:VGit link [copy \| open] [remote]` | Copy or open a GitHub.com or GitLab.com link to the current line or range at HEAD. Defaults to `origin`. |
| `:VGit remote [list]` | List remote names. Use `add NAME URL`, `rename OLD NEW` or `remove NAME` to manage them. |
| `:VGit remote fetch \| pull \| push [remote] [refspec]` | Exchange changes with a remote, for example `:VGit remote fetch origin`. |
| `:VGit branch` | Branches of the repository. |
| `:VGit worktree [add <path> [<branch>] \| remove <path> \| switch <path>]` | Worktrees of the repository. |
| `:VGit debug on \| off \| status \| open` | Debug logging. |

## Functions

Every function is also a `:VGit` subcommand, and can be named as a string in `keymaps`.

| Function Name | Description |
|---------------|-------------|
| `help` | Help for the open view, or `:help vgit`. |
| `setup` | Sets VGit up for you. This plugin cannot be used before this function has been called. |
| `hunk_up` / `hunk_down` | Moves the cursor to the previous / next hunk or conflict. |
| `buffer_hunk_stage` | Stages the hunk under the cursor. |
| `buffer_hunk_reset` | Resets the hunk under the cursor to what exists in HEAD. |
| `buffer_stage` / `buffer_unstage` | Stages / unstages all changes in the current buffer. |
| `buffer_reset` | Resets the buffer to the version in HEAD. |
| `buffer_conflict_accept_both` | Accepts both changes from the conflict under the cursor. |
| `buffer_conflict_accept_current` | Accepts the current changes from the conflict under the cursor. |
| `buffer_conflict_accept_incoming` | Accepts the incoming changes from the conflict under the cursor. |
| `toggle_diff_preference` | Switches between "split" and "unified" diff. |
| `toggle_live_gutter` | Enables/disables git gutter signs. |
| `toggle_live_blame` | Enables/disables live blame. |

## Upgrading from v1

v1 configurations keep working. Each v1 name below still works and shows a deprecation notice once; they will be removed in v3.

**Requirements.** Neovim `0.13+` (was `0.10+`). `plenary.nvim` is no longer needed. If you have to stay on an older Neovim, pin VGit to a v1 tag.

**Functions.** The preview functions became `:VGit` commands. Keymaps naming them (`'buffer_blame_preview'`, `require('vgit').project_diff_preview()`) still work.

| v1 function | v2 command |
|-------------|------------|
| `buffer_hunk_preview` | `:VGit hunk` |
| `buffer_diff_preview` | `:VGit diff --buffer` |
| `buffer_blame_preview` | `:VGit blame` |
| `buffer_history_preview` | `:VGit log --buffer` |
| `project_diff_preview` | `:VGit status` (stage, unstage, reset, commit) or `:VGit diff` (read-only) |
| `project_logs_preview` | `:VGit log` |
| `project_commit_preview` | `:VGit commit` |
| `project_commits_preview <commits>` | `:VGit show <commits> [-- <file>]` |
| `project_stash_preview` | `:VGit stash` |
| `toggle_tracing` | `:VGit debug on` / `:VGit debug off` |

**Settings.** v1 settings are moved to their v2 names when `setup()` runs. VGit lists any v1 setting it cannot map: `project_logs_preview.keymaps` (the log loads more as you scroll) and `project_diff_preview.keymaps.toggle_focus`.

| v1 setting | v2 setting | Renamed keymaps |
|------------|------------|-----------------|
| `diff_preview` | `file_diff_view` | `buffer_stage` → `stage`, `buffer_unstage` → `unstage`, `buffer_hunk_stage` → `stage_hunk`, `buffer_hunk_unstage` → `unstage_hunk`, `buffer_hunk_reset` → `reset_hunk` |
| `project_diff_preview` | `status_diff_view` | `buffer_stage` → `stage`, `buffer_unstage` → `unstage`, `buffer_reset` → `reset`, `buffer_hunk_stage` → `stage_hunk`, `buffer_hunk_unstage` → `unstage_hunk`, `buffer_hunk_reset` → `reset_hunk`, `next` → `next_file`, `previous` → `previous_file` |
| `project_stash_preview` | `stash_view` | unchanged |
| `project_commit_preview` | `status_diff_view` | `save` → `commit_confirm` |
| `project_logs_preview` | none | |

**Default keys.** If you never customized these, the defaults changed:

| View | v1 | v2 |
|------|----|----|
| File diff | `S` / `U` / `R` file, `s` / `u` / `r` hunk | `s` / `u` / `r` file, `<leader>s` / `<leader>u` / `<leader>r` hunk |
| Status | `gs` / `gu` / `gr` hunk, `R` reset all | `<leader>s` / `<leader>u` / `<leader>r` hunk, `<leader>R` reset all |
| Stash | `A` add, `C` clear | `n` add, `D` clear |
| Commit | `S` save | `<C-s>` confirm, `q` cancel |

To restore the v1 keys, set them in the v2 settings, for example:

```lua
require('vgit').setup({
  settings = {
    file_diff_view = {
      keymaps = { stage = 'S', unstage = 'U', reset = 'R', stage_hunk = 's', unstage_hunk = 'u', reset_hunk = 'r' },
    },
    status_diff_view = {
      keymaps = { stage_hunk = 'gs', unstage_hunk = 'gu', reset_hunk = 'gr', reset_all = 'R' },
    },
    stash_view = { keymaps = { add = 'A', clear = 'C' } },
  },
})
```
