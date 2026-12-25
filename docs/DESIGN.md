# Bluebird Descent: design

## Intent
A single-player Windows skiing game set in one US winter season, with a story campaign, several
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
- `src/core` autoloads: saving, settings, audio, catalogue of events and gear.
- `src/sim` rules with no rendering: course generator, ski physics, tricks, bot. Tests run these headless.
- `src/world` turns a course into meshes, sky, trees, particles and camera.
- `src/run` one event from the start gate to the result.
- `src/ui` menus, HUD, story.
- `tools` Python scripts that generate the models, audio and map. Every generated asset can be rebuilt.

The bot drives the same physics as the player. It is the AI rival, the source of medal times, and the
playthrough test that proves each event can be finished.

## Events
18 story events: slalom, giant slalom, downhill, ski cross, slopestyle, freeride and an avalanche escape,
plus free ski on any mountain and a seeded daily run.

## Not included
Online multiplayer, licensed resorts or athletes, voice acting, a level editor.
