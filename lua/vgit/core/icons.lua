local data = require('vgit.core.icons_data')

local icons = {}

local function basename(path)
  local normalized = path:gsub('\\', '/')
  return normalized:match('([^/]+)$') or normalized
end

local function find_extension(name)
  local start = 1
  while true do
    local dot = name:find('.', start, true)
    if not dot then return nil end
    local icon = data.extensions[name:sub(dot + 1)]
    if icon then return icon end
    start = dot + 1
  end
end

function icons.get(filename, extension)
  if type(filename) == 'string' and filename ~= '' then
    local name = basename(filename):lower()
    local icon = data.filenames[name] or find_extension(name)
    if icon then return icon.glyph, icon.hl end
  end

  if extension then
    local icon = data.extensions[tostring(extension):lower()]
    if icon then return icon.glyph, icon.hl end
  end

  return data.default.glyph, data.default.hl
end

return icons
