local lazy = require('vgit.core.lazy')

local fs = lazy('vgit.core.fs')
local event = lazy('vgit.core.event')
local console = lazy('vgit.core.console')
local GitCommit = lazy('vgit.git.GitCommit')
local scene_setting = lazy('vgit.settings.scene')
local HunkLensView = lazy('vgit.features.lenses.HunkLensView')
local BlameLensView = lazy('vgit.features.lenses.BlameLensView')
local BlameView = lazy('vgit.features.screens.BlameView')
local StashView = lazy('vgit.features.screens.StashView')
local BranchView = lazy('vgit.features.screens.BranchView')
local FileDiffView = lazy('vgit.features.screens.FileDiffView')
local StatusDiffView = lazy('vgit.features.screens.StatusDiffView')
local ProjectDiffView = lazy('vgit.features.screens.ProjectDiffView')
local WorktreeView = lazy('vgit.features.screens.WorktreeView')
local CommitPickerView = lazy('vgit.features.screens.CommitPickerView')

local active_view = nil
local _events_registered = false
local _event_cleanups = {}
local _showing = false
local display_service = {}

local function refresh_active_view(args)
  if active_view and active_view.on_git_change then
    active_view:on_git_change(args and args.data)
    if active_view and active_view:is_destroyed() then active_view = nil end
  end
end

function display_service.register_events()
  if _events_registered then return end
  _events_registered = true

  _event_cleanups[#_event_cleanups + 1] = event.custom_on('VGitChange', refresh_active_view)

  _event_cleanups[#_event_cleanups + 1] =
    event.disposable_on({ 'FocusGained', 'BufWritePost' }, event.async(refresh_active_view))

  _event_cleanups[#_event_cleanups + 1] = event.custom_on('VGitDirChanged', function()
    if active_view and active_view.destroy then active_view:destroy() end
    active_view = nil
  end)
end

local function show_view(ViewClass, data, name)
  if _showing then return end
  if not data then
    console.error('No ' .. name .. ' data')
    return
  end

  _showing = true
  local view
  local ok, err = pcall(function()
    if active_view and active_view.destroy then
      active_view:destroy()
      active_view = nil
    end

    event.await()

    view = ViewClass()
    local success = view:create(data)
    if success == false then
      view:destroy()
      view = nil
      return
    end
    active_view = view
  end)
  _showing = false

  if not ok then
    if view and view.destroy then pcall(view.destroy, view) end
    error(err)
  end
end

display_service.show_diff = event.async(function(data)
  if not data then
    console.error('No diff data')
    return
  end

  if data.type == 'empty' then
    console.info(data.message or 'No changes')
    return
  end

  if data.type == 'file' then
    show_view(FileDiffView, data, 'diff')
  elseif data.type == 'files' then
    if not data.entries or #data.entries == 0 then
      console.info('No changes to display')
      return
    end
    show_view(ProjectDiffView, data, 'diff')
  else
    console.error('Unknown data type: ' .. tostring(data.type))
  end
end)

display_service.show_hunk = event.async(function(data)
  show_view(HunkLensView, data, 'hunk')
end)

display_service.show_blame = event.async(function(data)
  show_view(BlameLensView, data, 'blame')
end)

display_service.show_status = event.async(function(data)
  if not data or not data.entries or #data.entries == 0 then
    console.info('No changes to display')
    return
  end

  show_view(StatusDiffView, data, 'status')
end)

display_service.show_branch = event.async(function(data)
  show_view(BranchView, data, 'branch')
end)

display_service.show_stash = event.async(function(data)
  show_view(StashView, data, 'stash')
end)

display_service.show_worktree = event.async(function(data)
  show_view(WorktreeView, data, 'worktree')
end)

display_service.show_log = event.async(function(data)
  show_view(CommitPickerView, data, 'log')
end)

display_service.show_blame_view = event.async(function(data)
  show_view(BlameView, data, 'blame view')
end)

display_service.show_blame_view_for_file = event.async(function(filename, repo)
  if not filename or not repo then return end

  local filetype = fs.detect_filetype(filename)

  local blames, blame_err = repo:blame_list(filename)
  if blame_err or not blames or #blames == 0 then
    console.info('No blame information available for this file')
    return
  end

  local lines, lines_err = repo:file_lines(filename, 'HEAD')
  if lines_err or not lines then lines = {} end

  display_service.show_blame_view({
    filename = filename,
    filetype = filetype,
    repo = repo,
    blames = blames,
    lines = lines,
  })
end)

function display_service.build_commit_section(commit)
  local from_ref = commit.parent_hash or GitCommit.EMPTY_TREE_HASH
  local to_ref = commit.commit_hash

  local entries = {}
  for _, file in ipairs(commit.files or {}) do
    entries[#entries + 1] = { status = file, range = { from = from_ref, to = to_ref } }
  end

  return {
    title = string.format('%s %s', commit:short_hash() or '', commit.summary or ''),
    entries = entries,
  }
end

display_service.show_commits = event.async(function(repo, commits)
  local sections = {}
  for _, commit in ipairs(commits) do
    local section = display_service.build_commit_section(commit)
    if #section.entries > 0 then sections[#sections + 1] = section end
  end

  if #sections == 0 then
    console.info('No files changed')
    return
  end

  display_service.show_diff({
    type = 'files',
    repo = repo,
    entries = sections,
    layout_type = scene_setting:get('diff_preference') or 'unified',
  })
end)

function display_service.load_commits(repo, refs, filenames)
  local wanted = nil
  if filenames and #filenames > 0 then
    wanted = {}
    for _, filename in ipairs(filenames) do
      wanted[filename] = true
    end
  end

  local commits = {}
  for _, ref in ipairs(refs) do
    local tree = repo:tree(ref)

    local commit, commit_err = tree:commit()
    if commit_err then return nil, 'Failed to get commit info: ' .. (commit_err[1] or tostring(commit_err)) end

    local files, files_err = tree:files()
    if files_err then return nil, 'Failed to get commit files: ' .. (files_err[1] or tostring(files_err)) end

    commit.files = vim.tbl_filter(function(file)
      return not wanted or wanted[file.filename] or (file.old_filename and wanted[file.old_filename])
    end, files or {})
    commits[#commits + 1] = commit
  end

  return commits, nil
end

display_service.show_commit_refs = event.async(function(repo, refs, filenames)
  local commits, err = display_service.load_commits(repo, refs, filenames)
  if err then
    console.error(err)
    return
  end

  display_service.show_commits(repo, commits)
end)

function display_service.toggle_diff_preference()
  local current = scene_setting:get('diff_preference')
  local new_pref = current == 'unified' and 'split' or 'unified'
  scene_setting:set('diff_preference', new_pref)
end

function display_service.help()
  if active_view and active_view.help then
    active_view:help()
    return true
  end
  return false
end

function display_service.get_active_view()
  return active_view
end

function display_service.reset()
  if active_view and active_view.destroy then active_view:destroy() end
  active_view = nil
  _showing = false
  for _, cleanup in ipairs(_event_cleanups) do
    cleanup()
  end
  _event_cleanups = {}
  _events_registered = false
end

return display_service
