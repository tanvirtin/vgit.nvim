local lazy = require('vgit.core.lazy')

local Buffer = lazy('vgit.core.Buffer')
local console = lazy('vgit.core.console')
local navigation = lazy('vgit.core.navigation')
local repository = lazy('vgit.git.repository')
local normalize_file_path = require('vgit.cli.commands.normalize_file_path')

local link = {}

function link.parse_args(args)
  local action = args[1] or 'copy'
  if #args > 2 or (action ~= 'copy' and action ~= 'open') or (args[2] and args[2]:match('^%-')) then
    return nil, 'Usage: VGit link [copy|open] [remote]'
  end
  return { action = action, remote = args[2] or 'origin' }
end

function link.build_url(remote, hash, file, range)
  local host, path = remote:match('^git@([%w%.%-]+):(.+)$')
  if not host then
    host, path = remote:gsub('^ssh://git@', 'https://'):match('^https?://([^/]+)/(.+)$')
  end
  if not host then return nil end
  host = host:gsub('^.*@', '')
  local gitlab = host == 'gitlab.com'
  if not gitlab and host ~= 'github.com' then return nil end
  path = path:gsub('%.git$', '')
  local anchor = '#L' .. range[1]
  if range[2] ~= range[1] then anchor = anchor .. (gitlab and '-' or '-L') .. range[2] end
  local escaped = file:gsub('[^%w%-%._~/]', function(c)
    return string.format('%%%02X', c:byte())
  end)
  return 'https://' .. host .. '/' .. path .. (gitlab and '/-/blob/' or '/blob/') .. hash .. '/' .. escaped .. anchor
end

function link._resolve_url(remote_name, range)
  local file = Buffer(0):get_name()
  if file == '' then return nil, 'Not in a file buffer' end
  local line = navigation.get_current_lnum()
  local repo, err = repository.for_path(file)
  if err then return nil, err end
  local remote, remote_err = repo:remote(remote_name):url()
  if remote_err then return nil, remote_err end
  local hash, head_err = repo:refs():head()
  if head_err then return nil, head_err end
  local filename = normalize_file_path(file, repo:get_path())
  local url = link.build_url(remote, hash, filename, range or { line, line })
  if not url then return nil, 'Expected a GitHub.com or GitLab.com remote' end
  return url
end

function link.execute(args, range)
  local opts, err = link.parse_args(args)
  if err then return console.error(err) end
  local url, url_err = link._resolve_url(opts.remote, range)
  if url_err then return console.error(url_err) end
  if opts.action == 'open' then
    local _, open_err = navigation.open_url(url)
    if open_err then console.error(open_err) end
  else
    navigation.copy_url(url)
    console.info(url)
  end
end

return link
