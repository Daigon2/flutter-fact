# Macht aus zwei Aufnahmen vom Emulator leere Kartenbilder (E-822).
#
#   python tool/store_bilder/karten.py <Ordner>
#
# Der Ordner enthält roh-handy.png (1080x2340) und roh-tablet.png (1600x2560),
# heraus kommen handy.png, tablet-7.png und tablet-10.png. Die Karte ist eine
# native Ansicht, im Testlauf gibt es sie nicht. Aus der Aufnahme fallen deshalb
# alte Ballons und alte Bedienung heraus, die Figur bleibt stehen. Alles andere
# zeichnet `tool/store_capture.dart` neu darüber.
#
# Die Flecken gelten für genau diese beiden Aufnahmen. Braucht opencv-python.
import sys
from pathlib import Path

import cv2
import numpy as np

# Rechtecke x0, y0, x1, y1 und Kreise x, y, r, in Pixeln der Aufnahme.
HANDY = {
    'rechtecke': [
        (30, 228, 400, 382), (862, 244, 1050, 610),  # Stadtname, Münzen, Stufe, Kompass
        (728, 1790, 1062, 1962), (24, 2058, 908, 2118), (22, 2114, 1062, 2300),  # Pille, Nachweis, Leiste
        (518, 160, 532, 296), (598, 400, 614, 556), (1064, 290, 1080, 432),  # Stiele
        (716, 628, 738, 940), (48, 880, 66, 1062),
    ],
    'kreise': [(525, 154, 35), (606, 388, 38), (1074, 274, 40), (57, 853, 82), (1042, 2302, 30)],
}
TABLET = {
    'rechtecke': [
        (30, 40, 178, 98), (1440, 44, 1576, 96),  # Leiste von Android
        (14, 214, 236, 308), (1468, 222, 1590, 436), (1392, 2186, 1596, 2364), (10, 2380, 530, 2416),
        (474, 90, 488, 204), (864, 120, 879, 236), (624, 300, 640, 416),
        (744, 1520, 760, 1660), (722, 1650, 784, 1680), (984, 1662, 1250, 1742), (1104, 1730, 1130, 1840),
        (1086, 1820, 1150, 1852), (1474, 1700, 1492, 1850), (1456, 1842, 1512, 1872),
    ],
    'kreise': [
        (481, 64, 36), (871, 98, 36), (631, 276, 40), (752, 1490, 64), (784, 1457, 30),
        (1117, 1626, 80), (1483, 1676, 58), (1516, 1643, 30),
    ],
}


def lesen(pfad):
    bild = cv2.imdecode(np.fromfile(pfad, np.uint8), cv2.IMREAD_COLOR)
    if bild is None:
        raise SystemExit(f'Es fehlt {pfad}')
    return bild


def schreiben(pfad, bild):
    cv2.imencode('.png', bild)[1].tofile(pfad)
    print(pfad, f'{bild.shape[1]}x{bild.shape[0]}')


def leeren(bild, flecken):
    maske = np.zeros(bild.shape[:2], np.uint8)
    for x0, y0, x1, y1 in flecken['rechtecke']:
        maske[y0:y1, x0:x1] = 255
    for x, y, r in flecken['kreise']:
        cv2.circle(maske, (x, y), r, 255, -1)
    return cv2.inpaint(bild, maske, 5, cv2.INPAINT_TELEA)


def main():
    ordner = Path(sys.argv[1])
    schreiben(ordner / 'handy.png', leeren(lesen(ordner / 'roh-handy.png'), HANDY))
    tablet = leeren(lesen(ordner / 'roh-tablet.png'), TABLET)
    # Unten endet das Bild über der alten Leiste, die Maße stehen auch in szene.js.
    schreiben(ordner / 'tablet-10.png', cv2.resize(tablet[0:2400, 50:1550], (1600, 2560), interpolation=cv2.INTER_CUBIC))
    # Dieselbe Karte auf 600 statt 800 Punkten Breite: gleicher Maßstab, kleinerer Ausschnitt.
    schreiben(ordner / 'tablet-7.png', tablet[480:2400, 200:1400])


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main()
