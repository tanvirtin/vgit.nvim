local ffi = require('ffi')

local lazy = require('vgit.core.lazy')

local libgit2 = lazy('vgit.libgit2')
local git_conflict = lazy('vgit.git.git_conflict')

local git_has_conflict = git_conflict.has_conflict

function git_conflict.has_conflict(reponame, filename)
  if not libgit2.is_enabled() then return git_has_conflict(reponame, filename) end

  if not reponame then return nil, { 'reponame is required' } end
  if not filename then return nil, { 'filename is required' } end

  local repo_ptr = ffi.new('git_repository*[1]')
  local ret = libgit2.cli.git_repository_open_ext(repo_ptr, reponame, 1, nil)
  if ret ~= 0 then return libgit2.error() end

  local index_ptr = ffi.new('git_index*[1]')
  ret = libgit2.cli.git_repository_index(index_ptr, repo_ptr[0])
  if ret ~= 0 then
    local _, index_err = libgit2.error()
    libgit2.cli.git_repository_free(repo_ptr[0])
    return nil, index_err
  end

  local entries = ffi.new('const git_index_entry *[3]')
  ret = libgit2.cli.git_index_conflict_get(entries, entries + 1, entries + 2, index_ptr[0], filename)
  local lookup_err
  if ret ~= 0 and ret ~= -3 then
    local _, lib_err = libgit2.error()
    lookup_err = lib_err
  end -- GIT_ENOTFOUND means no conflict

  libgit2.cli.git_index_free(index_ptr[0])
  libgit2.cli.git_repository_free(repo_ptr[0])

  if lookup_err then return nil, lookup_err end
  return ret == 0, nil
end

return git_conflict
