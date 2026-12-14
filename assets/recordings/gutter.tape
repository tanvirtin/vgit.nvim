Output out/gutter.gif
Source settings.tape
Hide
Type "./launch.sh history orbit lua/orbit/physics.lua" Enter
Sleep 2s
Show
Sleep 800ms
Type "3Go"
Type "physics.G = 6.674e-11"
Escape
Sleep 800ms
Type "/29.78" Enter
Type "^Creturn math.sqrt(physics.G * 1.989e30 / physics.to_km(distance))"
Escape
Sleep 800ms
Type "Gkdd"
Sleep 800ms
Type ":w" Enter
Sleep 1.2s
Screenshot out/check/gutter-1.png
Type "gg"
Sleep 400ms
Ctrl+J
Sleep 700ms
Ctrl+J
Sleep 700ms
Ctrl+J
Sleep 700ms
Ctrl+K
Sleep 700ms
Ctrl+K
Sleep 700ms
Type " gp"
Sleep 1.8s
Screenshot out/check/gutter-2.png
Type "s"
Sleep 1.5s
Ctrl+J
Sleep 700ms
Type " gp"
Sleep 1.8s
Type "r"
Sleep 1.5s
Screenshot out/check/gutter-3.png
Type "u"
Sleep 1.5s
Screenshot out/check/gutter-4.png
