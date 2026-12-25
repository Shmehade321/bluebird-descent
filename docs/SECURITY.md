# Security

## Reporting a problem

Please report security problems privately, not in a public issue: open the [Security tab](https://github.com/Shmehade321/bluebird-descent/security) and choose **Report a vulnerability**. Say what you did, what happened, and which commit you used.

Fixes are made on `main`. Older commits are not patched.

## What the game does and does not do

- **No network code.** Nothing in `src/` opens a connection. There are no accounts, no telemetry, no ads and no updates.
- **No other programs.** The game does not start other programs or open links.
- **No admin rights.** It has no installer and writes only to its own folder in the user's profile.
- **No personal data.** Saves hold progress, records and options.

## Trust boundaries

```mermaid
flowchart LR
    subgraph PC[Player's computer]
        subgraph G[Game folder]
            EXE[BluebirdDescent.exe<br/>Godot runtime]
            PCK[BluebirdDescent.pck<br/>game code and art]
        end
        subgraph U["%APPDATA%\BluebirdDescent"]
            SAVE[career.json and .bak]
            CFG[settings.cfg]
            GH[ghosts/*.bin]
        end
        EXE -->|loads and trusts| PCK
        SAVE <-->|checked data| EXE
        GH <-->|plain data, no objects| EXE
        CFG <-->|checked data| EXE
    end
    NET((Internet)) -. no connection .- EXE
```

| File | How it is read | If it is damaged or hostile |
|---|---|---|
| `career.json` | Parsed as JSON. The file must be a version 1 career, and each top-level value must have the expected type | If the file cannot be read or is not version 1, the backup is tried, then a new career starts. If only one value is missing or has the wrong type, that value alone goes back to its default and the backup is not used |
| `ghosts/*.bin` | Read as plain values with object decoding off. Version and course length must match | An unexpected version or length is ignored |
| `settings.cfg` | Read by the game's own reader, which accepts only switches, numbers and key codes | Unknown or wrong entries are ignored and numbers are kept in range. The file cannot load or run anything |
| `BluebirdDescent.pck` | Contains the game's code | **Treat it as a program.** Anyone who can replace it can change what the game does |

Saves are not encrypted or signed. A player can edit their own money and medals, which harms nobody in a single-player game.

### How a save is written

A crash part way through a save leaves the old file or its backup in place. The new file is read back before it is used, and a damaged save is never copied over the backup.

```mermaid
sequenceDiagram
    participant G as Game
    participant T as career.json.tmp
    participant S as career.json
    participant B as career.json.bak
    G->>T: write the new career
    G->>T: read it back, stop if it is damaged
    G->>B: copy the current save to the backup, if it is readable
    G->>S: rename the temporary file over the save
    Note over G,B: On load: career.json, then .bak, then a new career
```

## Getting and building the game safely

```mermaid
flowchart TB
    GO[Godot 4.8 release<br/>on GitHub] -->|HTTPS| H{SHA-512 matches<br/>the published sum?}
    H -- no --> X[Delete and stop]
    H -- yes --> B[tools/build.ps1]
    SRC[This repository] --> B
    B --> OUT[Unmodified Godot runtime<br/>+ game data file]
```

- `tools/build.ps1` downloads Godot over HTTPS and stops if the SHA-512 sum is wrong. The sums come from the same release page, so this catches a damaged download, not a compromised release page.
- `tools/fetch_textures.py` checks each texture against the MD5 that Poly Haven publishes. That also guards against damage, not against a determined attacker.
- The built `BluebirdDescent.exe` is **not code-signed**, so Windows may show a warning. It is Godot's release runtime, byte for byte. To check it after a build:

```powershell
Get-FileHash build\game\BluebirdDescent.exe, .tools\godot\editor_data\export_templates\4.8.stable\windows_release_x86_64.exe
```

The two hashes must be equal. Do not turn off your antivirus to run the game.

- The built Mac app is signed only for the computer that made it and is **not notarized by Apple**, so another Mac may refuse to open it.
- The iOS project holds no Apple team ID. `tools/build.sh` reads it from the `TEAM` variable.
- The built game also contains the project's test scripts. They run only when the game is started with a `--probe=` option.

## Protecting the repository

- `main` and `development` cannot be deleted or force pushed, and change only through pull requests.
- Secret scanning with push protection, Dependabot alerts and private vulnerability reporting are on.
- The game has no third-party packages. What it includes is listed in [THIRD_PARTY.md](../THIRD_PARTY.md).
- Never commit keys, tokens or save files. The project needs no secrets to build.
