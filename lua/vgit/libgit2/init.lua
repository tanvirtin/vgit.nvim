local ffi = require('ffi')
local bit = require('bit')

local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local libgit2_setting = lazy('vgit.settings.libgit2')

local LIBGIT2_VERSION = {
  major = 1,
  minor = 9,
}

local _defined = false

local libgit2 = {
  cli = {},
  initialized = false,
}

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
    void git_object_free(git_object *object);
    void git_buf_dispose(git_buf *buffer);

    int git_commit_tree(git_tree **tree_out, const git_commit *commit);
    void git_tree_free(git_tree *tree);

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

  local ret = libgit2.cli.git_libgit2_shutdown()
  if ret < 0 then return libgit2.error() end

  if ret == 0 then libgit2.initialized = false end

  return true
end

function libgit2._fail_load(path, reason)
  libgit2.cli = {}
  return nil, { string.format('could not load libgit2 from %s: %s', path, tostring(reason)) }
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

  if major[0] ~= LIBGIT2_VERSION.major or minor[0] ~= LIBGIT2_VERSION.minor then
    return nil,
      string.format(
        'expected version %d.%d.x, found %d.%d.%d',
        LIBGIT2_VERSION.major,
        LIBGIT2_VERSION.minor,
        major[0],
        minor[0],
        rev[0]
      )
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
      local backend = libgit2.cli.git_libgit2_feature_backend(flag)
      features[#features + 1] = backend ~= nil and name .. '=' .. ffi.string(backend) or name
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

function libgit2.register_module(path)
  if not libgit2_setting:get('enabled') then return false end

  path = path or libgit2_setting:get('path')
  if not path then return nil, { 'path is required' } end

  if libgit2.initialized then return nil, { 'already initialized' } end
  if vim.fn.filereadable(path) == 0 then return nil, { 'libgit2.dylib not found at: ' .. path } end

  local ok, err = libgit2._load_library(path)
  if not ok then return libgit2._fail_load(path, err) end

  ok, err = libgit2._define_library()
  if not ok then return libgit2._fail_load(path, err) end

  local verified, version = libgit2._verify_version()
  if not verified then return libgit2._fail_load(path, version) end
  ok, err = libgit2._start_library()
  if not ok then return libgit2._fail_load(path, err) end

  libgit2.version = version
  libgit2.initialized = true
  event.on('VimLeavePre', libgit2.shutdown)

  return true
end

return libgit2
