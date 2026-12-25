# Bluebird Descent

![Bluebird Descent title screen](docs/images/title.jpg)

A skiing game about one American winter. Wren Halloran has a season on the tour to save the family ski hill in Colorado.

- **18 story events** at six fictional resorts, from Colorado to Alaska
- **Seven disciplines:** slalom, giant slalom, downhill, ski cross, slopestyle, freeride and an avalanche escape
- **Tricks, rivals and ghosts:** spins, flips, grabs and rails, three rivals in ski cross, and your best timed run to chase
- **Six pairs of skis and six outfits** to earn
- **Endless free ski** on generated mountains, with a new run every day
- **Made for ordinary laptops:** four quality levels, and it averaged above 60 frames per second on the Intel Iris Xe laptop it was tested on

[Play](#play) · [Screenshots](#screenshots) · [Build](#build) · [Product guide](docs/PRODUCT.md) · [Design](docs/DESIGN.md) · [Security](docs/SECURITY.md)

## Screenshots

All pictures are unedited captures from the game on the High setting, apart from being scaled down. The career shown in the menus is a sample.

### Racing

| Giant slalom, Colorado | Ski cross, Vermont |
|---|---|
| ![Giant slalom gate on a clear day](docs/images/giant-slalom.jpg) | ![Four racers side by side in ski cross](docs/images/ski-cross.jpg) |
| **Night slalom, Michigan** | **Downhill at sunset, California** |
| ![Slalom under floodlights in falling snow](docs/images/night-slalom.jpg) | ![Downhill at sunset](docs/images/downhill-sunset.jpg) |

### Tricks, freeride and survival

| Slopestyle flip, Utah | Freeride through the rings, Utah |
|---|---|
| ![Upside down over a slopestyle jump](docs/images/slopestyle-flip.jpg) | ![Jumping through a ring at golden hour](docs/images/freeride-ring.jpg) |
| **Freeride under the aurora, Alaska** | **Avalanche escape, Alaska** |
| ![In the air under green and purple aurora](docs/images/aurora.jpg) | ![Skiing through a storm with the slide behind](docs/images/avalanche.jpg) |

### Season and story

| Tour map | Story scenes |
|---|---|
| ![Map of the United States with the tour stops and events](docs/images/tour-map.jpg) | ![June Okafor speaking before an event](docs/images/story.jpg) |
| **Event briefing with medal marks** | **Results** |
| ![Briefing page](docs/images/briefing.jpg) | ![Gold medal results page](docs/images/results.jpg) |
| **Free ski: any mountain, any discipline** | **Records** |
| ![Free ski page](docs/images/free-ski.jpg) | ![Records page](docs/images/records.jpg) |

### Customization

Skis change how you ski. Outfits change how you look. The skier updates as you browse.

| Skis, with their ratings | Patrol Pine |
|---|---|
| ![Locker with the ski list](docs/images/locker-skis.jpg) | ![Green outfit](docs/images/outfit-patrol-pine.jpg) |
| **Night Session** | **Retro '84** |
| ![Purple outfit](docs/images/outfit-night-session.jpg) | ![White, pink and blue outfit](docs/images/outfit-retro-84.jpg) |
| **Mesa Dust** | **Tour Champion, won in the final** |
| ![Orange outfit](docs/images/outfit-mesa-dust.jpg) | ![Blue and white outfit](docs/images/outfit-tour-champion.jpg) |

### Settings

| Graphics | Gameplay |
|---|---|
| ![Graphics settings](docs/images/settings-graphics.jpg) | ![Gameplay settings](docs/images/settings-gameplay.jpg) |
| **Controls** | **Audio** |
| ![Key bindings](docs/images/settings-controls.jpg) | ![Audio settings](docs/images/settings-audio.jpg) |

### Cameras and pause

| Event intro | Helmet camera |
|---|---|
| ![Intro fly-over with the event card](docs/images/intro.jpg) | ![View from the helmet](docs/images/camera-helmet.jpg) |
| **Looking back at the rivals** | **Pause** |
| ![Looking back up the hill](docs/images/camera-look-back.jpg) | ![Pause menu](docs/images/pause.jpg) |

## Play

- **Windows:** run `build\game\BluebirdDescent.exe`. Keep the `.pck` file beside it.
- **Mac:** open `build/macos/Bluebird Descent.app`.
- **iPhone and iPad:** put it on your own device with Xcode, see [Build](#build).

Nothing needs installing on a computer. The built game is not stored in git; to make it, see below.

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

Every key can be changed in Settings. On a Mac, use E for Flow: Ctrl with an arrow key switches desktops.

On a phone, the left thumb steers, pushes up to tuck and pulls down to brake. The right thumb has JUMP, FLOW and the four grabs. The buttons hide while you play with a gamepad.

Saves live in `%APPDATA%\BluebirdDescent` on Windows and `~/Library/Application Support/BluebirdDescent` on a Mac.

## Build

On Windows:

```powershell
powershell -ExecutionPolicy Bypass -File tools\build.ps1
```

On a Mac, with Xcode for the iPhone builds:

```bash
tools/build.sh macos      # Apple and Intel chips
tools/build.sh ios        # an Xcode project; set TEAM=<your Apple team ID> to also build a signed app
tools/build.sh ios-sim    # iPhone and iPad simulator
```

The simulator draws this game without the graphics chip, so expect many seconds per frame there. Judge speed and looks on a real device.

The first build downloads Godot 4.8 into `.tools` and checks it against the published SHA-512 sums. The game ships Godot's own unmodified runtime with the data file next to it, because some antivirus tools hold back a newly created unsigned program.

## Test

`tests/run.sh` (Git Bash on Windows, Terminal on a Mac) skis every event through real key events and one with touches, walks the story opening and menus, and checks the rules, saves, avalanche balance and 144 generated mountains. Add `GAME=build/game/BluebirdDescent.exe` to test the built game. After changing physics or courses, refresh the medal times with `tools/gd.sh 60 --headless -s tests/par.gd -- --write`.

## Performance

1920x1080, average frames per second on the two busiest courses (Notch Cup with four racers, Crown final): RTX 3050 Laptop, High: 205 and 214. Intel Iris Xe, Medium: 75 to 90 and 66 to 88; Low: 135 and 88. Results on the Intel chip vary by about 20% from run to run. On an Apple M4 Max Mac, High: 182 on the Crown final. An iPhone 15 Pro Max holds 60 on the Crown final on Medium and High. The first launch on a new machine prepares the graphics and can take 10 to 25 seconds to load on Intel; later loads take 1 to 5 seconds. Low, Medium, High and Ultra presets are picked for the graphics chip on first launch, and 3D resolution drops briefly if the frame rate dips.

## Documents

- [docs/PRODUCT.md](docs/PRODUCT.md): the season, disciplines, medals, gear and settings
- [docs/DESIGN.md](docs/DESIGN.md): how the game is built, with diagrams
- [docs/SECURITY.md](docs/SECURITY.md): what the game can touch, and how to report a problem
- [THIRD_PARTY.md](THIRD_PARTY.md): credits and licenses of work by others

## License

The code is open source under the [GNU GPL version 3](LICENSE). The original artwork, sound and music, the scripts that make them, and the name Bluebird Descent, are reserved. If you share a game built from this code, publish its source under the same license, use your own artwork and pick a different name. [LICENSING.md](LICENSING.md) has the details.
