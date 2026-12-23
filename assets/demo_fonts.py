"""Optional UnityPy step for the supplied Android demo's in-game fonts."""

from pathlib import Path
from zipfile import ZipFile

import UnityPy


def extract():
    target = Path("build/demo-fonts")
    target.mkdir(exist_ok=True, parents=True)
    with ZipFile(".temp/base.apk") as apk:
        scene = UnityPy.load(apk.read("assets/bin/Data/data.unity3d"))
    for obj in scene.objects:
        if obj.type.name != "Font":
            continue
        font = obj.read()
        if font.m_Name in (
            "Newsreader_24pt-Medium",
            "NotoSansSC-Medium",
            "Roboto-Bold",
            "Roboto-Regular",
        ):
            (target / (font.m_Name + ".ttf")).write_bytes(bytes(font.m_FontData))


if __name__ == "__main__":
    extract()
