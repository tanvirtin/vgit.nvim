local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local console = lazy('vgit.core.console')
local display_service = lazy('vgit.ui.display_service')
local resolve_repository = require('vgit.cli.commands.resolve_repository')
local normalize_file_path = require('vgit.cli.commands.normalize_file_path')

local show_command = {}

function show_command.parse_args(args)
  local opts = {
    commits = {},
    files = {},
    flags = {},
  }

  for i, arg in ipairs(args) do
    if arg == '--' then
      opts.files = vim.list_slice(args, i + 1)
      break
    elseif arg:match('^%-') then
      table.insert(opts.flags, arg)
    else
      table.insert(opts.commits, arg)
    end
  end

  if #opts.commits == 0 then opts.commits = { 'HEAD' } end

  return opts
end

show_command.execute = event.async(function(args)
  args = args or {}

  local opts = show_command.parse_args(args)

  if #opts.flags > 0 then
    console.info(string.format('Unsupported option: %s', table.concat(opts.flags, ' ')))
    return
  end

  event.await()

  local repo, repo_err = resolve_repository()
  if repo_err then
    console.error(repo_err)
    return
  end

  local files = vim.tbl_map(function(file)
    return normalize_file_path(file, repo:get_path())
  end, opts.files)

  local commits, commits_err = display_service.load_commits(repo, opts.commits, files)
  if commits_err then
    if not repo:refs():has_commits() then
      console.info('No commits yet')
      return
    end
    console.error(commits_err)
    return
  end

  display_service.show_commits(repo, commits)
end)

return show_command
