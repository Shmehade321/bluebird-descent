# Bluebird Descent: design

How the game is built and why. What a player gets is in [PRODUCT.md](PRODUCT.md), and safety is in [SECURITY.md](SECURITY.md).

## Intent
A single-player skiing game for Windows, Mac, iPhone and iPad, set in one US winter season, with a story campaign, several
disciplines, a distinctive look, and performance that holds on integrated graphics.

## Approaches considered
| Option | Trade-off |
|---|---|
| **Godot 4.8, Compatibility (OpenGL 3.3) renderer: chosen** | Small install, no admin rights, one renderer that runs on both weak and strong GPUs. No volumetrics or screen-space GI, so the look relies on custom shaders. |
| Unreal Engine | Best out-of-the-box rendering, but a very large install and a high floor for minimal PCs. |
| Custom engine or web | Most control, but the time goes to the engine and not the game. |

## Pillars
1. **Carving feels good.** Custom ski physics (edge grip, sidecut turn radius, skid scrub, tuck drag), not a car controller.
2. **Every state has its own weather and light.** Six resorts, six moods.
3. **A story worth finishing.** Wren Halloran races the American Winter Tour to save the family hill.
4. **60 fps is a feature.** Dynamic resolution, four presets, first-run auto-detect.

## Structure

```mermaid
flowchart TB
    subgraph core["src/core: always loaded"]
        Game[Game<br/>moves between menu and runs]
        Save[Save]
        Settings[Settings]
        Sfx[Sfx]
        Catalog[Catalog<br/>events, gear]
    end
    subgraph sim["src/sim: rules, no rendering"]
        Course[Course<br/>generator]
        SkiSim[SkiSim and Tricks<br/>ski physics, scoring]
        Bot[Bot]
    end
    subgraph run["src/run"]
        Run[Run: one event]
    end
    subgraph world["src/world: what you see"]
        Mountain[Mountain]
        Skier[SkierView]
        Fx[Sky, snow, camera]
    end
    subgraph ui["src/ui"]
        Menu[Menu]
        Hud[Hud]
    end
    Catalog --> Game
    Game --> Menu
    Game -->|worker thread| Course
    Game --> Run
    Course --> Run
    Run --> SkiSim
    Bot -->|same controls as a player| SkiSim
    Run --> Mountain & Skier & Fx & Hud
    Run -->|result| Save
    Settings --> Run
    Run --> Sfx
```

- `src/core` autoloads: saving, settings, audio, moving between menu and runs. Also the catalogue of events and gear.
- `src/sim` rules with no rendering: course generator, ski physics, tricks, bot. Tests run these headless.
- `src/world` turns a course into meshes, sky, trees, particles and camera.
- `src/run` one event from the start gate to the result.
- `src/ui` menus, HUD, story.
- `src/shaders` snow, trees, rock, sky, skier and lens.
- `tools` Python scripts that make the models, audio, map, trees, skies and ranges.

## One run

`Game` covers the screen, builds the course on a worker thread, then draws one speck of every material
behind the cover so that no shader has to compile mid-run.

```mermaid
stateDiagram-v2
    [*] --> Loading
    Loading --> Intro: course built, materials warmed up
    Intro --> Count: 6 seconds, or jump
    Count --> Race: 3, 2, 1, GO
    Race --> Out: crosses the finish
    Race --> Over: caught by the avalanche
    Out --> Over: 3 seconds
    Over --> [*]: results page
    Race --> Loading: restart, then straight to the countdown
```

## Ski physics

The simulation runs at 120 steps a second and draws nothing. The same course and inputs always give the
same run, so medal times, ghosts and tests can be trusted. Rendering interpolates between steps.

```mermaid
stateDiagram-v2
    [*] --> Ground
    Ground --> Air: jump or drop-off
    Air --> Ground: good landing
    Air --> Rail: meets a rail
    Rail --> Air: end or jump
    Air --> Crash: bad landing
    Ground --> Crash: tree or rock
    Crash --> Ground: after 1.9 s
    Ground --> Done: finish
```

A landing holds if the skis are within 58 degrees of a straight or backwards line, the flip is within
62 degrees of complete, and the impact is not too hard.

