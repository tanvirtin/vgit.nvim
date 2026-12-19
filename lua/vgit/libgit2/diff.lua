local ffi = require('ffi')
local bit = require('bit')

local lazy = require('vgit.core.lazy')

local fs = lazy('vgit.core.fs')
local libgit2 = lazy('vgit.libgit2')
local GitHunk = lazy('vgit.git.GitHunk')
local git_setting = lazy('vgit.settings.git')

local GIT_DIFF_DISABLE_PATHSPEC_MATCH = bit.lshift(1, 12)
local GIT_DIFF_PATIENCE = bit.lshift(1, 28)
local GIT_DIFF_MINIMAL = bit.lshift(1, 29)
local GIT_OBJECT_TREE = 2
local GIT_DELTA_RENAMED = 4
local GIT_DELTA_COPIED = 5

local function algorithm_flags(algorithm)
  if algorithm == 'myers' then return 0 end
  if algorithm == 'patience' then return GIT_DIFF_PATIENCE end
  if algorithm == 'minimal' then return GIT_DIFF_MINIMAL end
  return nil
end

local M = {}

function M.supports_current_algorithm()
  local algorithm = git_setting:get('algorithm') or 'myers'
  return algorithm_flags(algorithm) ~= nil
end

local function peel_tree(repo, ref)
  local object_ptr = ffi.new('git_object*[1]')
  local ret = libgit2.cli.git_revparse_single(object_ptr, repo, ref)
  if ret ~= 0 then
    local _, err = libgit2.error()
    return nil, nil, err
  end

  local peeled_ptr = ffi.new('git_object*[1]')
  ret = libgit2.cli.git_object_peel(peeled_ptr, object_ptr[0], GIT_OBJECT_TREE)
  local err
  if ret ~= 0 then err = select(2, libgit2.error()) end
  libgit2.cli.git_object_free(object_ptr[0])

  if ret ~= 0 then return nil, nil, err end
  return ffi.cast('git_tree*', peeled_ptr[0]), peeled_ptr[0], nil
end

local function free_handle(handle)
  if handle.patch ~= nil then libgit2.cli.git_patch_free(handle.patch) end
  if handle.diff ~= nil then
    libgit2.cli.git_diff_free(handle.diff)
    handle.diff = nil
  end
  for i = 1, #handle.trees do
    libgit2.cli.git_object_free(handle.trees[i])
  end
  handle.trees = {}
end

