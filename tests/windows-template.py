"""Fetch just the Windows release template from the official multi-platform archive."""
from pathlib import Path
from urllib.request import urlopen, Request
from zipfile import ZipFile
import io

url = 'https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz'


class Archive(io.RawIOBase):
    def __init__(self):
        with urlopen(Request(url, headers={"Range": "bytes=0-0"}), timeout=60) as response:
            self.url = response.url
            self.size = int(response.headers["Content-Range"].split("/")[-1])
        self.pos = 0

    def seek(self, offset, whence=0):
        self.pos = [0, self.pos, self.size][whence] + offset
        return self.pos

    def tell(self):
        return self.pos

    def read(self, count=-1):
        end = min(self.pos + count, self.size) if count >= 0 else self.size
        if end <= self.pos:
            return b""
        req = Request(self.url, headers={"Range": f"bytes={self.pos}-{end-1}"})
        with urlopen(req, timeout=120) as response:
            if response.status != 206:
                raise RuntimeError("Missing range support")
            data = response.read()
        self.pos += len(data)
        return data


output = Path(".build/windows_release_x86_64.exe")
output.parent.mkdir(exist_ok=True)
with ZipFile(Archive()) as templates:
    assert templates.read('templates/version.txt').strip() == b'4.8.stable'
    output.write_bytes(templates.read("templates/" + output.name))
print(output, output.stat().st_size)
