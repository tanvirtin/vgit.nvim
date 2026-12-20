local lazy = require('vgit.core.lazy')

local Config = lazy('vgit.core.Config')

return Config({
  hunk_alignment = 'center',
  hunk_alignment_offset = 0,
  keymaps = {
    stage = {
      key = 's',
      desc = 'Stage file',
    },
    unstage = {
      key = 'u',
      desc = 'Unstage file',
    },
    reset = {
      key = 'r',
      desc = 'Reset file',
    },

    stage_hunk = {
      key = 'gs',
      desc = 'Stage hunk',
    },
    unstage_hunk = {
      key = 'gu',
      desc = 'Unstage hunk',
    },
    reset_hunk = {
      key = 'gr',
      desc = 'Reset hunk',
    },

    stage_all = {
      key = 'S',
      desc = 'Stage all',
    },
    unstage_all = {
      key = 'U',
      desc = 'Unstage all',
    },
    reset_all = {
      key = 'R',
      desc = 'Reset all',
    },
    commit = {
      key = 'C',
      desc = 'Commit',
    },
    commit_confirm = {
      key = 'S',
      desc = 'Confirm commit',
    },
    commit_cancel = {
      key = 'q',
      desc = 'Cancel commit',
    },

    next_file = {
      key = 'J',
      desc = 'Next file',
    },
    previous_file = {
      key = 'K',
      desc = 'Previous file',
    },

    toggle_focus = { key = '<Tab>', desc = 'Switch focus between file list and diff' },
    toggle_view = {
      key = 't',
      desc = 'Toggle between staged/unstaged',
    },
    stash = {
      key = 'n',
      desc = 'Stash current changes',
    },
  },
})
