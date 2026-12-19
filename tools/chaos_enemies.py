"""Editable 32px Fault/Shunt/Splice silhouettes. No gameplay or RNG inputs.

Legacy asset IDs stay stable for saves and encounter plans. Each disconnected
piece is solid enough to read in Monochrome; later eras add machined edges and
inset channels without filling the characteristic gaps.
"""
NAMES = {'drone': 'Fault', 'diver': 'Shunt', 'weaver': 'Splice'}


def color(era, x, y, grid):
    """Stable material bands; keep thin brackets bright in the richer palettes."""
    if era == 0:
        return 1
    if era == 1:
        return 2 if y % 7 == 0 else 1
    edge = any((x+dx, y+dy) not in grid for dx, dy in [(1,0),(-1,0),(0,1),(0,-1)])
    if edge:
        return [0, 0, 13, 15, 46, 46, 46][era]
    bevel = any((x+dx, y+dy) not in grid for dx, dy in [(2,0),(-2,0),(0,2),(0,-2)])
    if bevel:
        return [0, 0, 10, 13, 44, 44, 44][era]
    return [0, 0, 5, 18, 56, 56, 56][era]


def silhouette(name, era, frame):
    count = 6 if era >= 4 else 4 if era == 3 else 2
    last = count - 1
    grid = set()

    def plate(x, y, w, h):
        pixels = {(xx, yy) for yy in range(y, y+h) for xx in range(x, x+w)}
        if era >= 2:
            pixels.discard((x, y))
            pixels.discard((x+w-1, y+h-1))
        if era >= 3 and w >= 5 and h >= 5:
            pixels.difference_update((xx, y+2) for xx in range(x+2, x+w-2))
        if era >= 4 and h >= 7:
            pixels.difference_update((x+2, yy) for yy in range(y+4, y+h-1))
        grid.update(pixels)

    if name == 'drone':
        # Off-center broken block; a missing lower-left corner and a floating key.
        plate(9, 11, 11, 12)
        grid.difference_update((x, y) for y in range(19, 23) for x in range(9, 13))
        plate(7, 10, 5, 6)
        # Last pose seats the key alongside the body just before a real shot.
        x, y = (22, 15) if frame == last else (23, 7 + frame % 3)
        plate(x, y, 4, 6)
        if era >= 1: plate(15, 8, 4, 2)
        if era >= 2: plate(16, 24, 4, 2)
        if era >= 3: plate(6, 17, 2, 3)
        if era >= 4: plate(21, 23, 3, 3)
    elif name == 'diver':
        # Open bracket folds closed during the existing warning, extends on dive.
        warning = frame != 0 and frame != last
        top, bottom = (11, 18) if warning else (7, 21)
        if frame == last: top, bottom = 6, 22
        plate(8, top, 4, bottom-top+3)
        plate(12, top, 9, 3)
        plate(12, bottom, 7, 3)
        plate(22, 13 if frame != last else 16, 4, 6)
        if frame == last:
            plate(15, 24, 3, 3)
        if era >= 1: plate(14, top+4, 3, 2)
        if era >= 2: plate(6, top+3, 2, 5)
        if era >= 3: plate(20, bottom, 2, 4)
        if era >= 4: plate(13, bottom-3, 4, 2)
    else:
        # Three unequal tiles shear past one another; no wings, eyes or legs.
        shift = [0, 3, 1, -2, -3, -1][frame] if count > 2 else [0, 3][frame]
        plate(6, 11+shift, 6, 8)
        plate(14, 9, 5, 14)
        plate(21, 12-shift, 5, 8)
        if era >= 1: plate(15, 6, 3, 2)
        if era >= 2: plate(7, 20+shift, 4, 2)
        if era >= 3: plate(22, 9-shift, 3, 2)
        if era >= 4: plate(15, 24, 3, 2)
    return grid
