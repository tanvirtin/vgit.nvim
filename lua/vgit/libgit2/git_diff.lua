local lazy = require('vgit.core.lazy')

local libgit2 = lazy('vgit.libgit2')
local libgit2_diff = lazy('vgit.libgit2.diff')
local git_diff = lazy('vgit.git.git_diff')

local original_range = git_diff.range_hunk_entries
local original_staged = git_diff.staged_hunk_entries
local original_unstaged = git_diff.unstaged_hunk_entries

local function valid_ref(ref)
  if ref == nil then return true end
  return type(ref) == 'string' and ref:match('^%s*$') == nil
end

local function can_use_native()
  return libgit2.is_enabled() and libgit2_diff.supports_current_algorithm()
end

function git_diff.range_hunk_entries(reponame, from_ref, to_ref)
  if not can_use_native() or from_ref == nil or not valid_ref(from_ref) or not valid_ref(to_ref) then
    return original_range(reponame, from_ref, to_ref)
  end

  local spec = { from_ref = from_ref, context_lines = 3 }
  local kind
  if to_ref ~= nil then
    kind = 'tree_to_tree'
    spec.to_ref = to_ref
  else
    kind = 'tree_to_workdir_with_index'
  end
  return libgit2_diff.hunk_entries(reponame, kind, spec)
end

function git_diff.staged_hunk_entries(reponame)
  if not can_use_native() then return original_staged(reponame) end

  return libgit2_diff.hunk_entries(reponame, 'tree_to_index', { from_ref = 'HEAD', context_lines = 3 })
end

function git_diff.unstaged_hunk_entries(reponame)
  if not can_use_native() then return original_unstaged(reponame) end

  return libgit2_diff.hunk_entries(reponame, 'index_to_workdir', { context_lines = 3 })
end

return git_diff
