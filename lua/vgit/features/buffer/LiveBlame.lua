local lazy = require('vgit.core.lazy')

local event = lazy('vgit.core.event')
local Object = lazy('vgit.core.Object')
local console = lazy('vgit.core.console')
local navigation = lazy('vgit.core.navigation')
local git_buffer_store = lazy('vgit.git.git_buffer_store')
local live_blame_setting = lazy('vgit.settings.live_blame')

local LiveBlame = Object:extend()

function LiveBlame:_is_active(buffer)
  return buffer:is_valid()
    and buffer == git_buffer_store.current()
    and live_blame_setting:get('enabled')
    and navigation.is_normal_mode()
end

function LiveBlame:render(buffer)
  buffer = buffer or git_buffer_store.current()
  if not buffer or not live_blame_setting:get('enabled') then return end

  event.await()
  if not self:_is_active(buffer) or #buffer:get_conflicts() > 0 then return end

  buffer:with_lock('blame', function()
    if not buffer:is_valid() then return end

    local _, config_err = buffer:config()
    if config_err then return console.debug.error(config_err) end

    if not self:_is_active(buffer) then return end
    local lnum = navigation.get_current_lnum()

    local _, blame_err = buffer:blame(lnum)
    if blame_err then return console.debug.error(blame_err) end

    if self:_is_active(buffer) and navigation.get_current_lnum() == lnum then buffer:render_blames() end
  end)
end

function LiveBlame:constructor()
  local debounced_blame, debounced_blame_cleanup =
    event.debounce_trailing_async(self.render, live_blame_setting:get('debounce_ms'))

  return {
    _name = 'Live Blame',
    _debounced_blame = debounced_blame,
    _debounced_blame_cleanup = debounced_blame_cleanup,
  }
end

function LiveBlame:reset()
  git_buffer_store.for_each(function(git_buffer)
    git_buffer:clear_blames()
  end)
end

function LiveBlame:cleanup()
  if self._debounced_blame_cleanup then self._debounced_blame_cleanup() end
end

function LiveBlame:register_events()
  git_buffer_store.on('attach', function(buffer)
    buffer:on({
      'BufEnter',
      'WinEnter',
      'CursorMoved',
      'InsertLeave',
    }, function()
      buffer:clear_blames()
      self._debounced_blame(self, buffer)
    end)
    buffer:on('InsertEnter', function()
      buffer:clear_blames()
    end)
    if buffer == git_buffer_store.current() then self._debounced_blame(self, buffer) end
  end)

  return self
end

return LiveBlame
