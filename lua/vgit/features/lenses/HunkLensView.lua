local lazy = require('vgit.core.lazy')

local keymap = lazy('vgit.core.keymap')
local View = lazy('vgit.ui.View')
local event = lazy('vgit.core.event')
local console = lazy('vgit.core.console')
local LayoutBounds = lazy('vgit.ui.layout.LayoutBounds')
local LayoutSpec = lazy('vgit.ui.layout.LayoutSpec')
local hunk_lens_setting = lazy('vgit.settings.hunk_lens')
local BorderComponent = lazy('vgit.ui.components.BorderComponent')
local hunks_setting = lazy('vgit.settings.hunks')
local Hunks = lazy('vgit.features.buffer.Hunks')

local HunkLensView = View:extend()

function HunkLensView:constructor()
  local instance = View.constructor(self)
  instance._diff_component = nil
  instance._source_window = nil
  return instance
end

function HunkLensView:hunk_up()
  self._diff_component:hunk_up(hunk_lens_setting:get('hunk_alignment'), hunk_lens_setting:get('hunk_alignment_offset'))
end

function HunkLensView:hunk_down()
  self._diff_component:hunk_down(
    hunk_lens_setting:get('hunk_alignment'),
    hunk_lens_setting:get('hunk_alignment_offset')
  )
end

function HunkLensView:jump_to_hunk()
  local mark = self._diff_component:get_current_mark_under_cursor()
  if not mark then return false end

  local source_window = self._source_window
  self:destroy()
  event.await()

  if not source_window or not vim.api.nvim_win_is_valid(source_window) then return false end
  vim.api.nvim_set_current_win(source_window)
  vim.api.nvim_win_set_cursor(source_window, { math.max(mark.top_relative or 1, 1), 0 })
  return true
end

function HunkLensView:stage_hunk()
  if self:jump_to_hunk() then Hunks():cursor_stage() end
end

function HunkLensView:reset_hunk()
  if self:jump_to_hunk() then Hunks():cursor_reset() end
end

function HunkLensView:setup_keymaps()
  local hunk_keymaps = hunks_setting:get('keymaps')
  local lens_keymaps = hunk_lens_setting:get('keymaps')

  self:_setup_quit_keymap()

  local bindings = {
    {
      keymap = lens_keymaps.stage_hunk,
      handler = function()
        self:stage_hunk()
      end,
    },
    {
      keymap = lens_keymaps.reset_hunk,
      handler = function()
        self:reset_hunk()
      end,
    },
    {
      keymap = lens_keymaps.jump,
      handler = function()
        self:jump_to_hunk()
      end,
    },
    {
      keymap = hunk_keymaps.up,
      handler = function()
        self:hunk_up()
      end,
    },
    {
      keymap = hunk_keymaps.down,
      handler = function()
        self:hunk_down()
      end,
    },
  }

  for _, binding in ipairs(bindings) do
    local key = keymap.get_key(binding.keymap)
    if key then self._diff_component:set_keymap({ mode = 'n', key = key }, event.async(binding.handler)) end
  end
end

function HunkLensView:create(data)
  if not data then
    console.error('[HunkLensView] No data provided')
    return false
  end

  if self._context then self:destroy() end

  if not data.diff then
    console.info('[HunkLensView] No hunk at cursor position')
    return false
  end

  if not data.diff.marks or #data.diff.marks == 0 then
    console.info('[HunkLensView] No hunks found in file')
    return false
  end

  if not data.target_hunk_index or data.target_hunk_index == 0 then
    console.info('[HunkLensView] No hunk at cursor position')
    return false
  end

  local layout_type = data.layout_type or 'unified'
  self._source_window = vim.api.nvim_get_current_win()

  local border_lines = 2
  local target_mark = data.diff.marks[data.target_hunk_index]
  local hunk_lines = target_mark.bot - target_mark.top + 1
  local default_height = LayoutBounds.convert_dimension('35vh')
  local max_height = vim.o.lines - 3
  local height = math.min(math.max(default_height, hunk_lines + border_lines), max_height)

  self._diff_component = self:_create_diff_component({
    diff = data.diff,
    filename = data.filename,
    filetype = data.filetype,
  }, layout_type)

  local center_border = BorderComponent()
  local bottom_border = BorderComponent()

  self:_render(LayoutSpec.lens(
    LayoutSpec.vertical({
      LayoutSpec.view(center_border, { height = 1 }),
      LayoutSpec.view(self._diff_component, { flex = 1 }),
      LayoutSpec.view(bottom_border, { height = 1 }),
    }),
    {
      height = height,
    }
  ))

  local hunk_alignment = hunk_lens_setting:get('hunk_alignment')
  local hunk_alignment_offset = hunk_lens_setting:get('hunk_alignment_offset')
  self._diff_component:move_to_hunk(data.target_hunk_index, hunk_alignment, hunk_alignment_offset)

  self:setup_keymaps()

  return true
end

return HunkLensView
