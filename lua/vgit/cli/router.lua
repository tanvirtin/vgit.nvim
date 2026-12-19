local lazy = require('vgit.core.lazy')

local console = lazy('vgit.core.console')

local router = {}

local COMMAND_MAP = {
  link = 'vgit.cli.commands.link',
  remote = 'vgit.cli.commands.remote',
  diff = 'vgit.cli.commands.diff',
  blame = 'vgit.cli.commands.blame',
  hunk = 'vgit.cli.commands.hunk',
  status = 'vgit.cli.commands.status',
  show = 'vgit.cli.commands.show',
  branch = 'vgit.cli.commands.branch',
  log = 'vgit.cli.commands.log',
  debug = 'vgit.cli.commands.debug',
  stash = 'vgit.cli.commands.stash',
  worktree = 'vgit.cli.commands.worktree',
  commit = 'vgit.cli.commands.commit',
}

local SUBCOMMANDS = {
  link = { 'copy', 'open' },
  remote = { 'list', 'add', 'remove', 'rename', 'fetch', 'push', 'pull' },
  debug = { 'on', 'off', 'status', 'open' },
  stash = { 'add', 'apply', 'pop', 'drop', 'clear' },
  worktree = { 'add', 'remove', 'switch' },
}

local RANGE_COMMANDS = {
  buffer_history_preview = 'log',
  buffer_blame_preview = 'blame',
  blame = 'blame',
  log = 'log',
  link = 'link',
}

function router.has_command(name)
  return COMMAND_MAP[name] ~= nil
end

function router.list_commands()
  return vim.tbl_keys(COMMAND_MAP)
end

function router.get_subcommands(name)
  return SUBCOMMANDS[name]
end

function router.execute(args, range)
  if not args or #args == 0 then
    console.error('No command provided')
    return
  end

  local command = args[1]
  local command_args = {}
  for i = 2, #args do
    table.insert(command_args, args[i])
  end

  local handler_module = COMMAND_MAP[command]
  if not handler_module then
    console.error('Unknown command: ' .. command)
    return
  end

  local ok, handler = pcall(require, handler_module)
  if not ok then
    console.error('Failed to load command: ' .. command .. ': ' .. tostring(handler))
    return
  end
  if type(handler.execute) ~= 'function' then
    console.error('Failed to load command: ' .. command)
    return
  end

  handler.execute(command_args, range)
end

function router.execute_range(args, first, last)
  local command = RANGE_COMMANDS[args[1]]
  if not command then return console.error('Ranges are supported for blame, log and link') end
  router.execute({ command, unpack(args, 2) }, { first, last })
end

return router
