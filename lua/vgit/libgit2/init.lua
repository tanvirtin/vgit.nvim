local ffi = require('ffi')
local bit = require('bit')

local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local libgit2_setting = lazy('vgit.settings.libgit2')

local LIBGIT2_MAJOR = 1

local _defined = false

local libgit2 = {
  cli = {},
  initialized = false,
  load_error = nil,
  library_path = nil,
  version = nil,
}

local MAX_CACHED_REPOSITORIES = 8
local repository_cache = {}
local repository_order = {}

local function normalize_repository_path(reponame)
  if type(reponame) ~= 'string' or reponame == '' then return reponame end
  local path = vim.fn.fnamemodify(reponame, ':p')
  if #path > 1 then path = path:gsub('/+$', '') end
  return path
end

function libgit2.close_repositories()
  if libgit2.cli and libgit2.cli.git_repository_free then
    for _, path in ipairs(repository_order) do
      local repo = repository_cache[path]
      if repo ~= nil then libgit2.cli.git_repository_free(repo) end
    end
  end
  repository_cache = {}
  repository_order = {}
end

function libgit2.open_repository(reponame)
  if not libgit2.is_enabled() then return nil, { 'libgit2 is not enabled' } end

  local path = normalize_repository_path(reponame)
  if type(path) ~= 'string' or path == '' then return nil, { 'reponame is required' } end

  local cached = repository_cache[path]
  if cached ~= nil then return cached, nil end

  local repo_ptr = ffi.new('git_repository*[1]')
  local ret = libgit2.cli.git_repository_open_ext(repo_ptr, path, 1, nil)
  if ret ~= 0 then return libgit2.error() end

  if #repository_order >= MAX_CACHED_REPOSITORIES then
    local oldest = table.remove(repository_order, 1)
    local oldest_repo = repository_cache[oldest]
    repository_cache[oldest] = nil
    if oldest_repo ~= nil then libgit2.cli.git_repository_free(oldest_repo) end
  end

  repository_cache[path] = repo_ptr[0]
  repository_order[#repository_order + 1] = path

  return repo_ptr[0], nil
end

function libgit2.cdefine()
  if libgit2.initialized then return nil, { 'already initialized' } end
  if _defined then return true end

  ffi.cdef([[
    typedef struct git_index git_index;
    typedef struct git_object git_object;
    typedef struct git_repository git_repository;
    typedef struct git_index_entry git_index_entry;
    int git_index_conflict_get(const git_index_entry **ancestor, const git_index_entry **ours,
      const git_index_entry **theirs, git_index *index, const char *path);
    const git_index_entry *git_index_get_bypath(git_index *index, const char *path, int stage);

    typedef struct git_error {
      char *message;
      int klass;
    } git_error;
    const git_error *git_error_last(void);

    typedef enum {
      GIT_OBJECT_ANY = -2,
      GIT_OBJECT_INVALID = -1,
      GIT_OBJECT_COMMIT = 1,
      GIT_OBJECT_TREE = 2,
      GIT_OBJECT_BLOB = 3,
      GIT_OBJECT_TAG = 4,
      GIT_OBJECT_OFS_DELTA = 6,
      GIT_OBJECT_REF_DELTA = 7
    } git_object_t;

    typedef struct {
      char   *ptr;
      size_t  asize;
      size_t  size;
    } git_buf;

    typedef struct git_tree git_tree;
    typedef struct git_commit git_commit;
    typedef struct git_tree_entry git_tree_entry;
    typedef struct git_blob git_blob;
    typedef struct git_diff git_diff;
    typedef struct git_diff_similarity_metric git_diff_similarity_metric;

    typedef int64_t git_off_t;
    typedef uint64_t git_object_size_t;
    typedef struct {
      unsigned char id[20];
    } git_oid;
    typedef struct {
      char **strings;
      size_t count;
    } git_strarray;
    typedef struct {
      git_oid id;
      const char *path;
      git_object_size_t size;
      uint32_t flags;
      uint16_t mode;
      uint16_t id_abbrev;
    } git_diff_file;
    typedef struct {
      int status;
      uint32_t flags;
      uint16_t similarity;
      uint16_t nfiles;
      git_diff_file old_file;
      git_diff_file new_file;
    } git_diff_delta;
    typedef struct {
      int old_start;
      int old_lines;
      int new_start;
      int new_lines;
      size_t header_len;
      char header[128];
    } git_diff_hunk;
    typedef struct {
      char origin;
      int old_lineno;
      int new_lineno;
      int num_lines;
      size_t content_len;
      git_off_t content_offset;
      const char *content;
    } git_diff_line;
    typedef struct {
      unsigned int version;
      uint32_t flags;
      int ignore_submodules;
      git_strarray pathspec;
      void *notify_cb;
      void *progress_cb;
      void *payload;
      uint32_t context_lines;
      uint32_t interhunk_lines;
      int oid_type;
      uint16_t id_abbrev;
      git_off_t max_size;
      const char *old_prefix;
      const char *new_prefix;
    } git_diff_options;
    typedef struct {
      unsigned int version;
      uint32_t flags;
      uint16_t rename_threshold;
      uint16_t rename_from_rewrite_threshold;
      uint16_t copy_threshold;
      uint16_t break_rewrite_threshold;
      size_t rename_limit;
      git_diff_similarity_metric *metric;
    } git_diff_find_options;
    typedef struct git_patch git_patch;
    int git_repository_head_unborn(git_repository *repo);
    size_t git_diff_num_deltas(const git_diff *diff);
    int git_patch_from_diff(git_patch **out, git_diff *diff, size_t idx);
    const git_diff_delta *git_patch_get_delta(const git_patch *patch);
    size_t git_patch_num_hunks(const git_patch *patch);
    int git_patch_get_hunk(const git_diff_hunk **out, size_t *lines, git_patch *patch, size_t idx);
    int git_patch_get_line_in_hunk(const git_diff_line **out, git_patch *patch, size_t hunk, size_t line);
    void git_patch_free(git_patch *patch);

    void git_index_free(git_index *index);
    void git_repository_free(git_repository *repo);

    int git_libgit2_init();
    int git_libgit2_shutdown();
    int git_libgit2_version(int *major, int *minor, int *rev);

    int git_repository_open(git_repository **out, const char *path);
    int git_repository_index(git_index **out, git_repository *repo);

    int git_repository_discover(git_buf *out, const char *start_path, int across_fs, const char *ceiling_dirs);
    int git_repository_open_ext(git_repository **out, const char *path, unsigned int flags, const char *ceiling_dirs);
    const char *git_repository_workdir(const git_repository *repo);
    int git_repository_is_bare(const git_repository *repo);
    int git_ignore_path_is_ignored(int *ignored, git_repository *repo, const char *path);

    int git_revparse_single(git_object **out, git_repository *repo, const char *spec);

    git_object_t git_object_type(const git_object *obj);
    int git_object_peel(git_object **peeled, const git_object *object, git_object_t target_type);
    void git_object_free(git_object *object);
    void git_buf_dispose(git_buf *buffer);

    int git_commit_tree(git_tree **tree_out, const git_commit *commit);
    void git_tree_free(git_tree *tree);

    int git_diff_options_init(git_diff_options *opts, unsigned int version);
    int git_diff_find_options_init(git_diff_find_options *opts, unsigned int version);
    int git_diff_tree_to_tree(git_diff **diff, git_repository *repo, git_tree *old_tree, git_tree *new_tree,
      const git_diff_options *opts);
    int git_diff_tree_to_index(git_diff **diff, git_repository *repo, git_tree *old_tree, git_index *index,
      const git_diff_options *opts);
    int git_diff_index_to_workdir(git_diff **diff, git_repository *repo, git_index *index,
      const git_diff_options *opts);
    int git_diff_tree_to_workdir_with_index(git_diff **diff, git_repository *repo, git_tree *old_tree,
      const git_diff_options *opts);
    int git_diff_find_similar(git_diff *diff, const git_diff_find_options *options);

    void git_diff_free(git_diff *diff);

    int git_libgit2_features(void);
    const char *git_libgit2_feature_backend(int feature);
    int git_tree_entry_bypath(git_tree_entry **out, const git_tree *root, const char *path);
    void git_tree_entry_free(git_tree_entry *entry);
  ]])

  _defined = true
  return true
end

function libgit2.is_enabled()
  return libgit2.initialized and libgit2_setting:get('enabled') == true
end

function libgit2.error(msg)
  local err_msg = msg or 'libgit2 operation failed'

  local err = libgit2.cli.git_error_last()
  if err ~= nil then err_msg = ffi.string(err.message) end

  return nil, { err_msg }
end

function libgit2.shutdown()
  if not libgit2.initialized then return nil, { 'not initialized' } end

  libgit2.close_repositories()

  local ret = libgit2.cli.git_libgit2_shutdown()
  if ret < 0 then return libgit2.error() end

  if ret == 0 then
    libgit2.initialized = false
    libgit2.cli = {}
  end

  return true
end

function libgit2._fail_load(path, reason)
  libgit2.cli = {}
  libgit2.load_error = string.format('could not load libgit2 from %s: %s', path, tostring(reason))
  return nil, { libgit2.load_error }
end

function libgit2._fail_path(path)
  libgit2.cli = {}
  libgit2.load_error = 'libgit2 library not found at: ' .. path
  return nil, { libgit2.load_error }
end

function libgit2._load_library(path)
  local ok, result = pcall(ffi.load, path)
  if not ok then return nil, result end
  libgit2.cli = result
  return true
end

function libgit2._define_library()
  if _defined then return true end

  local ok, result, err = pcall(libgit2.cdefine)
  if not ok then return nil, result end
  if not result then return nil, (err and err[1]) or 'could not define libgit2 cdefs' end
  return true
end

function libgit2._verify_version()
  local major = ffi.new('int[1]')
  local minor = ffi.new('int[1]')
  local rev = ffi.new('int[1]')

  local ok, err = pcall(function()
    libgit2.cli.git_libgit2_version(major, minor, rev)
  end)
  if not ok then return nil, err end

  if major[0] ~= LIBGIT2_MAJOR then
    return nil, string.format('expected libgit2 %d.x, found %d.%d.%d', LIBGIT2_MAJOR, major[0], minor[0], rev[0])
  end

  return true, string.format('%d.%d.%d', major[0], minor[0], rev[0])
end

function libgit2.features()
  local features = {}
  if not libgit2.initialized then return features end
  local flags = libgit2.cli.git_libgit2_features()
  local names = {
    'threads',
    'https',
    'ssh',
    'nsec',
    'http_parser',
    'regex',
    'i18n',
    'ntlm',
    'negotiate',
    'compression',
    'sha1',
    'sha256',
  }
  for i, name in ipairs(names) do
    local flag = bit.lshift(1, i - 1)
    if bit.band(flags, flag) ~= 0 then
      local ok, backend = pcall(function()
        return libgit2.cli.git_libgit2_feature_backend(flag)
      end)
      if ok and backend ~= nil then
        features[#features + 1] = name .. '=' .. ffi.string(backend)
      else
        features[#features + 1] = name
      end
    end
  end
  return features
end

function libgit2._start_library()
  local ok, result = pcall(function()
    return libgit2.cli.git_libgit2_init()
  end)
  if not ok then return nil, result end

  if result < 0 then
    local _, errs = libgit2.error()
    return nil, (errs and errs[1]) or string.format('git_libgit2_init returned %d', result)
  end

  return true
end

local function library_extension()
  if jit.os == 'OSX' or jit.os == 'Darwin' then return 'dylib' end
  if jit.os == 'Windows' then return 'dll' end
  return 'so'
end

local function add_candidate(candidates, seen, path)
  if not path or path == '' or seen[path] then return end
  seen[path] = true
  candidates[#candidates + 1] = path
end

local function add_library_dir(candidates, seen, dir, extension)
  if not dir or dir == '' then return end
  dir = dir:gsub('/+$', '')
  local unversioned = dir .. '/libgit2.' .. extension
  if vim.fn.filereadable(unversioned) == 1 then add_candidate(candidates, seen, unversioned) end
  local matches = vim.fn.glob(dir .. '/libgit2.' .. extension .. '.*', false, true)
  table.sort(matches)
  for _, match in ipairs(matches) do
    if vim.fn.filereadable(match) == 1 then add_candidate(candidates, seen, match) end
  end
end

function libgit2._library_candidates()
  local candidates = {}
  local seen = {}

  add_candidate(candidates, seen, 'git2')
  add_candidate(candidates, seen, 'libgit2')

  local dirs = {}
  local function add_dir(dir)
    if dir and dir ~= '' then dirs[#dirs + 1] = dir end
  end

  if vim.fn.executable('pkg-config') == 1 then
    local out = vim.fn.systemlist({ 'pkg-config', '--variable=libdir', 'libgit2' })
    if vim.v.shell_error == 0 and out[1] then add_dir(out[1]) end
  end

  add_dir('/opt/homebrew/opt/libgit2/lib')
  add_dir('/opt/homebrew/lib')
  add_dir('/usr/local/opt/libgit2/lib')
  add_dir('/usr/local/lib')
  add_dir('/usr/lib')
  add_dir('/usr/lib64')
  add_dir('/usr/lib/aarch64-linux-gnu')
  add_dir('/usr/lib/x86_64-linux-gnu')

  local extension = library_extension()
  for _, dir in ipairs(dirs) do
    add_library_dir(candidates, seen, dir, extension)
  end

  return candidates
end

local function configured_path(path)
  if type(path) == 'string' and path ~= '' then return path, true end

  local setting_path = libgit2_setting:get('path')
  if type(setting_path) == 'string' and setting_path ~= '' then return setting_path, true end

  local env_path = vim.env.VGIT_LIBGIT2_PATH
  if type(env_path) == 'string' and env_path ~= '' then return env_path, true end

  return nil, false
end

function libgit2.register_module(path)
  if not libgit2_setting:get('enabled') then return false end
  if libgit2.initialized then return nil, { 'already initialized' } end

  libgit2.load_error = nil

  local configured, explicit = configured_path(path)
  local loaded_path

  if explicit then
    if vim.fn.filereadable(configured) == 0 then return libgit2._fail_path(configured) end

    local ok, err = libgit2._load_library(configured)
    if not ok then return libgit2._fail_load(configured, err) end
    loaded_path = configured
  else
    local last_path, last_err
    for _, candidate in ipairs(libgit2._library_candidates()) do
      local is_file = candidate:find('[/\\]') ~= nil
      if not is_file or vim.fn.filereadable(candidate) == 1 then
        local ok, err = libgit2._load_library(candidate)
        if ok then
          loaded_path = candidate
          break
        end
        last_path, last_err = candidate, err
      end
    end

    if not loaded_path then
      return libgit2._fail_load(last_path or 'system library path', last_err or 'library not found')
    end
  end

  local ok, err = libgit2._define_library()
  if not ok then return libgit2._fail_load(loaded_path, err) end

  local verified, version = libgit2._verify_version()
  if not verified then return libgit2._fail_load(loaded_path, version) end

  ok, err = libgit2._start_library()
  if not ok then return libgit2._fail_load(loaded_path, err) end

  libgit2.version = version
  libgit2.library_path = loaded_path
  libgit2.initialized = true

  -- Install the adapters together only after the native library is usable.
  require('vgit.libgit2.git_repo')
  require('vgit.libgit2.git_conflict')
  require('vgit.libgit2.git_diff')
  require('vgit.libgit2.git_hunks')

  if not libgit2._shutdown_registered then
    libgit2._shutdown_registered = true
    event.on('VimLeavePre', libgit2.shutdown)
  end

  return true
end

return libgit2
