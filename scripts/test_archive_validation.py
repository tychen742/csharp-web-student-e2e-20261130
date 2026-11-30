"""Check the root deployer's archive boundary before publishing releases."""
import io
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile

validator = Path(__file__).resolve().parents[1] / 'deploy' / 'validate_archive.py'
with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    cases = [('valid', 'StudentWeb', False), ('traversal', '../escape', False),
             ('data', './data/inventory.db', False), ('keys', 'keys/key.xml', False),
             ('symlink', 'StudentWeb', True), ('absolute', '/tmp/escape', False)]
    for name, member_name, symlink in cases:
        archive = root / (name + '.tar.gz')
        target = root / name
        target.mkdir()
        with tarfile.open(archive, 'w:gz') as bundle:
            member = tarfile.TarInfo(member_name)
            if symlink:
                member.type = tarfile.SYMTYPE
                member.linkname = '/etc/passwd'
                bundle.addfile(member)
            else:
                member.size = 4
                bundle.addfile(member, io.BytesIO(b'test'))
        result = subprocess.run([sys.executable, str(validator), str(archive), str(target)], capture_output=True)
        assert (result.returncode == 0) == (name == 'valid'), name
print('PASS: app archive accepted; traversal, absolute paths, links, and persistent data rejected')
