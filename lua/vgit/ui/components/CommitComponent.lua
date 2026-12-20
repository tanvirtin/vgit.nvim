local lazy = require('vgit.core.lazy')

local ElementComponent = lazy('vgit.ui.ElementComponent')

local CommitComponent = ElementComponent:extend()

function CommitComponent:get_buf_options()
  return {
    modifiable = true,
    buflisted = false,
    bufhidden = 'wipe',
    buftype = 'acwrite',
    filetype = self.props.filetype or 'gitcommit',
  }
end

function CommitComponent:get_win_options()
  return {
    number = false,
    relativenumber = false,
    signcolumn = 'no',
    wrap = true,
    cursorline = true,
  }
end

function CommitComponent:get_layout_opts()
  return { flex = 1 }
end

function CommitComponent:on_mount()
  local confirm_key = self.props.confirm_key or '<C-s>'
  local cancel_key = self.props.cancel_key or 'q'

  self:with_element(function(el)
    local buffer = el:get_buffer()
    buffer:set_name('vgit://commit/' .. buffer.bufnr)
    local function confirm()
      if self.props.on_confirm then self.props.on_confirm() end
    end
    el:on('BufWriteCmd', confirm)
    el:set_keymap({ mode = { 'n', 'i' }, key = '<C-s>', desc = 'Confirm commit' }, confirm)
    if confirm_key ~= '<C-s>' then el:set_keymap('n', confirm_key, confirm, 'Confirm commit') end

    el:set_keymap({ mode = 'n', key = cancel_key, desc = 'Cancel commit' }, function()
      if self.props.on_cancel then self.props.on_cancel() end
    end)
  end)
end

return CommitComponent
