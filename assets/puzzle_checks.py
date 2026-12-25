"""Reject non-playable tutorial fragments and compute missing replay moves."""

import itertools
from collections import Counter
from functools import lru_cache


@lru_cache(maxsize=128)
def neighbours(w, h):
    return [
        [
            i - w if i >= w else -1,
            i + 1 if i % w < w - 1 else -1,
            i + w if i + w < w * h else -1,
            i - 1 if i % w else -1,
        ]
        for i in range(w * h)
    ]


def solve_pipes(w, h, masks, wrap):
    """Propagate matching ends from the outside in before trying rotations."""
    edges = [row.copy() for row in neighbours(w, h)]
    for i, row in enumerate(edges):
        if wrap & 1:
            if row[1] < 0:
                row[1] = i - w + 1
            if row[3] < 0:
                row[3] = i + w - 1
        if wrap & 2:
            if row[0] < 0:
                row[0] = i + w * (h - 1)
            if row[2] < 0:
                row[2] = i - w * (h - 1)
    options = [{((m << d) | (m >> (4 - d))) & 15 for d in range(4)} for m in masks]
    budget = 500

    def solve(options, pending):
        nonlocal budget
        budget -= 1
        while pending:
            i = pending.pop()
            for d, j in enumerate(edges[i]):
                bit = 1 << d
                opposite = 1 << ((d + 2) % 4)
                allowed = {bool(o & opposite) for o in options[j]} if j >= 0 else {False}
                if len(allowed) == 2:
                    continue
                subset = {m for m in options[i] if bool(m & bit) in allowed}
                if not subset:
                    return
                if subset != options[i]:
                    options[i] = subset
                    pending.update(k for k in edges[i] if k >= 0)
        choice = min(
            (i for i, s in enumerate(options) if len(s) > 1),
            key=lambda i: len(options[i]),
            default=None,
        )
        if choice is None:
            result = [next(iter(s)) for s in options]
            seen = {0}
            queue = [0]
            for i in queue:
                for d, j in enumerate(edges[i]):
                    if result[i] & (1 << d) and j not in seen:
                        seen.add(j)
                        queue.append(j)
            return result if len(seen) == w * h else None
        for mask in sorted(options[choice]):
            if budget <= 0:
                return
            trial = options.copy()
            trial[choice] = {mask}
            answer = solve(trial, {j for j in edges[choice] if j >= 0})
            if answer:
                return answer

    return solve(options, set(range(w * h)))


def replay(key, level):
    w, h, cells, *rest = level
    adjacent = neighbours(w, h)
    if key == "Arrows":
        # Each path depends on every arrow in its forward ray. A cycle
        # means the board cannot be cleared by any order of taps.
        owner = {i: p[-1] for p in cells for i in p}
        blockers = {}
        for path in cells:
            tip = path[-1]
            d = (-w, 1, w, -1).index(tip - path[-2])
            ray = set()
            j = adjacent[tip][d]
            while j != -1:
                if j in owner:
                    ray.add(owner[j])
                j = adjacent[j][d]
            blockers[tip] = ray
        done = set()
        order = []
        while blockers:
            ready = [i for i, r in blockers.items() if r <= done]
            if not ready:
                return False
            for i in ready:
                del blockers[i]
            order.extend(ready)
            done.update(ready)
        level.append(order)
    if key == "Pipes":
        answer = solve_pipes(w, h, cells, rest[1])
        if not answer or cells == answer:
            return False
        level.append(answer)
    if key == "Bridges":
        # Some instruction cards only demonstrate a single connection.
        # They have clue numbers but no complete answer graph.
        dots = {i: int(c) for i, c in enumerate(cells) if c.isdigit()}
        graph = {i: set() for i in dots}
        for i in dots:
            for d, marks in ((1, "-="), (2, "'\"")):
                j = adjacent[i][d]
                if j < 0 or cells[j] not in marks:
                    continue
                token = cells[j]
                while j >= 0 and cells[j] == token:
                    j = adjacent[j][d]
                if j not in dots:
                    return False
                amount = 1 + marks.index(token)
                dots[i] -= amount
                dots[j] -= amount
                graph[i].add(j)
                graph[j].add(i)
        if not dots or any(dots.values()):
            return False
        seen = set()
        stack = [next(iter(dots))]
        while stack:
            i = stack.pop()
            if i not in seen:
                seen.add(i)
                stack.extend(graph[i])
        return len(seen) == len(dots)
    if key == "Zip":
        return all(a in adjacent[b] for a, b in itertools.pairwise(cells))
    if key == "Tango":
        for line in [cells[i * w : i * w + w] for i in range(h)] + [cells[i::w] for i in range(w)]:
            s = line.lower()
            if s.count("c") != w // 2 or "ccc" in s or "ooo" in s:
                return False
    if key == "Queens":
        # Every colour district must contain at least two cells.
        sizes = Counter(cells)
        return len(sizes) == w and all(size >= 2 for size in sizes.values())
    if key == "Kami":
        board = cells.copy()
        for start, tint in rest[0]:
            old = board[start]
            if old == tint + 1:
                return False
            queue = [start]
            for i in queue:
                if board[i] == old:
                    board[i] = tint + 1
                    queue.extend(j for j in adjacent[i] if j >= 0 and board[j] == old)
        return len(set(board)) == 1
    return True
