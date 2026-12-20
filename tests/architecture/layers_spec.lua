local dependencies = vim.treesitter.query.parse(
  'lua',
  [[
  (function_call
    name: (identifier) @loader
    arguments: (arguments (string content: (string_content) @module))
    (#any-of? @loader "require" "lazy"))
  (dot_index_expression
    table: (identifier) @global
    field: (identifier) @api
    (#eq? @global "vim")
    (#any-of? @api "api" "diagnostic" "ui"))
]]
)

describe('VGit module boundaries', function()
  local function find_dependencies(source)
    local parser = vim.treesitter.get_string_parser(source, 'lua')
    local root = parser:parse()[1]:root()
    local found = {}
    for id, node in dependencies:iter_captures(root, source) do
      local kind = dependencies.captures[id]
      if kind == 'module' or kind == 'api' then
        found[#found + 1] = { kind = kind, name = vim.treesitter.get_node_text(node, source), line = node:start() + 1 }
      end
    end
    return found
  end

  it('checks eager and lazy dependencies and ignores strings and comments', function()
    local source = [[local Buffer = require('vgit.core.Buffer')
local View = lazy('vgit.ui.View')
local example = "require('vgit.cli.router')"
-- lazy('vgit.features.buffer.LiveBlame')
vim.api.nvim_get_current_buf()
]]
    assert.are.same({
      { kind = 'module', name = 'vgit.core.Buffer', line = 1 },
      { kind = 'module', name = 'vgit.ui.View', line = 2 },
      { kind = 'api', name = 'api', line = 5 },
    }, find_dependencies(source))
  end)

  local function scan_modules(check)
    local violations = {}
    for _, path in ipairs(vim.fn.glob('lua/vgit/**/*.lua', false, true)) do
      local layer = path:match('^lua/vgit/([^/]+)/')
      if layer and layer ~= 'vendor' and not path:match('_spec%.lua$') then
        local source = table.concat(vim.fn.readfile(path), '\n')
        for _, dependency in ipairs(find_dependencies(source)) do
          if check(path, layer, dependency) then
            violations[#violations + 1] = string.format('%s:%d uses %s', path, dependency.line, dependency.name)
          end
        end
      end
    end
    return violations
  end

  it('keeps raw editor APIs out of commands, features and components', function()
    assert.are.same(
      {},
      scan_modules(function(path, layer, dependency)
        local is_component = vim.startswith(path, 'lua/vgit/ui/components/')
        return dependency.kind == 'api' and (layer == 'cli' or layer == 'features' or is_component)
      end)
    )
  end)

  it('keeps command routing and feature composition out of lower layers', function()
    local forbidden = {
      core = { cli = true, features = true, libgit2 = true },
      git = { cli = true, features = true, libgit2 = true },
      settings = { cli = true, features = true, git = true, ui = true },
      ui = { cli = true, features = true },
      features = { cli = true },
    }
    assert.are.same(
      {},
      scan_modules(function(path, layer, dependency)
        if dependency.kind ~= 'module' or not forbidden[layer] then return false end
        local target = dependency.name:match('^vgit%.([^.]+)')
        if path == 'lua/vgit/ui/display_service.lua' and target == 'features' then return false end
        return forbidden[layer][target]
      end)
    )
  end)
end)
