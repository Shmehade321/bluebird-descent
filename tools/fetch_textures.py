"""Downloads the CC0 Poly Haven textures the game uses and checks their published MD5s."""
import hashlib, json, pathlib, subprocess
OUT = pathlib.Path(__file__).parent.parent / "assets/textures"
def get(u):
    # curl ships with Windows and validates TLS against the Windows certificate store.
    return subprocess.run(["curl", "-sSfL", "--retry", "3", u], check=True, stdout=subprocess.PIPE).stdout
for asset, kinds in {"snow_02": ["nor_gl"], "snow_field_aerial": ["nor_gl"], "terlenka": ["nor_gl"], "rock_face_03": ["Diffuse", "nor_gl"], "cliff_side": ["Diffuse", "nor_gl"], "weathered_plank_siding": ["Diffuse", "nor_gl"], "rustic_stone_wall": ["Diffuse", "nor_gl"]}.items():
    info = json.loads(get(f"https://api.polyhaven.com/files/{asset}"))
    for k in kinds:
        f = info[k]["1k"]["jpg"]
        data = get(f["url"])
        assert hashlib.md5(data).hexdigest() == f["md5"], f"checksum mismatch: {asset} {k}"
        (OUT / f"{asset}_{k.lower()}.jpg").write_bytes(data)
        print("ok", asset, k, len(data))
