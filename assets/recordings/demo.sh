#!/usr/bin/env bash
set -euo pipefail

scene="${1:-changes}"
root="${VGIT_DEMO_ROOT:-/tmp/vgit-demo}"

rm -rf "$root"
mkdir -p "$root"

export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1

commit() {
  local repo="$1" author="$2" email="$3" date="$4" message="$5"
  git -C "$repo" add -A
  GIT_AUTHOR_NAME="$author" GIT_AUTHOR_EMAIL="$email" GIT_AUTHOR_DATE="$date" \
    GIT_COMMITTER_NAME="$author" GIT_COMMITTER_EMAIL="$email" GIT_COMMITTER_DATE="$date" \
    git -C "$repo" commit -q -m "$message"
}

write() {
  mkdir -p "$(dirname "$1")"
  cat >"$1"
}

init_repo() {
  git init -q -b main "$1"
  git -C "$1" config user.name 'You'
  git -C "$1" config user.email 'you@example.com'
}

build_orbit() {
  local repo="$1"
  init_repo "$repo"

  write "$repo/README.md" <<'EOF'
# orbit

A tiny orbital mechanics toolkit.
EOF
  write "$repo/lua/orbit/init.lua" <<'EOF'
local physics = require('orbit.physics')
local planets = require('orbit.planets')

local orbit = {}

function orbit.period(name)
  local planet = planets.find(name)
  return physics.period(planet.distance)
end

return orbit
EOF
  write "$repo/lua/orbit/planets.lua" <<'EOF'
local planets = {
  { name = 'mercury', distance = 0.39 },
  { name = 'venus', distance = 0.72 },
  { name = 'earth', distance = 1.00 },
  { name = 'mars', distance = 1.52 },
}

function planets.find(name)
  for _, planet in ipairs(planets) do
    if planet.name == name then return planet end
  end
end

return planets
EOF
  commit "$repo" 'Ada Lovelace' 'ada@example.com' '2025-03-02T10:00:00Z' 'feat: find planets by name'

  write "$repo/lua/orbit/physics.lua" <<'EOF'
local physics = {}

function physics.period(distance)
  return distance ^ 1.5
end

function physics.velocity(distance)
  return 29.78 / math.sqrt(distance)
end

return physics
EOF
  commit "$repo" 'Grace Hopper' 'grace@example.com' '2025-05-14T09:30:00Z' "feat: kepler's third law"

  write "$repo/lua/orbit/planets.lua" <<'EOF'
local planets = {
  { name = 'mercury', distance = 0.39 },
  { name = 'venus', distance = 0.72 },
  { name = 'earth', distance = 1.00 },
  { name = 'mars', distance = 1.52 },
  { name = 'jupiter', distance = 5.20 },
  { name = 'saturn', distance = 9.54 },
}

function planets.find(name)
  for _, planet in ipairs(planets) do
    if planet.name == name then return planet end
  end
end

return planets
EOF
  commit "$repo" 'Alan Turing' 'alan@example.com' '2025-08-21T16:45:00Z' 'feat: add the gas giants'

  write "$repo/lua/orbit/physics.lua" <<'EOF'
local physics = {}

physics.AU = 149597870.7

function physics.period(distance)
  return distance ^ 1.5
end

function physics.velocity(distance)
  return 29.78 / math.sqrt(distance)
end

function physics.to_km(distance)
  return distance * physics.AU
end

return physics
EOF
  commit "$repo" 'Ada Lovelace' 'ada@example.com' '2025-10-03T11:15:00Z' 'feat: convert astronomical units to km'

  write "$repo/lua/orbit/planets.lua" <<'EOF'
local planets = {
  { name = 'mercury', distance = 0.39 },
  { name = 'venus', distance = 0.72 },
  { name = 'earth', distance = 1.00 },
  { name = 'mars', distance = 1.52 },
  { name = 'jupiter', distance = 5.20 },
  { name = 'saturn', distance = 9.54 },
  { name = 'uranus', distance = 19.19 },
  { name = 'neptune', distance = 30.07 },
}

function planets.find(name)
  name = name:lower()
  for _, planet in ipairs(planets) do
    if planet.name == name then return planet end
  end
  error('unknown planet: ' .. name)
end

return planets
EOF
  commit "$repo" 'Grace Hopper' 'grace@example.com' '2025-11-28T14:05:00Z' 'fix: planet lookup ignores case and reports unknown names'

  git -C "$repo" branch feat/moons
  git -C "$repo" branch fix/rounding HEAD~1
  git -C "$repo" branch docs/usage HEAD~2
}

