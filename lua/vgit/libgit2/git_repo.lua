local ffi = require('ffi')

local lazy = require('vgit.core.lazy')

local libgit2 = lazy('vgit.libgit2')
local git_repo = lazy('vgit.git.git_repo')

local git_has = git_repo.has
local git_exists = git_repo.exists
local git_ignores = git_repo.ignores
local git_discover = git_repo.discover

local function strip_trailing_slashes(path)
  if path == '/' then return path end
  return (path:gsub('/+$', ''))
end

local function resolve_search_dir(filepath)
  if not filepath then return vim.uv.cwd() end

  local stat = vim.uv.fs_stat(filepath)
  if stat and stat.type ~= 'directory' then return strip_trailing_slashes(vim.fn.fnamemodify(filepath, ':p:h')) end

  return strip_trailing_slashes(vim.fn.fnamemodify(filepath, ':p'))
end

local function open_repository(reponame)
  local repo_ptr = ffi.new('git_repository*[1]')
  local ret = libgit2.cli.git_repository_open_ext(repo_ptr, reponame, 1, nil)
  if ret ~= 0 then
    local _, err = libgit2.error()
    return nil, err
  end
  return repo_ptr, nil
end

local function has_in_index(repo, filename)
  local index_ptr = ffi.new('git_index*[1]')
  local ret = libgit2.cli.git_repository_index(index_ptr, repo)
  if ret ~= 0 then
    local _, err = libgit2.error()
    return nil, err
  end

  local entry = libgit2.cli.git_index_get_bypath(index_ptr[0], filename, 0)
  libgit2.cli.git_index_free(index_ptr[0])
  return entry ~= nil, nil
end

function git_repo.discover(filepath, opts)
  if not libgit2.is_enabled() then return git_discover(filepath, opts) end

  opts = opts or {}
  local git_dirname = opts.git_dirname
  local search_dir = resolve_search_dir(filepath)

  local buf = ffi.new('git_buf')
  local ret = libgit2.cli.git_repository_discover(buf, search_dir, 1, nil)
  if ret ~= 0 then
    local _, err = libgit2.error()
    libgit2.cli.git_buf_dispose(buf)
    return nil, err
  end

  if buf.ptr == nil then
    libgit2.cli.git_buf_dispose(buf)
    return nil, { '.git discovery failed' }
  end

  local dirname = strip_trailing_slashes(ffi.string(buf.ptr))
  libgit2.cli.git_buf_dispose(buf)

  if not dirname or dirname == '' then return nil, { '.git discovery failed' } end
  if git_dirname == true then return dirname end

  local repo_ptr = ffi.new('git_repository*[1]')
  local open_ret = libgit2.cli.git_repository_open_ext(repo_ptr, dirname, 0, nil)
  if open_ret ~= 0 then
    local result = strip_trailing_slashes(dirname:gsub('%.git/?$', ''))
    return result
  end

  local workdir = libgit2.cli.git_repository_workdir(repo_ptr[0])
  if workdir == nil then
    libgit2.cli.git_repository_free(repo_ptr[0])
    local result = strip_trailing_slashes(dirname:gsub('%.git/?$', ''))
    return result
  end

  local result = strip_trailing_slashes(ffi.string(workdir))
  libgit2.cli.git_repository_free(repo_ptr[0])
  return result
end

function git_repo.exists(filepath)
  if not libgit2.is_enabled() then return git_exists(filepath) end
  local reponame, err = git_repo.discover(filepath, { git_dirname = true })
  if err then return false end
  return reponame ~= nil
end

function git_repo.ignores(reponame, filename)
  if not libgit2.is_enabled() then return git_ignores(reponame, filename) end

  if not reponame then return nil, { 'reponame is required' } end
  if not filename then return nil, { 'filename is required' } end

  local repo_ptr, err = open_repository(reponame)
  if not repo_ptr then return nil, err end

  local ignored_ptr = ffi.new('int[1]')
  local ret = libgit2.cli.git_ignore_path_is_ignored(ignored_ptr, repo_ptr[0], filename)
  if ret ~= 0 then
    local _, ignore_err = libgit2.error()
    libgit2.cli.git_repository_free(repo_ptr[0])
    return nil, ignore_err
  end

  libgit2.cli.git_repository_free(repo_ptr[0])
  return ignored_ptr[0] == 1
end

function git_repo.has(reponame, filename, commit)
  if not libgit2.is_enabled() then return git_has(reponame, filename, commit) end

  if not reponame then return nil, { 'reponame is required' } end
  if not filename then return nil, { 'filename is required' } end
  commit = commit or 'HEAD'

  local repo_ptr, err = open_repository(reponame)
  if not repo_ptr then return nil, err end

  if commit == 'index' then
    local found, index_err = has_in_index(repo_ptr[0], filename)
    libgit2.cli.git_repository_free(repo_ptr[0])
    if index_err then return nil, index_err end
    return found
  end

  local object_ptr = ffi.new('git_object*[1]')
  local ret = libgit2.cli.git_revparse_single(object_ptr, repo_ptr[0], commit)
  if ret ~= 0 then
    local _, parse_err = libgit2.error()
    libgit2.cli.git_repository_free(repo_ptr[0])
    return nil, parse_err
  end

  if libgit2.cli.git_object_type(object_ptr[0]) ~= 1 then
    libgit2.cli.git_object_free(object_ptr[0])
    libgit2.cli.git_repository_free(repo_ptr[0])
    return nil, { 'Reference does not point to a commit' }
  end

  local tree_ptr = ffi.new('git_tree*[1]')
  local commit_obj = ffi.cast('git_commit *', object_ptr[0])
  ret = libgit2.cli.git_commit_tree(tree_ptr, commit_obj)
  if ret ~= 0 then
    local _, tree_err = libgit2.error()
    libgit2.cli.git_object_free(object_ptr[0])
    libgit2.cli.git_repository_free(repo_ptr[0])
    return nil, tree_err
  end

  local entry_ptr = ffi.new('git_tree_entry*[1]')
  ret = libgit2.cli.git_tree_entry_bypath(entry_ptr, tree_ptr[0], filename)
  local found = ret == 0
  local lookup_err
  if ret ~= 0 and ret ~= -3 then
    local _, lib_err = libgit2.error()
    lookup_err = lib_err
  end

  if found then libgit2.cli.git_tree_entry_free(entry_ptr[0]) end
  libgit2.cli.git_object_free(object_ptr[0])
  libgit2.cli.git_tree_free(tree_ptr[0])
  libgit2.cli.git_repository_free(repo_ptr[0])

  if lookup_err then return nil, lookup_err end
  return found
end

return git_repo
