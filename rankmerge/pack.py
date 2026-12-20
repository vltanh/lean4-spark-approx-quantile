from zipfile import ZipFile, ZIP_DEFLATED, ZipInfo
from pathlib import Path
import sys
root=Path(sys.argv[1])
with ZipFile(sys.argv[2],"w") as z:
    for f in sorted(root.rglob("*.class")):
        z.writestr(ZipInfo(f.relative_to(root).as_posix()),f.read_bytes(),compress_type=ZIP_DEFLATED)