change_orbit() {
  local repo="$1"

  write "$repo/lua/orbit/physics.lua" <<'EOF'
local physics = {}

physics.AU = 149597870.7
physics.G = 6.674e-11

function physics.period(distance)
  return distance ^ 1.5
end

function physics.velocity(distance, mass)
  mass = mass or 1.989e30
  return math.sqrt(physics.G * mass / physics.to_km(distance))
end

function physics.to_km(distance)
  return distance * physics.AU
end

return physics
EOF
  write "$repo/lua/orbit/init.lua" <<'EOF'
local physics = require('orbit.physics')
local planets = require('orbit.planets')

local orbit = {}

function orbit.period(name)
  local planet = planets.find(name)
  return physics.period(planet.distance)
end

function orbit.velocity(name)
  local planet = planets.find(name)
  return physics.velocity(planet.distance)
end

return orbit
EOF
  git -C "$repo" add lua/orbit/init.lua

  write "$repo/README.md" <<'EOF'
# orbit

A tiny orbital mechanics toolkit.

## Usage

    require('orbit').period('mars')
EOF
  write "$repo/lua/orbit/moons.lua" <<'EOF'
return {
  earth = { 'moon' },
  mars = { 'phobos', 'deimos' },
}
EOF
}

stash_orbit() {
  local repo="$1"
  write "$repo/README.md" <<'EOF'
# orbit

A tiny orbital mechanics toolkit, now with moons.
EOF
  git -C "$repo" stash push -q -m 'wip: readme wording'
  write "$repo/lua/orbit/planets.lua" <<'EOF'
local planets = {
  { name = 'mercury', distance = 0.39 },
  { name = 'venus', distance = 0.72 },
  { name = 'earth', distance = 1.00 },
  { name = 'mars', distance = 1.52 },
  { name = 'jupiter', distance = 5.20 },
  { name = 'saturn', distance = 9.54 },
  { name = 'uranus', distance = 19.19 },
  { name = 'neptune', distance = 30.07 },
  { name = 'pluto', distance = 39.48 },
}

function planets.find(name)
  name = name:lower()
  for _, planet in ipairs(planets) do
    if planet.name == name then return planet end
  end
  error('unknown planet: ' .. name)
end

return planets
EOF
  git -C "$repo" stash push -q -m 'experiment: bring back pluto'
}

conflict_orbit() {
  local repo="$1"
  git -C "$repo" checkout -q -b metric
  sed -i.bak 's/physics.AU = 149597870.7/physics.AU = 1.495978707e8/' "$repo/lua/orbit/physics.lua"
  rm "$repo/lua/orbit/physics.lua.bak"
  commit "$repo" 'Alan Turing' 'alan@example.com' '2025-12-01T09:00:00Z' 'refactor: scientific notation for AU'
  git -C "$repo" checkout -q main
  sed -i.bak 's/physics.AU = 149597870.7/physics.AU = 149597870.700/' "$repo/lua/orbit/physics.lua"
  rm "$repo/lua/orbit/physics.lua.bak"
  commit "$repo" 'Ada Lovelace' 'ada@example.com' '2025-12-02T09:00:00Z' 'fix: AU to the metre'
  git -C "$repo" merge -q metric >/dev/null 2>&1 || true
}

build_launchpad() {
  local repo="$1"
  init_repo "$repo"
  write "$repo/launch.lua" <<'EOF'
local launch = {}

function launch.window(planet)
  return planet .. ' window opens in 26 months'
end

return launch
EOF
  commit "$repo" 'Grace Hopper' 'grace@example.com' '2025-09-09T08:00:00Z' 'feat: launch windows'
  write "$repo/launch.lua" <<'EOF'
local launch = {}

function launch.window(planet, months)
  months = months or 26
  return string.format('%s window opens in %d months', planet, months)
end

return launch
EOF
}

case "$scene" in
  history)
    build_orbit "$root/orbit"
    ;;
  changes)
    build_orbit "$root/orbit"
    git -C "$root/orbit" worktree add -q "$root/orbit-moons" feat/moons
    change_orbit "$root/orbit"
    ;;
  stash)
    build_orbit "$root/orbit"
    stash_orbit "$root/orbit"
    change_orbit "$root/orbit"
    ;;
  conflict)
    build_orbit "$root/orbit"
    conflict_orbit "$root/orbit"
    ;;
  workspace)
    build_orbit "$root/orbit"
    change_orbit "$root/orbit"
    build_launchpad "$root/launchpad"
    ;;
  *)
    echo "unknown scene: $scene" >&2
    exit 1
    ;;
esac
