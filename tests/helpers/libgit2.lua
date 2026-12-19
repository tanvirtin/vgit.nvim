local ffi = require('ffi')

local M = {}

function M.library_path()
  local env_path = vim.env.VGIT_LIBGIT2_PATH
  if type(env_path) == 'string' and env_path ~= '' then return env_path end

  local libgit2 = require('vgit.libgit2')
  for _, candidate in ipairs(libgit2._library_candidates()) do
    if candidate:find('[/\\]') ~= nil and vim.fn.filereadable(candidate) == 1 then
      if pcall(ffi.load, candidate) then return candidate end
    end
  end

  return nil
end

return M
