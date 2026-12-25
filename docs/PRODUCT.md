# Bluebird Descent: product

What the game is, who it is for, and what a player can do in it. How it is built is in [DESIGN.md](DESIGN.md).

![Title screen](images/title.jpg)

## In one paragraph

Bluebird Descent is a single-player skiing game for Windows, Mac, iPhone and iPad, set over one American winter. Wren Halloran has a wildcard entry to the American Winter Tour and one season to win enough to save the family ski hill in Colorado. The tour crosses six fictional resorts in six states, in seven disciplines, and ends back home.

## Who it is for

- Players who want a skiing game with real edge control, not a downhill runner.
- Players with an ordinary laptop. Integrated graphics are a target, not an afterthought.
- Players with ten minutes. A run lasts one to two minutes, and every run pays something.

## The player's loop

```mermaid
flowchart TB
    A[Tour map] --> B[Story and briefing]
    B --> C[Ski the run]
    C --> D[Medal and money]
    D --> E[Locker]
    E -->|new skis, next event| A
```

Free ski and the daily run skip the story and go straight to the snow. They pay prize money too.

## The season

```mermaid
flowchart TB
    CO1["<b>Bluebird Basin, Colorado</b><br/>First Tracks · Town Race"] --> VT
    VT["<b>Maple Notch, Vermont</b><br/>Blue Ice · Covered Bridge · Notch Cup"] --> MI
    MI["<b>Keweenaw Lights, Michigan</b><br/>Friday Night Lights · Under the Lamps · Lake Effect"] --> UT
    UT["<b>Red Mesa, Utah</b><br/>Red Rock Park · Powder Day · Mesa Super-G"] --> CA
    CA["<b>Sierra Crown, California</b><br/>The Crown · Golden State · Alpenglow Cross"] --> AK
    AK["<b>Raven Spine, Alaska</b><br/>Spine Lines · Whiteout"] --> FIN
    FIN["<b>Bluebird Basin, Colorado</b><br/>Homecoming · Bluebird Descent"]
```

| Resort | Light and weather | Character |
|---|---|---|
| Bluebird Basin, Colorado | Morning, then clear blue sky | Two lifts, one lodge, home |
| Maple Notch, Vermont | Overcast | Narrow trails and blue ice |
| Keweenaw Lights, Michigan | Night, floodlights, falling snow | A small hill and a loud crowd |
| Red Mesa, Utah | Low golden sun | Dry powder and red sandstone |
| Sierra Crown, California | Sunset | The longest, fastest hill before the final |
| Raven Spine, Alaska | Aurora, then a storm | No trails and no nets |

### Opening the next event

The next event opens after a bronze medal or better, or after three attempts. Nobody gets stuck.

```mermaid
flowchart LR
    S[Ski the event] --> M{Bronze or better?}
    M -- yes --> O[Next event opens]
    M -- no --> T{Third attempt?}
    T -- yes --> O
    T -- no --> S
```

## Disciplines

| Discipline | Won by | What matters |
|---|---|---|
| Slalom | Time | Tight poles. A missed gate costs 2 seconds |
| Giant slalom | Time | Start the turn above the gate |
| Downhill | Time | Hold the tuck |
| Ski cross | Place | Four racers, one track, contact allowed |
| Slopestyle | Score | Jumps and rails. Repeated tricks are worth less |
| Freeride | Score | Rings, drops and trees, away from the piste |
| Escape | Survival | Outrun an avalanche. Flares passed on the way decide the medal |

| Ski cross | Slopestyle | Escape |
|---|---|---|
| ![Four racers in ski cross](images/ski-cross.jpg) | ![A flip in slopestyle](images/slopestyle-flip.jpg) | ![Skiing ahead of the avalanche](images/avalanche.jpg) |

## Medals and money

| | Gold | Silver | Bronze |
|---|---|---|---|
| Timed events, against the reference run | Within 3% | Within 10% | Within 25% |
| Scored events, against the reference run | 95% of the score | 65% | 35% |
| Ski cross | 1st | 2nd | 3rd |
| Escape, share of the flares passed | 75% | 45% | Get out alive |
| Share of the event's prize | 50% + 25% + 25% | 50% + 25% | 50% |

Every finished story run also pays $50. Free ski pays $40, plus $40 for each medal step. The reference run is skied by the game's own bot with the player's physics, so every mark has been skied.

Tour points are 100 for gold, 80 for silver, 50 for bronze and 10 for a finish.

## Customization

Six pairs of skis, each with its own grip, glide, air and powder ratings, and six outfits. The skier in the locker changes as you move through the list, before you buy.

| Skis | Price | Best for |
|---|---|---|
| Lodge Rentals | Free | Getting down |
| Notch SL | $1,200 | Slalom and giant slalom |
| Lakeside Twin | $1,800 | Slopestyle |
| Mesa 118 | $2,600 | Freeride |
| Crown DH | $3,800 | Downhill and ski cross |
| Bluebird Signature | $9,000 | Everything |

| Hometown Red (free) | Patrol Pine ($500) | Night Session ($700) |
|---|---|---|
| ![Hometown Red](images/outfit-hometown-red.jpg) | ![Patrol Pine](images/outfit-patrol-pine.jpg) | ![Night Session](images/outfit-night-session.jpg) |
| **Mesa Dust ($700)** | **Retro '84 ($900)** | **Tour Champion (win a medal in the final)** |
| ![Mesa Dust](images/outfit-mesa-dust.jpg) | ![Retro '84](images/outfit-retro-84.jpg) | ![Tour Champion](images/outfit-tour-champion.jpg) |

Outfits change only the look.

## Replay value

- **Free ski:** any of the six mountains, any discipline except the escape, on a course generated from a mountain number.
- **Today's run:** one course chosen by the date.
- **Ghosts:** in timed events your best run skis beside you, with split times.
- **Records:** best result for each event, and season totals.

## Settings and accessibility

| Page | Options |
|---|---|
| Graphics | Quality (Low, Medium, High, Ultra), full screen, vertical sync, frame rate limit, automatic resolution, frame rate display |
| Audio | Master, music and effects volume |
| Gameplay | Miles or kilometers, landing assist, gate colors, camera shake, speed zoom, erase career |
| Controls | Every key can be changed. A gamepad works without setup |

For comfort and access: gates can be orange and purple instead of red and blue, camera shake and speed zoom can go down to zero, landing assist straightens the skier before touchdown, story scenes can be skipped, and every menu works from the keyboard.

## What it needs

- 64-bit Windows and a graphics chip with OpenGL 3.3, a Mac with macOS 10.15 or later (11 on Apple chips), or an iPhone or iPad with iOS 15 or later.
- About 190 MB of disk space. No installer, account or internet connection.
- Tested on one Windows laptop, on its Intel Iris Xe and its RTX 3050, on an M4 Max Mac and on an iPhone 15 Pro Max. Measured frame rates are in the [README](../README.md#performance). Other hardware has not been tested.

## Left out on purpose

Online multiplayer, licensed resorts or athletes, voice acting, a level editor, ads and purchases with real money.
