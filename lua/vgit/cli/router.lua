local lazy = require('vgit.core.lazy')

local console = lazy('vgit.core.console')

local router = {}

local porcelain = require('vgit.cli.GitPorcelain')()

function router.has_command(name)
  return porcelain:get_command(name) ~= nil
end

function router.list_commands()
  return porcelain:list_commands()
end

function router.completions(name, prefix, first_arg)
  local command = porcelain:get_command(name)
  if not command then return {} end
  if command.subcommands and not vim.startswith(prefix, '-') then return command.subcommands end
  if not first_arg and not command.multiple_options then return {} end

  local options = {}
  for option in pairs(command.options or {}) do
    options[#options + 1] = '--' .. option:gsub('_', '-')
  end
  table.sort(options)
  return options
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

  if not router.has_command(command) then
    console.error('Unknown command: ' .. command)
    return
  end

  local ok, handler = pcall(require, 'vgit.cli.commands.' .. command)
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
  local command = porcelain:get_command(args[1])
  if not command or not command.range then return console.error('Ranges are supported for blame, log and link') end
  router.execute(args, { first, last })
end

return router
