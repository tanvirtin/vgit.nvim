local lazy = require('vgit.core.lazy')

local Object = lazy('vgit.core.Object')

local GitPorcelain = Object:extend()

-- Each key corresponds to a handler in vgit.cli.commands.
local GIT_COMMANDS = {
  branch = {},
  commit = {},
  hunk = {},
  show = {},
  debug = { subcommands = { 'on', 'off', 'status', 'open' } },
  link = { range = true, subcommands = { 'copy', 'open' } },
  remote = { subcommands = { 'list', 'add', 'remove', 'rename', 'fetch', 'push', 'pull' } },
  worktree = { subcommands = { 'add', 'remove', 'switch' } },
  status = {
    options = { preview = { type = 'boolean', description = 'Focus the diff on open' } },
  },
  log = {
    range = true,
    options = {
      buffer = { type = 'boolean', description = 'Show history for the current buffer' },
      preview = { type = 'boolean', description = 'Start in normal mode' },
    },
  },
  stash = {
    subcommands = { 'add', 'apply', 'pop', 'drop', 'clear' },
    options = { preview = { type = 'boolean', description = 'Start in normal mode' } },
  },
  diff = {
    multiple_options = true,
    description = 'Show working, staged or committed changes',
    options = {
      cached = { type = 'boolean', description = 'Show staged changes' },
      staged = { type = 'boolean', description = 'Alias for --cached' },

      buffer = {
        type = 'number',
        description = 'Buffer number to diff (0 = current, defaults to current if flag present)',
        optional_value = true,
        default_when_present = 0,
      },
    },
  },

  blame = {
    range = true,
    description = 'Show what revision and author last modified the current line',
    options = {
      screen = { type = 'boolean', description = 'Open the full blame screen' },
    },
  },
}

GitPorcelain._commands = GIT_COMMANDS

function GitPorcelain:list_commands()
  return vim.tbl_keys(self._commands)
end

function GitPorcelain:get_command(command_name)
  return self._commands[command_name]
end

return GitPorcelain
