local lazy = require('vgit.core.lazy')

local Config = lazy('vgit.core.Config')

return Config({
  hunk_alignment = 'top',
  hunk_alignment_offset = 3,
  keymaps = {
    stage_hunk = { key = 's', desc = 'Stage hunk' },
    reset_hunk = { key = 'r', desc = 'Reset hunk' },
    jump = { key = '<enter>', desc = 'Jump to hunk' },
  },
})
