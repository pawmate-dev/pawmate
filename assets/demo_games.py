"""Import the supplied Unity export. Keep untouched sprites and playable levels only."""

import base64
import gzip
import itertools
import json
import shutil
import struct
import subprocess
from collections import Counter, defaultdict
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from puzzle_checks import replay

SOURCE = Path(".temp/demo-games/out")
DEST = Path("client/demo_games.paw")
NAMES = {
    "Shikaku": "shikaku",
    "Queens": "kings",
    "Pipes": "pipes",
    "Zip": "snap",
    "Bridges": "atoms",
    "Tango": "mambo",
    "Kami": "mosaic",
    "Arrows": "arrows",
}


def table(raw, offset):
    """Unity jagged string array. Each UTF-8 token is padded to four bytes."""

    def integer():
        nonlocal offset
        value = struct.unpack_from("<I", raw, offset)[0]
        offset += 4
        if value > 96:
            raise ValueError("oversize grid")
        return value

    rows = []
    for _ in range(integer()):
        row = []
        for _ in range(integer()):
            size = integer()
            row.append(raw[offset : offset + size].decode())
            offset += (size + 3) & ~3
        rows.append(row)
    return rows, offset


def arrows(raw, start):
    """Positions run from tail to tip. Keep the complete path for slide animation."""
    words = memoryview(raw[start:]).cast("i")
    _, w, h, count = words[:4]
    paths = []
    taken = set()
    pos = 4
    for _ in range(count):
        size = words[pos]
        pos += 1
        path = []
        for _ in range(size):
            x, y = words[pos : pos + 2]
            pos += 2
            if not (0 <= x < w and 0 <= y < h) or y * w + x in taken:
                raise ValueError("overlap")
            taken.add(y * w + x)
            path.append(y * w + x)
        dx, dy = words[pos : pos + 2]
        pos += 2
        if len(path) < 2 or path[-1] - path[-2] != dx + w * dy:
            raise ValueError("head")
        paths.append(path)
    if count < 2 or max(w, h) > 96:
        return
    return [w, h, paths]


