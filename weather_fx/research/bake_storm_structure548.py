"""Build a periodic material-coordinate texture for the S548 storm generator.

R is a rolled condensation surface, G a moist rising-parcel mask, B a fine
entrainment field and A broad shear. Every channel is linear data.
"""
from pathlib import Path
import argparse
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

SIZE = 128


def build():
    rng = np.random.default_rng(54851)
    z, x = np.indices((SIZE, SIZE), dtype=float)
    def noise(radius):
        values = gaussian_filter(rng.normal(size=x.shape), radius, mode="wrap")
        return values / values.std()

    def sample(values, x, z):
        return map_coordinates(values, [z, x], order=1, mode="grid-wrap")
    # Warped, broken rolls with unequal spacings. Two rotations of this map
    # are sampled at incommensurate physical wavelengths by the renderer.
    broad, meso, small = noise(13), noise(5.7), noise(2.5)
    phase = (x * 3 + z) * (2 * np.pi / SIZE) + 2.8*broad + .6*meso
    roll = .42*np.sin(phase) + .18*np.sin(phase*2+.8*meso) + .14*meso + .09*small
    # Localized buoyant parcels with overlapping shoulders and thinner
    # interstitial dry regions. Toroidal coordinates avoid edge discontinuity.
    dx = 3.8*noise(8); dz = 4.7*noise(12)
    parcel = np.zeros_like(x)
    for row in range(9):
        for col in range(9):
            cx = (col+rng.uniform(.10,.90))*SIZE/9
            cz = (row+rng.uniform(.10,.90))*SIZE/9
            px = (x + dx - cx + SIZE/2) % SIZE - SIZE/2
            pz = (z + dz - cz + SIZE/2) % SIZE - SIZE/2
            radius = rng.uniform(5.6,10.5)
            ell = (px/radius)**2+(pz/(radius*rng.uniform(.65,1.2)))**2
            parcel = np.maximum(parcel,rng.uniform(.6,1)*np.exp(-1.15*ell))
    mix = .18*sample(small,x+dx,z+dz)+.24*noise(1.15)
    # Limit the steepest horizontal slopes, including at the periodic seam.
    channels = [gaussian_filter(.5+.76*roll,2.8,mode="wrap"),
                gaussian_filter(parcel,1.65,mode="wrap"),.5+mix,.5+.21*broad+.12*meso]
    return (np.clip(np.stack(channels,axis=-1),0,1)*255).round().astype('u1')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_bytes(build().tobytes())
