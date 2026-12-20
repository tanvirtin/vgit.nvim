local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local Buffer = lazy('vgit.core.Buffer')
local console = lazy('vgit.core.console')
local repository = lazy('vgit.git.repository')
local display_service = lazy('vgit.ui.display_service')
local resolve_repository = require('vgit.cli.commands.resolve_repository')
local normalize_file_path = require('vgit.cli.commands.normalize_file_path')

local log_command = {}

function log_command.parse_args(args)
  local opts = {
    file = nil,
    buffer = false,
    flags = {},
  }

  for _, arg in ipairs(args or {}) do
    if arg == '--buffer' or arg == '%' then
      opts.buffer = true
    elseif arg == '--preview' then
      opts.preview = true
    elseif arg:match('^%-') then
      table.insert(opts.flags, arg)
    else
      opts.file = arg
    end
  end

  return opts
end

function log_command._find_file(opts)
  if not opts.buffer then return opts.file, nil end

  local filename = Buffer(0):get_name()
  if not filename or filename == '' then return nil, 'Buffer has no file associated with it' end

  return filename, nil
end

function log_command._find_repository(file)
  if file then return repository.for_path(file) end

  return resolve_repository()
end

log_command.execute = event.async(function(args, range)
  local opts = log_command.parse_args(args)
  if range then opts.buffer = true end

  if #opts.flags > 0 then
    console.info(string.format('Unsupported option: %s', table.concat(opts.flags, ' ')))
    return
  end

  local file, file_err = log_command._find_file(opts)
  if file_err then
    console.error(file_err)
    return
  end

  event.await()

  local repo, repo_err = log_command._find_repository(file)
  if repo_err then
    console.error(repo_err)
    return
  end

  local history = repo:history({
    count = 100,
    path = file and normalize_file_path(file, repo:get_path()) or nil,
    name_status = file ~= nil and not range,
    range = range,
  })

  local commits, commits_err = history:commits()
  if commits_err then
    if not repo:refs():has_commits() then
      console.info('No commits yet')
      return
    end
    console.error(commits_err)
    return
  end

  if not commits or #commits == 0 then
    console.info('No commits found')
    return
  end

  if file and not range then
    display_service.show_commits(repo, commits)
    return
  end

  display_service.show_log({
    start_normal = opts.preview,
    commits = commits,
    history = history,
    repo_path = repo:get_path(),
    repo = repo,
  })
end)

return log_command
