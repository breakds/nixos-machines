"""Give Zerobyte a consistent SQLite snapshot without access to the live DB."""

from contextlib import closing
import os
from pathlib import Path
import sqlite3
import sys
import tempfile

source, target = map(Path, sys.argv[1:])
try:
    with tempfile.TemporaryDirectory(dir=target.parent) as scratch:
        snapshot = Path(scratch) / "inquiries.sqlite"
        with closing(sqlite3.connect(source.as_uri() + "?mode=ro", uri=True)) as db, \
             closing(sqlite3.connect(snapshot)) as copy:
            db.backup(copy)
            copy.execute("SELECT 1 FROM inquiries LIMIT 1")
            if copy.execute("PRAGMA quick_check").fetchall() != [("ok",)]:
                raise ValueError
        os.chmod(snapshot, 0o640)
        os.replace(snapshot, target)
except (OSError, sqlite3.Error, ValueError):
    # Don't let a failed export look like today's backup.
    target.unlink(missing_ok=True)
    sys.exit("Could not stage a complete inquiry backup")
