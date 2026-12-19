local lazy = require('vgit.core.lazy')

local GitCommit = lazy('vgit.git.GitCommit')
local git_status = lazy('vgit.git.git_status')
local GitQueryBuilder = lazy('vgit.git.GitQueryBuilder')

local git_log = { format = '"%H\x1F%P\x1F%at\x1F%an\x1F%ae\x1F%s"' }

local function parse_log_line(line, reponame, revision_count)
  local parts = vim.split(line, '\x1F')
  local parents = vim.split(parts[2], ' ')
  local revision = revision_count and string.format('HEAD~%s', revision_count)

  local parent_hash = parents[1]
  if parent_hash == '' then parent_hash = nil end
  local parent_hashes = parts[2] ~= '' and parts[2] or nil

  return GitCommit({
    hash = parts[1]:sub(2, #parts[1]),
    parent_hash = parent_hash,
    parent_hashes = parent_hashes,
    author = parts[4],
    author_mail = parts[5],
    author_time = tonumber(parts[3]),
    message = parts[6]:sub(1, #parts[6] - 1),
    repository = reponame,
    context = {
      revision = revision,
    },
  })
end

function git_log.get(reponame, commit)
  if not reponame then return nil, { 'reponame is required' } end
  if not commit then return nil, { 'commit is required' } end

  local result, err = GitQueryBuilder(reponame):show(commit):pretty(git_log.format):no_patch():execute()

  if err then return nil, err end
  if not result or #result == 0 then return nil, { 'no log entry found' } end
  return parse_log_line(result[1], reponame)
end

function git_log.list(reponame, opts)
  opts = opts or {}

  if not reponame then return nil, { 'reponame is required' } end

  local filename = opts.filename
  local pagination = opts.pagination

  local query = GitQueryBuilder(reponame):log():pretty(git_log.format)

  if opts.grep then
    query:option('grep', opts.grep)
    query:option('regexp-ignore-case')
  end

  if opts.name_status then
    query:option('name-status')
    if filename then query:option('follow') end
  end

  if pagination then query:paginate(pagination.count, pagination.skip) end

  if opts.range then
    query:raw_arg('--no-patch'):raw_arg(string.format('-L%d,%d:%s', opts.range[1], opts.range[2], filename))
  elseif filename then
    query:file(filename)
  end

  local result, err = query:execute()
  if err then return nil, err end

  if opts.name_status then return git_log._parse_name_status(result, reponame), nil end

  local result_len = #result
  local commits = {}
  for i = 1, result_len do
    commits[i] = parse_log_line(result[i], reponame, i - 1)
  end

  return commits
end

function git_log._parse_name_status(result, reponame)
  local commits = {}
  local commit = nil

  for i = 1, #result do
    local line = result[i]
    if line:sub(1, 1) == '"' then
      commit = parse_log_line(line, reponame, #commits)
      commit.files = {}
      commits[#commits + 1] = commit
    elseif commit and line ~= '' then
      local file = git_status.parse_name_status(line)
      if file then commit.files[#commit.files + 1] = file end
    end
  end

  return commits
end

return git_log
