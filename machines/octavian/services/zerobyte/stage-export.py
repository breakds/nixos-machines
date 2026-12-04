"""Publish one complete daily export atomically in Zerobyte's read-only source."""

import gzip
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import time

source, target = map(Path, sys.argv[1:])
backups = [p for p in source.glob("backup-*") if not p.is_symlink() and p.is_file()]
if not backups:
    sys.exit("No Kanidm export found")

latest = max(backups, key=lambda p: p.stat().st_mtime)
stamp = latest.stat().st_mtime
if not 0 <= time.time() - stamp <= 25 * 3600:
    sys.exit("Newest Kanidm export is stale or future-dated")

with tempfile.TemporaryDirectory(dir=target.parent) as scratch:
    staged = Path(scratch) / "export"
    shutil.copyfile(latest, staged)
    with staged.open("rb") as stream:
        compressed = stream.read(2) == b"\x1f\x8b"
    # Parse the entire export before publishing it. Never log its contents.
    with (gzip.open if compressed else open)(staged, "rb") as stream:
        json.load(stream)
    os.chmod(staged, 0o640)
    os.utime(staged, (stamp, stamp))
    os.replace(staged, target / "latest-export")
