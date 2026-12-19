local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local Object = lazy('vgit.core.Object')
local scene_setting = lazy('vgit.settings.scene')
local git_buffer_store = lazy('vgit.git.git_buffer_store')

local LiveConflict = Object:extend()

function LiveConflict:_update_buffer(buffer)
  if not buffer:is_valid() then return end

  buffer:with_lock('conflict', function()
    if not buffer:is_valid() then return end
    local conflicts = buffer:conflicts()
    if scene_setting:get('disable_diagnostics') and #conflicts > 0 then
      buffer:disable_diagnostics()
    else
      buffer:restore_diagnostics()
    end
    buffer:render_conflicts()
  end)
end

function LiveConflict:_flush_updates()
  local pending = self._pending
  self._pending = {}
  for _, buffer in pairs(pending) do
    self:_update_buffer(buffer)
  end
end

function LiveConflict:constructor()
  local flush, cleanup = event.debounce_async(self._flush_updates, 100)
  return {
    _name = 'Conflict',
    _pending = {},
    _debounced_conflicts = flush,
    _debounced_conflicts_cleanup = cleanup,
  }
end

function LiveConflict:register_events()
  git_buffer_store.on('detach', function(buffer)
    self._pending[buffer.bufnr] = nil
    buffer:restore_diagnostics()
  end)
  git_buffer_store.on({ 'attach', 'reload', 'change', 'sync' }, function(buffer)
    self._pending[buffer.bufnr] = buffer
    self._debounced_conflicts(self)
  end)

  return self
end

function LiveConflict:cleanup()
  if self._debounced_conflicts_cleanup then self._debounced_conflicts_cleanup() end
  self._pending = {}
  git_buffer_store.for_each(function(buffer)
    buffer:restore_diagnostics()
  end)
end

return LiveConflict
