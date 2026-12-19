local lazy = require('vgit.core.lazy')

local libgit2 = lazy('vgit.libgit2')
local libgit2_diff = lazy('vgit.libgit2.diff')
local git_hunks = lazy('vgit.git.git_hunks')

local original_list = git_hunks.list

local function can_use_native(opts)
  if not libgit2.is_enabled() then return false end
  if not libgit2_diff.supports_current_algorithm() then return false end
  if opts.filenames then return false end
  if type(opts.filename) ~= 'string' or opts.filename == '' then return false end
  return true
end

function git_hunks.list(reponame, opts)
  opts = opts or {}
  if not reponame then return nil, { 'reponame is required' } end

  local filenames = opts.filenames
  if filenames and #filenames ~= 2 then return nil, { 'incorrect number of files provided' } end
  if not can_use_native(opts) then return original_list(reponame, opts) end

  local parent = opts.parent
  local current = opts.current
  local kind
  local spec = {
    pathspec = opts.filename,
    context_lines = 0,
  }

  if parent and current then
    kind = 'tree_to_tree'
    spec.from_ref = parent
    spec.to_ref = current
  elseif parent and not current then
    spec.from_ref = parent
    if opts.staged == true then
      kind = 'tree_to_index'
    else
      kind = 'tree_to_workdir_with_index'
    end
  elseif opts.staged == true then
    kind = 'tree_to_index'
    spec.from_ref = 'HEAD'
  else
    kind = 'index_to_workdir'
  end

  return libgit2_diff.hunk_list(reponame, kind, spec)
end

return git_hunks
