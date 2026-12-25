# Bluebird Descent

A skiing game about one American winter. Wren Halloran has a season on the tour to save the family ski hill in Colorado.

18 story events across six fictional resorts, seven disciplines (slalom, giant slalom, downhill, ski cross, slopestyle, freeride and an avalanche escape), tricks, rivals, ghosts, unlockable skis and outfits, and free ski on endless generated mountains.

## Play

Run `build\game\BluebirdDescent.exe`. Keep the `.pck` file beside it. Nothing needs installing. The built game is not stored in git; to make it, see below.

| | Keyboard | Gamepad |
|---|---|---|
| Steer, spin in the air | A D or arrows | Left stick |
| Tuck, front flip | W | Right trigger |
| Brake, back flip | S | Left trigger |
| Jump (hold, then release) | Space | A |
| Grabs | J K L I | X Y B LB |
| Flow boost | E or Ctrl | RB |
| Camera, look back | C, B | Right stick click, D-pad down |
| Restart, pause | R, Esc | Back, Start |

Every key can be changed in Settings. Saves live in `%APPDATA%\BluebirdDescent`.

## Build

```powershell
powershell -ExecutionPolicy Bypass -File tools\build.ps1
```

The first build downloads Godot 4.8 into `.tools` and checks it against the published SHA-512 sums. The game ships Godot's own unmodified runtime with the data file next to it, because some antivirus tools hold back a newly created unsigned program.

## Test

`tests/run.sh` (Git Bash) skis every event through real key events, walks the story opening and menus, and checks the rules, saves, avalanche balance and 144 generated mountains. Add `GAME=build/game/BluebirdDescent.exe` to test the built game. After changing physics or courses, refresh the medal times with `tools/gd.sh 60 --headless -s tests/par.gd -- --write`.

## Performance

1920x1080, average frames per second on the two busiest courses (Notch Cup with four racers, Crown final): RTX 3050 Laptop, High: 205 and 214. Intel Iris Xe, Medium: 75 to 90 and 66 to 88; Low: 135 and 88. Results on the Intel chip vary by about 20% from run to run. The first launch on a new machine prepares the graphics and can take 10 to 25 seconds to load on Intel; later loads take 1 to 5 seconds. Low, Medium, High and Ultra presets are picked for the graphics chip on first launch, and 3D resolution drops briefly if the frame rate dips.

`docs/DESIGN.md` explains the design. Credits and licenses are in `THIRD_PARTY.md`.
