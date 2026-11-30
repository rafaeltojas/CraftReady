"""Build a reproducible, installable ZIP from the Craft Ready manifest."""
from hashlib import sha256
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT


def main():
    manifest = ADDON / "CraftReady.toc"
    toc = manifest.read_text(encoding="utf-8")
    version = re.search(r"^## Version: (\d+\.\d+\.\d+)$", toc, re.MULTILINE)[1]
    files = [manifest.name] + [line.strip() for line in toc.splitlines()
                               if line.strip() and not line.startswith("#")]
    if len(set(files)) != len(files) or any(Path(name).name != name for name in files):
        raise ValueError("Invalid addon manifest")
    target = ROOT / "dist" / f"CraftReady-{version}.zip"
    target.parent.mkdir(exist_ok=True)
    with ZipFile(target, "w") as archive:
        for name in sorted(files):
            info = ZipInfo(f"CraftReady/{name}", (2020, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            data = (ADDON / name).read_text(encoding="utf-8").encode("utf-8")
            archive.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(target) as archive:
        if archive.testzip() or set(archive.namelist()) != {f"CraftReady/{f}" for f in files}:
            raise ValueError("Invalid release ZIP")
    print(f"{target.name}  SHA-256 {sha256(target.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
