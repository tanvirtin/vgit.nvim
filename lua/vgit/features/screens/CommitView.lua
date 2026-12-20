local lazy = require('vgit.core.lazy')

local View = lazy('vgit.ui.View')
local keymap = lazy('vgit.core.keymap')
local console = lazy('vgit.core.console')
local settings = lazy('vgit.settings.status_diff_view')
local CommitComponent = lazy('vgit.ui.components.CommitComponent')

local CommitView = View:extend()

function CommitView:constructor()
  local instance = View.constructor(self)
  instance._component = nil
  return instance
end

function CommitView:confirm(repo)
  if not self:is_valid() then return end
  local lines = self._component:get_lines()

  local message_lines = {}
  for _, line in ipairs(lines) do
    if not vim.startswith(line, '#') then message_lines[#message_lines + 1] = line end
  end

  local message = vim.trim(table.concat(message_lines, '\n'))

  if message == '' then
    self:destroy()
    console.info('Commit cancelled: empty message')
    return
  end

  local _, err = repo:commit(message)
  if err then
    console.error(err)
    return
  end

  self:destroy()
  console.info('Changes committed successfully')
end

function CommitView:open(repo, sections)
  local diff_keymaps = settings:get('keymaps')
  local confirm_key = keymap.get_key(diff_keymaps.commit_confirm) or '<C-s>'
  local cancel_key = keymap.get_key(diff_keymaps.commit_cancel) or 'q'

  local lines = { '' }
  lines[#lines + 1] = '# Press <Esc>' .. confirm_key .. ' to confirm, <Esc>' .. cancel_key .. ' to cancel.'
  lines[#lines + 1] = '# Lines starting with # will be ignored.'

  local refs = repo:refs()
  if refs then
    local branch = refs:current_branch()
    if branch then
      lines[#lines + 1] = '#'
      lines[#lines + 1] = '# On branch ' .. branch
    end
  end

  for _, group in ipairs(sections) do
    if group.entries and #group.entries > 0 then
      lines[#lines + 1] = '#'
      lines[#lines + 1] = '# ' .. group.title .. ':'
      for _, entry in ipairs(group.entries) do
        if entry.status then lines[#lines + 1] = '#   ' .. entry.status.value .. ' ' .. entry.status.filename end
      end
    end
  end

  self._component = CommitComponent({
    filetype = 'gitcommit',
    confirm_key = confirm_key,
    cancel_key = cancel_key,
    on_confirm = function()
      self:confirm(repo)
    end,
    on_cancel = function()
      self:destroy()
      console.info('Commit cancelled')
    end,
  })
  self:_render({ component = self._component, mode = 'split', split_height = 20, split_direction = 'botright' })
  self._component:set_lines(lines)
  self._component:set_cursor({ 1, 0 })
  self._component:start_insert()
end

function CommitView:focus()
  if self._component then self._component:focus() end
  return self
end

function CommitView:destroy()
  if self:is_destroyed() then return end
  if self._component then self._component:stop_insert() end
  View.destroy(self)
end

function CommitView:is_valid()
  if self._component then return self._component:is_valid() end
  return false
end

return CommitView