local function resolve_tree(repo, ref, handle)
  if not ref or ref == '' then return nil, nil end
  local tree, object, err = peel_tree(repo, ref)
  if not tree then return nil, err end
  handle.trees[#handle.trees + 1] = object
  return tree, nil
end

local function create_diff(repo, kind, spec)
  local opts = ffi.new('git_diff_options')
  local ret = libgit2.cli.git_diff_options_init(opts, 1)
  if ret ~= 0 then return nil, (select(2, libgit2.error())) end

  local algorithm = spec.algorithm or git_setting:get('algorithm') or 'myers'
  local flags = algorithm_flags(algorithm)
  if not flags then return nil, { 'unsupported diff algorithm: ' .. tostring(algorithm) } end

  opts.context_lines = spec.context_lines or 3

  local handle = { diff = nil, trees = {}, keep = { opts } }

  local path_buf, path_array
  if spec.pathspec and spec.pathspec ~= '' then
    flags = bit.bor(flags, GIT_DIFF_DISABLE_PATHSPEC_MATCH)
    path_buf = ffi.new('char[?]', #spec.pathspec + 1)
    ffi.copy(path_buf, spec.pathspec, #spec.pathspec)
    path_array = ffi.new('char *[1]')
    path_array[0] = path_buf
    opts.pathspec.strings = path_array
    opts.pathspec.count = 1
    handle.keep[2] = path_buf
    handle.keep[3] = path_array
  end
  opts.flags = flags

  local diff_ptr = ffi.new('git_diff*[1]')
  if kind == 'index_to_workdir' then
    ret = libgit2.cli.git_diff_index_to_workdir(diff_ptr, repo, nil, opts)
  elseif kind == 'tree_to_index' then
    local ref = spec.from_ref
    -- Git compares the index with an empty tree before the first commit.
    if ref == 'HEAD' and libgit2.cli.git_repository_head_unborn(repo) == 1 then ref = nil end
    local old_tree, err = resolve_tree(repo, ref, handle)
    if err then
      free_handle(handle)
      return nil, err
    end
    ret = libgit2.cli.git_diff_tree_to_index(diff_ptr, repo, old_tree, nil, opts)
  elseif kind == 'tree_to_tree' then
    local old_tree, old_err = resolve_tree(repo, spec.from_ref, handle)
    if old_err then
      free_handle(handle)
      return nil, old_err
    end
    local new_tree, new_err = resolve_tree(repo, spec.to_ref, handle)
    if new_err then
      free_handle(handle)
      return nil, new_err
    end
    if old_tree == nil and new_tree == nil then
      free_handle(handle)
      return nil, { 'one or both refs are required for tree diff' }
    end
    ret = libgit2.cli.git_diff_tree_to_tree(diff_ptr, repo, old_tree, new_tree, opts)
  elseif kind == 'tree_to_workdir_with_index' then
    local old_tree, err = resolve_tree(repo, spec.from_ref, handle)
    if err then
      free_handle(handle)
      return nil, err
    end
    ret = libgit2.cli.git_diff_tree_to_workdir_with_index(diff_ptr, repo, old_tree, opts)
  else
    free_handle(handle)
    return nil, { 'unknown diff kind: ' .. tostring(kind) }
  end

  if ret ~= 0 then
    local _, err = libgit2.error()
    free_handle(handle)
    return nil, err
  end
  handle.diff = diff_ptr[0]

  local find_opts = ffi.new('git_diff_find_options')
  ret = libgit2.cli.git_diff_find_options_init(find_opts, 1)
  if ret == 0 then ret = libgit2.cli.git_diff_find_similar(handle.diff, find_opts) end
  if ret ~= 0 then
    local _, err = libgit2.error()
    free_handle(handle)
    return nil, err
  end

  return handle, nil
end

local function file_info(delta)
  local old_path = delta.old_file.path ~= nil and ffi.string(delta.old_file.path) or nil
  local new_path = delta.new_file.path ~= nil and ffi.string(delta.new_file.path) or nil
  local filename = new_path or old_path or ''
  local display_name = filename

  if
    (delta.status == GIT_DELTA_RENAMED or delta.status == GIT_DELTA_COPIED)
    and old_path
    and new_path
    and old_path ~= new_path
  then
    display_name = old_path .. ' -> ' .. new_path
  end
  return filename, display_name, fs.detect_filetype(filename)
end

local function push_line(current_hunk, line, mode)
  local origin = line.origin
  local is_content = origin == 32 or origin == 43 or origin == 45
  local is_eofnl = origin == 61 or origin == 62 or origin == 60

  if not is_content and not (mode == 'hunks' and is_eofnl) then return end

  local content = line.content_len > 0 and line.content ~= nil and ffi.string(line.content, line.content_len) or ''

  if is_content then
    if content:sub(-1) == '\n' then content = content:sub(1, -2) end
    content = string.char(origin) .. content
  else
    content = content:gsub('^[\r\n]+', ''):gsub('[\r\n]+$', '')
    if content == '' then content = '\\ No newline at end of file' end
  end

  current_hunk:push(content)
end

local function collect(handle, mode)
  local cli = libgit2.cli
  local result = {}
  local patch = ffi.new('git_patch*[1]')
  local hunk = ffi.new('const git_diff_hunk*[1]')
  local line = ffi.new('const git_diff_line*[1]')
  local count = ffi.new('size_t[1]')
  for i = 0, tonumber(cli.git_diff_num_deltas(handle.diff)) - 1 do
    if cli.git_patch_from_diff(patch, handle.diff, i) ~= 0 then return libgit2.error() end
    if patch[0] ~= nil then
      handle.patch = patch[0]
      local filename, display_name, filetype
      for j = 0, tonumber(cli.git_patch_num_hunks(handle.patch)) - 1 do
        if cli.git_patch_get_hunk(hunk, count, handle.patch, j) ~= 0 then return libgit2.error() end
        local header = ffi.string(hunk[0].header, hunk[0].header_len):gsub('\n$', '')
        local current = GitHunk(header)
        for k = 0, tonumber(count[0]) - 1 do
          if cli.git_patch_get_line_in_hunk(line, handle.patch, j, k) ~= 0 then return libgit2.error() end
          push_line(current, line[0], mode)
        end
        if mode == 'entries' then
          if not filename then
            filename, display_name, filetype = file_info(cli.git_patch_get_delta(handle.patch))
            result[#result + 1] = { type = 'file_header', filename = display_name, filetype = filetype }
          end
          result[#result + 1] = { type = 'hunk', hunk = current, filename = filename, filetype = filetype }
        else
          result[#result + 1] = current
        end
      end
      cli.git_patch_free(handle.patch)
      handle.patch = nil
    end
  end
  return result, nil
end

local function run(reponame, kind, spec, mode)
  local repo, err = libgit2.open_repository(reponame)
  if not repo then return nil, err end

  local handle, create_err = create_diff(repo, kind, spec)
  if not handle then return nil, create_err end

  local ok, result, collect_err = pcall(collect, handle, mode)
  free_handle(handle)

  if not ok then return nil, { tostring(result) } end
  if collect_err then return nil, collect_err end
  return result, nil
end

function M.hunk_entries(reponame, kind, spec)
  return run(reponame, kind, spec or {}, 'entries')
end

function M.hunk_list(reponame, kind, spec)
  return run(reponame, kind, spec or {}, 'hunks')
end

return M
