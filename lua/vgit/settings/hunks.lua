local lazy = require('vgit.core.lazy')

local Config = lazy('vgit.core.Config')

return Config({
  confirm_reset = true,
  hunk_alignment = 'center',
  hunk_alignment_offset = 0,
  keymaps = {
    down = { key = '<C-j>', desc = 'Next hunk' },
    up = { key = '<C-k>', desc = 'Previous hunk' },
  },
})
