local lazy = require('vgit.core.lazy')

local console = lazy('vgit.core.console')
local resolve_repository = require('vgit.cli.commands.resolve_repository')

local remote = {}

function remote._list_names(repo)
  local remotes, err = repo:remotes()
  if err then return nil, err end
  local names = {}
  for _, item in ipairs(remotes) do
    names[#names + 1] = item:name()
  end
  return #names > 0 and table.concat(names, ', ') or 'No remotes'
end

function remote.run(repo, args)
  local action, name, value = unpack(args)
  action = action or 'list'
  if #args > 3 or (name and name:match('^%-')) or (value and value:match('^%-')) then
    return nil, { 'Expected a remote name and optional argument without flags' }
  end

  if action == 'list' and not name then return remote._list_names(repo) end
  if action == 'add' and value then return repo:add_remote(name, value) end
  if action == 'remove' and name and not value then return repo:remove_remote(name) end
  if action == 'rename' and value then return repo:remote(name):rename(value) end
  if action == 'fetch' or action == 'push' or action == 'pull' then return repo[action](repo, name, value) end
  return nil, { 'Usage: VGit remote [list|add NAME URL|remove NAME|rename OLD NEW|fetch|pull|push]' }
end

function remote.execute(args)
  local repo, err = resolve_repository()
  if err then return console.error(err) end
  local result, failure = remote.run(repo, args)
  if failure then return console.error(failure) end
  console.info(type(result) == 'string' and result or 'Remote operation completed')
end

return remote
