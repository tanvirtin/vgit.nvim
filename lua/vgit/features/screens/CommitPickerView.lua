local lazy = require('vgit.core.lazy')

local View = lazy('vgit.ui.View')
local keymap = lazy('vgit.core.keymap')
local picker_setting = lazy('vgit.settings.commit_picker')
local event = lazy('vgit.core.event')
local console = lazy('vgit.core.console')
local display_service = lazy('vgit.ui.display_service')
local SearchComponent = lazy('vgit.ui.components.SearchComponent')

local CommitPickerView = View:extend()

function CommitPickerView:constructor()
  local instance = View.constructor(self)
  instance._search_component = nil
  instance._history = nil
  instance._repo = nil
  instance._repo_path = nil
  instance._search_query = ''
  instance._search_skip = 0
  instance._search_version = 0
  instance._search_cleanup = nil
  return instance
end

function CommitPickerView:_build_items(commits)
  local items = {}

  for i = 1, #commits do
    local commit = commits[i]
    local short_hash = commit:short_hash() or ''
    local summary = commit.summary or ''
    if #summary > 60 then summary = summary:sub(1, 57) .. '...' end
    local author = commit.author or ''
    local age = commit:age()
    local age_display = age and age.display or ''

    items[#items + 1] = {
      label = short_hash .. '  ' .. summary,
      description = author .. ' · ' .. age_display,
      value = commit.hash,
      search_text = short_hash .. ' ' .. summary .. ' ' .. author,
    }
  end

  return items
end

function CommitPickerView:create(data)
  if not data then return false end
  if type(data) ~= 'table' then return false end
  if not data.commits or #data.commits == 0 then return false end
  if not data.history then return false end

  self._history = data.history
  self._repo = data.repo
  self._repo_path = data.repo_path

  local debounced_search, cleanup = event.debounce(function(query)
    self:_on_search(query)
  end, 150)
  self._search_cleanup = cleanup

  local items = self:_build_items(data.commits)

  self._search_component = SearchComponent({
    items = items,
    width = '60vw',
    max_height = 15,
    page_size = 100,
    escape_to_normal = true,
    start_normal = data.start_normal,
    placeholder = 'No commits found',
    on_search_async = debounced_search,
    on_select = function(value)
      self:_on_select({ value })
    end,
    on_select_many = function(values)
      self:_on_select(values)
    end,
    on_load_more = function()
      return self:_on_load_more()
    end,
    on_close = function()
      self:destroy()
    end,
  })

  self:_render({
    component = self._search_component,
    mode = 'popup',
  })

  local keys = picker_setting:get('keymaps')
  for action, direction in pairs({ previous = -1, next = 1 }) do
    local key = keymap.get_key(keys[action])
    if key then
      self._search_component:set_keymap({ mode = 'n', key = key }, function()
        self._search_component:move_page(direction)
      end)
    end
  end

  return true
end

function CommitPickerView:_on_search(query)
  self._search_query = query or ''
  self._search_skip = 0
  self._search_version = self._search_version + 1

  if self._search_query == '' then
    local commits = self._history:commits()
    if commits then
      self._search_component:set_items(self:_build_items(commits))
    else
      self._search_component:set_items({})
    end
    return
  end

  local version = self._search_version
  local sc = self._search_component

  sc:set_loading(true)

  event.async(function()
    local commits, err = self._history:search_page(self._search_query, 100, 0)

    vim.schedule(function()
      if not sc:is_mounted() then return end
      if self._search_version ~= version then return end

      self._search_skip = 100

      if err then
        console.debug.error(err)
        sc:set_items({})
        return
      end
      if not commits or #commits == 0 then
        sc:set_items({})
        return
      end

      sc:set_items(self:_build_items(commits))
    end)
  end)()
end

CommitPickerView._on_select = event.async(function(self, refs)
  local repo = self._repo
  self:destroy()

  if not refs or #refs == 0 then return end

  event.await()

  display_service.show_commit_refs(repo, refs)
end)

function CommitPickerView:_on_load_more()
  if self._search_query == '' then
    local new_commits, err = self._history:load_more(100)

    if err then
      console.debug.error(err)
      return nil
    end
    if not new_commits or #new_commits == 0 then return nil end

    return self:_build_items(new_commits)
  end

  local commits, err = self._history:search_page(self._search_query, 100, self._search_skip)

  if err then
    console.debug.error(err)
    return nil
  end
  if not commits or #commits == 0 then return nil end

  self._search_skip = self._search_skip + #commits

  return self:_build_items(commits)
end

function CommitPickerView:destroy()
  if self:is_destroyed() then return end

  if self._search_cleanup then
    self._search_cleanup()
    self._search_cleanup = nil
  end

  View.destroy(self)
end

return CommitPickerView