def decode(key, raw):
    start = (15 + struct.unpack_from("<I", raw, 8)[0]) & ~3
    if key == "Arrows":
        return arrows(raw, start)
    extra = {"Tango": 20, "Queens": 20, "Pipes": 12, "Kami": 12}.get(key, 4)
    rows, end = table(raw, start + extra)
    h, w = len(rows), len(rows[0])
    if min(w, h) < 3 or any(len(row) != w for row in rows):
        return
    cells = [cell for row in rows for cell in row]
    tail = memoryview(raw[end:]).cast("i")
    if key == "Zip":
        route = sorted(range(w * h), key=lambda i: int(cells[i]))
        clues = [x + w * y for x, y in zip(tail[1::2], tail[2::2])]
        if (
            [i for i in route if i in clues] != clues
            or route[0] != clues[0]
            or route[-1] != clues[-1]
        ):
            return
        return [w, h, route, clues]
    if key == "Tango":
        hints, _ = table(raw, end)
        edges = []
        for y, row in enumerate(hints):
            for x, mark in enumerate(row):
                if mark:
                    a = y // 2 * w + x
                    b = a + (w if y % 2 else 1)
                    if (cells[a].lower() == cells[b].lower()) != (mark == "="):
                        return
                    edges.append([a, b, 1 if mark == "=" else 2])
        if h == w and w % 2 == 0:
            return [w, h, "".join(cells), edges]
    if key == "Queens":
        regions = [int(s.rstrip("q")) for s in cells]
        kings = [i for i, s in enumerate(cells) if s.endswith("q")]
        if (
            h == w == len(kings) == len(set(regions)) == len({regions[i] for i in kings})
            and len({i % w for i in kings}) == w
            and len({i // w for i in kings}) == w
            and all(abs(a % w - b % w) > 1 for a, b in itertools.pairwise(kings))
        ):
            return [w, h, regions, [i % w for i in kings]]
    if key == "Shikaku":
        groups = defaultdict(list)
        clues = {}
        for i, s in enumerate(cells):
            if s == "-10":
                continue
            groups[s.rstrip("!")].append(i)
            if s.endswith("!"):
                clues[s[:-1]] = i
        patches = []
        for name, items in groups.items():
            first, last = items[0], items[-1]
            if name not in clues or len(items) != int(name[:-1]):
                return
            if items != [
                y * w + x
                for y in range(first // w, last // w + 1)
                for x in range(first % w, last % w + 1)
            ]:
                return
            patches.append([first, last, clues[name], len(items)])
        return [w, h, patches, [i for i, s in enumerate(cells) if s == "-10"]] if patches else None
    if key == "Bridges" and all(s in ("", "-", "=", "'", '"') or s.isdigit() for s in cells):
        return [w, h, "".join(s or "." for s in cells)]
    if key == "Kami" and tail[0] > 0:
        colors = sorted(set(map(int, cells)))
        moves = [
            [x + w * y, colors.index(c)] for x, y, c in zip(tail[1::3], tail[2::3], tail[3::3])
        ]
        if any(i >= w * h or i < 0 for i, _ in moves):
            return
        return [w, h, [colors.index(int(s)) + 1 for s in cells], moves, len(colors)]
    if key == "Pipes":
        # Rotate clockwise in screen coordinates, starting with the atlas orientation.
        masks = []
        for s in cells:
            mask = {"S": 10, "E": 9, "O": 8, "T": 7, "X": 15}[s[0]]
            d = int(s[1])
            masks.append((mask << d | mask >> (4 - d)) & 15)
        source = next(i for i, s in enumerate(cells) if s.endswith("!"))
        return [w, h, masks, source, tail[0]]


def menu_font(path):
    """Bundle all localized game copy so setup and play avoid system font lookups."""
    if path.stem != "NotoSansSC-Medium":
        return path.read_bytes()
    subset = shutil.which("pyftsubset")
    if not subset:
        # The native Chinese face remains available without FontTools.
        return None
    titles = json.loads(Path("client/ui/zh.json").read_text(encoding="utf-8"))
    text = "".join(sorted(set("".join(titles.values()))))
    with TemporaryDirectory() as folder:
        target = Path(folder) / path.name
        subprocess.run([subset, str(path), f"--text={text}", f"--output-file={target}"], check=True)
        return target.read_bytes()


def build():
    buckets = defaultdict(list)
    skipped = Counter()
    with gzip.open(SOURCE / "levels/owned_levels_raw.jsonl.gz") as stream:
        for line in stream:
            meta = json.loads(line)
            key = meta["script"][:-5]
            if key not in NAMES:
                continue
            raw = base64.b64decode(meta["payload_b64"])
            try:
                level = decode(key, raw)
                if level and not replay(key, level):
                    level = None
            except (ValueError, IndexError, KeyError, struct.error, StopIteration):
                level = None
            if not level:
                skipped[key] += 1
                continue
            tier = min(raw[4], 2)
            if key == "Pipes" and tier == 0 and level[:2] != [5, 5]:
                tier = 1
            buckets[f"{NAMES[key]}/{tier}"].append(level)
    temporary = Path("build/demo_games.zip")
    with ZipFile(temporary, "w") as pack:

        def write(name, content):
            pack.writestr(ZipInfo(name), content, compress_type=ZIP_DEFLATED)

        for font in sorted(Path("build/demo-fonts").glob("*.ttf")):
            if data := menu_font(font):
                write(font.name, data)
        # ZIPReader searches sequentially. Place UI assets before the hundreds
        # of level chunks so opening the library never scans the entire catalog.
        for key, name in NAMES.items():
            suffix = "_light" if key in ("Arrows", "Zip") else ""
            write(name, (SOURCE / f"sprites/game_icon_{key.lower()}{suffix}.png").read_bytes())
            write(
                "dark_" + name, (SOURCE / f"sprites/game_icon_{key.lower()}_dark.png").read_bytes()
            )
        for path in sorted((SOURCE / "sprites").glob("*.png")):
            if (
                path.name.startswith(
                    ("pipes_", "queens_", "tango_", "shikaku_", "bridges_", "kami-", "zip-")
                )
                and "rules" not in path.name
            ):
                write(path.stem, path.read_bytes())
        for key, levels in sorted(buckets.items()):
            print(key, len(levels))
            write(key + "/count", str(len(levels)))
            for index in range(0, len(levels), 64):
                write(
                    key + "/" + str(index // 64),
                    json.dumps(levels[index : index + 64], separators=(",", ":")),
                )
    print("Skipped instructional fragments or incomplete data:", skipped)
    stage = DEST.with_suffix(".tmp")
    stage.write_bytes(temporary.read_bytes())
    stage.replace(DEST)


if __name__ == "__main__":
    build()
