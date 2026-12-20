local lazy = require('vgit.core.lazy')

local Config = lazy('vgit.core.Config')

return Config({
  hunk_alignment = 'center',
  hunk_alignment_offset = 0,
  keymaps = {
    stage = { key = 'S', desc = 'Stage file' },
    unstage = { key = 'U', desc = 'Unstage file' },
    reset = { key = 'R', desc = 'Reset file' },
    stage_hunk = { key = 's', desc = 'Stage hunk' },
    unstage_hunk = { key = 'u', desc = 'Unstage hunk' },
    reset_hunk = { key = 'r', desc = 'Reset hunk' },
    toggle_view = { key = 't', desc = 'Toggle staged/unstaged' },
  },
})
