"""Stage the original compiled Cocos UI resources for an iOS source build."""
from hashlib import sha256
from pathlib import Path
from shutil import copyfileobj, copytree
from zipfile import ZipFile
import sys

archive, destination = map(Path, sys.argv[1:])
with archive.open("rb") as stream:
    digest = sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(block)
    if digest.hexdigest() != "96bb5c01631e2c5927c761b14839dfb53fabaf09d8a20e24250cbc29686a364b":
        sys.exit("Unexpected Kirikiroid2 1.3.9 IPA checksum")
prefix = "Payload/Kirikiroid2.app/"
with ZipFile(archive) as source:
    for entry in source.infolist():
        if not entry.filename.startswith(prefix) or entry.is_dir():
            continue
        path = Path(entry.filename[len(prefix):])
        if path.is_absolute() or ".." in path.parts:
            raise ValueError(path)
        if path.parts[0] not in {"Default", "img", "ui"} and str(path) not in {
            "DroidSansFallback.ttf", "default.cur", "navBar.png", "navBar@2x.png"
        }:
            continue
        target = destination / path
        target.parent.mkdir(parents=True, exist_ok=True)
        with source.open(entry) as inp, target.open("wb") as out:
            copyfileobj(inp, out)
root = Path(__file__).resolve().parents[2]
copytree(root / "cocos/kr2/Resources/res/locale", destination / "locale", dirs_exist_ok=True)