On snow, the skis turn first and the skier's path follows only as fast as the snow grips. The gap between
the two is the skid, which costs speed. Ice, groomed snow and powder differ in grip and drag, and skis
multiply those values.

The bot drives the same physics as the player. It is the AI rival, the source of medal times, and the
playthrough test that proves each event can be finished.

```mermaid
flowchart LR
    Bot --> Rivals[Ski cross rivals]
    Bot --> Par[Medal marks<br/>assets/data/par.json]
    Bot --> Tests[Playthrough of all 18 events]
    Bot --> Free[Marks for free ski,<br/>worked out while you ski]
```

## The look

Everything on screen starts from a scan, a survey, a photograph or a script. Sources and licenses are in
[THIRD_PARTY.md](../THIRD_PARTY.md).

```mermaid
flowchart LR
    PH1[Poly Haven<br/>scanned firs] --> T[make_trees.py] --> TR[Branch cards near,<br/>8-view images far]
    PH2[Poly Haven<br/>sky photographs] --> S[make_skies.py] --> SK[5 sky panoramas]
    PH3[Poly Haven<br/>textures] --> F[fetch_textures.py] --> TX[Rock, wood, stone,<br/>cloth, snow]
    US[USGS<br/>elevation data] --> R[make_ranges.py] --> RG[6 real mountain ranges]
    MH[MakeHuman body] --> K[Skier script,<br/>not published] --> SR[Skier with<br/>simulated cloth]
    NE[Natural Earth] --> M[make_map.py] --> MP[Tour map]
    CODE[Code only] --> G[make_models.py<br/>make_audio.py<br/>make_snow.py] --> OT[Buildings, lifts, gear,<br/>all sound and music, ski marks]
```

- **Skies:** night and aurora are drawn by a shader. The rest are photographs, and the storm reuses the overcast one.
- **Shadows:** real shadows close to the skier. Every tree's shadow is also painted into one map of the slope, which covers the distance and the Low preset.
- **Skier:** each pose is computed from the simulation. There are no animation files.

| Clear day | Overcast | Night |
|---|---|---|
| ![Downhill on a clear day](images/downhill.jpg) | ![Slalom under cloud](images/slalom.jpg) | ![Slalom under floodlights](images/night-slalom.jpg) |
| **Golden hour** | **Sunset** | **Aurora** |
| ![Freeride at golden hour](images/freeride-ring.jpg) | ![Downhill at sunset](images/downhill-sunset.jpg) | ![Freeride under the aurora](images/aurora.jpg) |

## One game on every platform

Windows, Mac and iOS run the same scripts, assets, renderer and physics. The medal times worked out on Windows and on an Apple chip are identical.

- **Mac:** the app carries the same texture files as Windows (S3TC), so nothing is compressed a second time.
- **iPhone and iPad:** textures use ETC2, which those chips can read. `src/ui/touch.gd` presses the same actions as a key or gamepad. Menus and the HUD keep clear of the notch, the speed dial moves up to make room for the right thumb, and Quit, Full screen and Vertical sync are left out.
- Start the game on a computer with `-- --touch` to see the phone layout.

## Holding the frame rate

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| Sun shadow map | Off | 1024 | 2048 | 4096 |
| Antialiasing | Off | 2x | 4x | 8x |
| 3D resolution | 80% | 100% | 100% | 100% |
| Ambient occlusion | Off | Off | Off | On |

The first launch picks Low, Medium or High from the graphics chip. Ultra is the player's choice. During a run:

```mermaid
flowchart LR
    F[Frame time] --> Q{Over the target?}
    Q -- "slow for 0.35 s" --> D[3D resolution down 7 points<br/>never below 50%]
    Q -- "steady for 5 s" --> U[3D resolution up 5 points<br/>up to the preset]
    D --> F
    U --> F
```

The HUD always stays at full resolution.

## Testing

`tests/run.sh` runs 28 groups of checks without a window: rules, saves, avalanche balance, the story
opening and menus through real key events, all 18 events, and 144 generated mountains.
`tests/probe.gd` drives the real game for frame rate measurements and for the screenshots in these pages.

## Events
18 story events: slalom, giant slalom, downhill, ski cross, slopestyle, freeride and an avalanche escape,
plus free ski on any mountain and a seeded daily run.

## Not included
Online multiplayer, licensed resorts or athletes, voice acting, a level editor.
