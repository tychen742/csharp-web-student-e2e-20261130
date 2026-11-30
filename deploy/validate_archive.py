"""Extract only regular application files beneath a new deployment directory."""
import pathlib
import sys
import tarfile

archive, destination = sys.argv[1:]
root = pathlib.Path(destination).resolve()
with tarfile.open(archive, "r:gz") as bundle:
    members = bundle.getmembers()
    if len(members) > 10000 or sum(member.size for member in members) > 300 * 1024 * 1024:
        raise ValueError("Deployment exceeds extraction limits")
    for member in members:
        path = pathlib.PurePosixPath(member.name)
        if path.is_absolute() or ".." in path.parts or not (member.isdir() or member.isfile()):
            raise ValueError("Unsafe archive member")
        if path.parts and path.parts[0] in {"data", "keys"}:
            raise ValueError("Persistent data must not be included in deployments")
    bundle.extractall(root, members=members, filter="data")
if not (root / "StudentWeb").is_file():
    raise ValueError("Missing StudentWeb executable")
