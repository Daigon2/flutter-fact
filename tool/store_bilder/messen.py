# Misst in den fertigen Bildern, ob ein Handy oder Tablet gestaucht ist (P100, E-822).
#
#   python tool/store_bilder/messen.py <Ordner>
#
# Sucht die Aufnahme im fertigen Bild wieder (SIFT) und rechnet aus der gefundenen
# Abbildung Breite und Höhe getrennt aus. Braucht zusätzlich opencv-python.
import sys
from pathlib import Path

import cv2
import numpy as np

HANDYS = {'02-karte': '01-karte', '03-geschichte': '02-geschichte', '04-raetsel': '04-raetsel', '04-tagesgeschichte': '06-tagesgeschichte', '05-reisebuch': '03-reisebuch'}
RAND, RAND_TABLET = 22, 34  # wie in szene.js, bei 1080 Breite


def lesen(pfad):
    return cv2.imdecode(np.fromfile(pfad, np.uint8), cv2.IMREAD_GRAYSCALE)


def messen(aufnahme, bild):
    sift = cv2.SIFT_create(8000)
    ka, da = sift.detectAndCompute(aufnahme, None)
    kb, db = sift.detectAndCompute(bild, None)
    paare = [m for m, n in cv2.BFMatcher().knnMatch(da, db, k=2) if m.distance < .7 * n.distance]
    a = np.float32([ka[m.queryIdx].pt for m in paare])
    b = np.float32([kb[m.trainIdx].pt for m in paare])
    m, treffer = cv2.estimateAffine2D(a, b, ransacReprojThreshold=2)
    return np.hypot(*m[:, 0]), np.hypot(*m[:, 1]), int(treffer.sum())


def main():
    out = Path(sys.argv[1])
    schlecht = 0
    for bild in sorted(out.glob('*/*/*/*.png')):
        if bild.stem not in HANDYS or bild.parts[-4] not in ('hell', 'dunkel'):
            continue
        tablet = bild.parts[-3].startswith('tablet')
        aufnahme = lesen(out / (f'quelle-{bild.parts[-3]}' if tablet else 'quelle') / bild.parent.name / f'{HANDYS[bild.stem]}.png')
        fertig = lesen(bild)
        sx, sy, n = messen(aufnahme, fertig)
        rand = (RAND_TABLET if tablet else RAND) * fertig.shape[1] / 1080
        h, b = aufnahme.shape
        breite, hoehe = b * sx + 2 * rand, h * sy + 2 * rand
        gut = abs(sy / sx - 1) < .005 and n >= 30
        schlecht += not gut
        print(f'{bild.relative_to(out).as_posix():44} Bildschirm 1:{h * sy / (b * sx):.3f}  Gerät {breite:.0f}x{hoehe:.0f} = 1:{hoehe / breite:.3f}  {n} Punkte{"" if gut else "  PRÜFEN"}')
    raise SystemExit(1 if schlecht else 0)


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main()
