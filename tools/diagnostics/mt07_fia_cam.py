"""MT-07 valve timing from FIA homologation form 2023-06-XCAR-MT07, art. 325/326 (https://www.fia.com/sites/default/files/2023-06_homologation_form_mt07_update_01.12.2023_0.pdf).
The form gives cam lift under a 3 mm ball per cam degree. The engine has flat buckets, so the cam outline is rebuilt from the ball path and
the lift of a flat follower is taken from it, less the form's clearance. Prints the values used in assets/engines/yamaha_mt07.json."""
import numpy as np

BALL_R = 1.5
CAMS = { # base circle diameter, clearance, lift at -90..0 and 0..+90 cam degrees in 5 degree steps
    'intake': (28.0, 0.10, [7.66, 7.33, 6.50, 5.29, 4.15, 3.20, 2.39, 1.73, 1.22, .83, .55, .38, .27, .20, .13, .07, 0, 0, 0],
               [7.66, 7.40, 6.59, 5.42, 4.30, 3.29, 2.47, 1.81, 1.26, .86, .58, .39, .28, .21, .14, .07, .01, 0, 0]),
    'exhaust': (27.98, 0.24, [7.76, 7.56, 6.83, 5.67, 4.45, 3.48, 2.66, 1.98, 1.43, 1.01, .70, .50, .39, .31, .23, .16, .09, .01, 0],
                [7.76, 7.49, 6.78, 5.60, 4.44, 3.40, 2.58, 1.89, 1.36, .95, .66, .48, .37, .30, .22, .15, .07, .01, 0]),
}


def cubic(x, y, q):
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(x, y)(q)


for name, (base, clearance, minus, plus) in CAMS.items():
    deg = np.arange(-90, 91, 5.0)
    lift = np.array(minus[::-1] + plus[1:])
    th = np.arange(-180, 180, 0.1)
    ball = np.where(abs(th) <= 90, cubic(deg, lift, np.clip(th, -90, 90)), 0.0)
    r = base / 2 + BALL_R + ball
    a = np.radians(th)
    x, y = r * np.cos(a), r * np.sin(a)
    tx, ty = np.gradient(x), np.gradient(y)
    n = np.hypot(tx, ty)
    cx, cy = x - BALL_R * ty / n, y + BALL_R * tx / n # ball centre path moved inward by the ball radius: the cam outline
    phi = np.arange(-100, 100.01, 0.1)
    flat = np.array([np.max(cx * np.cos(p) + cy * np.sin(p)) for p in np.radians(phi)]) - base / 2
    valve = np.maximum(flat - clearance, 0)

    def crank(limit):
        k = np.where(valve > limit)[0]
        return 2 * (phi[k[-1]] - phi[k[0]]), phi[k[-1]] + phi[k[0]]
    print(name, 'valve lift %.2f mm' % valve.max(), {l: tuple(round(float(v), 1) for v in crank(l)) for l in (0.0, 0.05, 0.1, 1.0, 1.27)}, '(crank deg open above that lift, centre shift)')
    # which seat duration makes the simulator's lobe (Cylinder.lobe_lift: cosine between the 1.27 mm points, quintic seat ramps) follow the cam
    peak, dur = valve.max(), crank(1.27)[0]
    grid = np.arange(-160, 160.1, 1.0)
    real = np.interp(grid, 2 * phi, valve)
    half = dur / 2
    w = np.arccos(2 * 1.27 / peak - 1) / half
    for limit in (0.0, 0.05, 0.1):
        seat = crank(limit)[0]
        ramp = (seat - dur) / 2
        v, acc = peak / 2 * w * np.sin(w * half) * ramp, -peak / 2 * w * w * np.cos(w * half) * ramp ** 2
        t = np.clip((seat / 2 - abs(grid)) / ramp, 0, 1)
        q = t ** 3 * (10 * 1.27 - 4 * v + acc / 2 + t * (-15 * 1.27 + 7 * v - acc + t * (6 * 1.27 - 3 * v + acc / 2)))
        sim = np.where(abs(grid) < half, peak / 2 * (np.cos(w * grid) + 1), q)
        print('  seat at %.2f mm, %.0f deg: lift area %+.1f%%, rms %.3f mm, ramp only rms %.3f mm' % (limit, seat, 100 * (sim.sum() / real.sum() - 1),
              np.sqrt(np.mean((sim - real) ** 2)), np.sqrt(np.mean((sim - real)[abs(grid) > half] ** 2))))
