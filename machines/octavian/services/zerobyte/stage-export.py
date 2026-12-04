"""Publish one complete daily export atomically in Zerobyte's read-only source."""

from datetime import datetime, time, timedelta
import gzip
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

def stage(source, target):
    backups = [p for p in source.glob("backup-*") if not p.is_symlink() and p.is_file()]
    if not backups:
        raise ValueError("No Kanidm export found")

    latest = max(backups, key=lambda p: p.stat().st_mtime)
    stamp = latest.stat().st_mtime
    now = datetime.now()
    # Before today's staging run, yesterday's 03:00 export is still current.
    day = now.date() if now.time() >= time(3, 15) else now.date() - timedelta(days=1)
    if not datetime.combine(day, time(3)).timestamp() <= stamp <= now.timestamp():
        raise ValueError("No valid export from the latest daily backup cycle")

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

source, target = map(Path, sys.argv[1:])
try:
    stage(source, target)
except (OSError, ValueError, EOFError):
    # The backup job selects this file explicitly. Fail it if staging failed.
    (target / "latest-export").unlink(missing_ok=True)
    sys.exit("Could not stage a current, complete Kanidm export")
