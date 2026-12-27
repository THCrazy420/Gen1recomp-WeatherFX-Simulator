"""Bake a connected buoyant trunk, overlapping thermals and cauliflower heads."""
import argparse
from pathlib import Path

import numpy as np
from scipy.ndimage import map_coordinates

SIZE = 80


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bake():
    rng = np.random.default_rng(549612)
    q = (np.arange(SIZE) + .5) / SIZE
    h, y, x = np.meshgrid(q, 2*q-1, 2*q-1, indexing='ij')

    def noise(scale):
        side = SIZE//scale + 7
        grid = rng.normal(0, 1, (side, side, side))
        coords = [2+h*SIZE/scale, 2+(y+1)*SIZE/(2*scale), 2+(x+1)*SIZE/(2*scale)]
        return map_coordinates(grid, coords, order=3)

    large, mids, fine = noise(15), noise(6), noise(3)
    cross = noise(12)
    X = x + .055*large + .037*mids + .011*fine
    Y = y + .050*cross + .034*mids - .015*fine
    H = h + .017*large + .012*mids + .004*fine
    water = np.zeros_like(h)

    def thermal(cx, cy, cz, wx, wy, wz, moisture):
        """Each rising bubble has a dense interior and an irregular mixing edge."""
        dist = ((X-cx)/wx)**2 + ((Y-cy)/wy)**2 + ((H-cz)/wz)**2
        edge = 1-smooth(.44, 1.12, dist + .10*mids + .035*fine)
        fog = .82 + .13*large + .15*mids + .060*fine
        np.maximum(water, edge*moisture*np.clip(fog, .28, 1.10), out=water)

    # A broad common pedestal rooted in the lower shield narrows into thermal
    # groups whose domes finish at materially different heights and positions.
    thermal(0, 0, .195, .83, .68, .34, .88)
    thermal(.04, -.01, .36, .71, .59, .30, .83)
    heads = [(-.19, -.04, .96, .39), (.33, .14, .86, .35),
             (-.40, .27, .74, .33), (.13, -.37, .79, .35),
             (.49, -.26, .62, .30), (-.46, -.36, .61, .33),
             (.03, .42, .58, .32)]
    for i, (cx, cy, top, width) in enumerate(heads):
        # Lobes climb out of their predecessors, giving the upper flanks shelves
        # and clear-air pockets instead of projecting one ellipsoid at every height.
        for j, fraction in enumerate((.38, .57, .74, .88)):
            turn = i*2.4 + j*1.63
            tx = cx*(.35+.72*fraction) + .060*np.cos(turn)
            ty = cy*(.35+.72*fraction) + .052*np.sin(turn)
            radius = width*(1.28-.40*fraction)
            thermal(tx, ty, top*fraction, radius, radius*.88, top*(.19 if j<3 else .12), .93)
        # Smaller lateral curls break the leading rim of each head at visible scale.
        for j in range(5):
            a = 2*np.pi*j/5 + i*.91
            tx = cx + width*.61*np.cos(a)
            ty = cy + width*.56*np.sin(a)
            hz = top*(.76 + .095*np.sin(a*2+i))
            thermal(tx, ty, hz, width*.51, width*.53, top*.105, .81)
    edge = np.minimum.reduce([1-np.abs(x), 1-np.abs(y), 2*h, 2*(1-h)])
    water = np.clip(water, 0, 1)*smooth(.02, .115, edge)
    return np.rint(255*water).astype('u1')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('out', type=Path)
    dest = parser.parse_args().out
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(bake().tobytes())
