# Macht aus Aufnahmen vom Emulator leere Kartenbilder (E-822, E-866).
#
#   python tool/store_bilder/karten.py <Ordner>
#
# Der Ordner enthält roh-handy.png (1080x2340) und roh-tablet.png (1600x2560),
# beide vom selben Standort, dazu die drei Hilfsaufnahmen aus AUFNAHMEN. Heraus
# kommen handy.png, tablet-7.png und tablet-10.png. Die Karte ist eine native
# Ansicht, im Testlauf gibt es sie nicht. Aus der Aufnahme fallen deshalb
# Ballons und Bedienung heraus, die Figur bleibt stehen. Alles andere zeichnet
# `tool/store_capture.dart` neu darüber.
#
# So wird eine Lücke gefüllt, in dieser Reihenfolge:
#   1. mit echter Karte aus einer anderen Aufnahme. Der Boden ist eben, eine
#      Homografie bringt ihn an seinen Platz. Der Dunst hängt an der Bildhöhe
#      und wird am Rand der Lücke angeglichen.
#   2. Was keine Aufnahme zeigt, wird aus geraden Flächen nachgemalt (MALEN).
#   3. Der Rest folgt den Kanten von einem Rand der Lücke zum anderen.
#
# Alle Zahlen gelten für genau diese fünf Aufnahmen. Braucht opencv-python.
import sys
from pathlib import Path

import cv2
import numpy as np

# Rechtecke x0, y0, x1, y1. Ballons x, y, Radius, Fuß, 1 mit Haken. Alles in
# Pixeln der Aufnahme.
AUFNAHMEN = {
    'roh-handy': {
        'rechtecke': [(68, 44, 152, 86), (806, 44, 1012, 86),  # Uhr, Empfang
                      (20, 250, 420, 446), (846, 270, 1068, 656), (232, 472, 850, 662),  # Stadtname, Münzen, Umschalter
                      (700, 1920, 1080, 2140), (16, 2040, 516, 2116), (0, 2090, 1080, 2340)],  # Pille, Nachweis, Leiste
        'ballons': [(240, 172, 36, 300, 0), (588, 194, 36, 312, 0), (462, 1148, 54, 1326, 1), (370, 316, 40, 446, 0)],
        'figur': (440, 1240, 640, 1500),
    },
    'roh-tablet': {
        'rechtecke': [(50, 54, 116, 88), (1400, 52, 1558, 90),
                      (10, 232, 366, 392), (1412, 250, 1590, 412), (1466, 404, 1590, 544), (540, 400, 1062, 538),
                      (1302, 2216, 1600, 2376), (12, 2304, 458, 2368), (270, 2350, 1332, 2508), (568, 2512, 1032, 2544)],
        'ballons': [(526, 444, 34, 560, 0), (648, 587, 36, 698, 0), (85, 746, 37, 862, 1), (739, 1368, 44, 1504, 1),
                    (1300, 1482, 44, 1621, 1), (1519, 1614, 44, 1756, 1), (1266, 1766, 56, 1914, 0), (84, 2008, 48, 2164, 1)],
        'figur': (720, 1440, 880, 1630),
    },
    # Tablet hochkant, etwa 35 m weiter nördlich
    'hilfe-nord': {
        'rechtecke': [(50, 54, 116, 88), (1400, 52, 1558, 90), (10, 232, 366, 392), (1412, 250, 1590, 544),
                      (540, 400, 1062, 538), (0, 2200, 1600, 2560)],
        'ballons': [(543, 299, 36, 405, 0), (879, 328, 36, 425, 0), (675, 480, 30, 605, 0), (84, 688, 37, 795, 1),
                    (1385, 1634, 44, 1780, 1), (1590, 1800, 48, 1900, 0), (1357, 2000, 58, 2160, 0), (1503, 2147, 66, 2147, 0)],
        'figur': (720, 1430, 880, 1650),
    },
    # Tablet quer
    'hilfe-quer': {
        'rechtecke': [(185, 6, 268, 52), (2350, 6, 2525, 52), (10, 146, 366, 302), (2370, 156, 2560, 460),
                      (1020, 318, 1542, 452), (2470, 556, 2560, 770), (0, 1376, 2560, 1600), (2240, 1260, 2560, 1600), (0, 1330, 90, 1420)],
        'ballons': [(1177, 58, 36, 160, 0), (667, 200, 37, 302, 1), (331, 510, 42, 645, 1), (2114, 411, 42, 545, 1),
                    (1884, 1022, 46, 1180, 1), (2157, 1204, 48, 1365, 1), (2463, 1187, 68, 1187, 0)],
        'figur': (1190, 810, 1340, 1030),
    },
    # Handy, 1080x2400, weiter östlich am Alten Rathaus
    'hilfe-ost': {
        'rechtecke': [(60, 36, 160, 92), (800, 36, 1020, 92), (24, 262, 410, 426), (850, 270, 1064, 650),
                      (240, 476, 844, 644), (715, 1980, 1080, 2400), (0, 2085, 1080, 2400)],
        'ballons': [(186, 180, 36, 300, 0), (908, 648, 42, 810, 1), (343, 1198, 56, 1385, 1), (192, 1515, 76, 1735, 0),
                    (955, 1887, 82, 1887, 0), (596, 1310, 32, 1310, 0)],
        'figur': (480, 1270, 660, 1550),
    },
}

# Flächen, die auf dem Tablet keine Aufnahme zeigt: Lücke, dann je Fläche ein
# Punkt, von dem die Farbe kommt, und die Ecken.
MALEN = [
    ((600, 540, 700, 626), [  # Häuser an der Kreuzung hinter dem Ballon
        ((694, 562), [(590, 540), (700, 540), (700, 630), (590, 630)]),
        ((684, 576), [(664, 586), (690, 565), (690, 607), (660, 604)]),
        ((725, 604), [(668, 586), (690, 568), (690, 604), (663, 602)]),
        ((720, 575), [(672, 587), (692, 570), (692, 589)]),
        ((700, 594), [(669, 586), (692, 588), (692, 602), (668, 601)]),
        ((622, 624), [(619, 625), (647, 606), (684, 613), (684, 622), (640, 628)]),
        ((632, 623), [(627, 623), (648, 609), (684, 616), (684, 630), (640, 626)]),
        ((690, 617), [(652, 617), (658, 612), (684, 615), (684, 621)]),
        ((690, 623), [(652, 617), (684, 620), (684, 632), (652, 626)]),
        ((684, 554), [(612, 601), (657, 553), (668, 553), (668, 568), (612, 613)]),
        ((671, 566), [(612, 610), (668, 565), (668, 570), (612, 615)]),
        ((606, 575), [(600, 545), (657, 553), (605, 602), (600, 606)]),
        ((607, 606), [(657, 553), (657, 565), (605, 614), (605, 601)]),
    ]),
    ((1268, 1470, 1304, 1522), [  # Hof im Rathaus
        ((1280, 1526), [(1260, 1460), (1310, 1460), (1310, 1530), (1260, 1530)]),
        ((1320, 1490), [(1291, 1478), (1306, 1480), (1306, 1498), (1297, 1497)]),
    ]),
    ((1205, 1765, 1290, 1822), [  # Dachkante vor dem Alten Peter
        ((1300, 1790), [(1200, 1760), (1300, 1760), (1300, 1830), (1200, 1830)]),
        ((1300, 1815), [(1195, 1802), (1243, 1808), (1243, 1824), (1195, 1818)]),
        ((1300, 1815), [(1241, 1801), (1300, 1806), (1300, 1823), (1243, 1818)]),
    ]),
    ((732, 1408, 747, 1492), [  # Bordstein neben der Figur
        ((760, 1440), [(725, 1400), (755, 1400), (755, 1500), (725, 1500)]),
        ((727, 1413), [(725, 1400), (739, 1400), (732, 1422), (725, 1422)]),
        ((724, 1474), [(725, 1471), (741, 1474), (741, 1477), (725, 1475)]),
    ]),
    ((78, 2056, 92, 2152), [  # Brunnen am Rindermarkt
        ((70, 2065), [(70, 2050), (100, 2050), (100, 2160), (70, 2160)]),
        ((70, 2084), [(78, 2081), (92, 2084), (92, 2142), (88, 2142), (78, 2131)]),
        ((70, 2105), [(78, 2088), (92, 2091), (92, 2134), (78, 2124)]),
    ]),
    ((50, 2150, 120, 2180), [
        ((30, 2145), [(40, 2140), (130, 2140), (130, 2190), (40, 2190)]),
        ((30, 2168), [(45, 2164), (84, 2160), (62, 2171), (45, 2172)]),
        ((130, 2168), [(123, 2163), (100, 2178), (72, 2182), (114, 2167)]),
    ]),
    ((30, 1968, 146, 2058), [  # Weg und Grünstreifen am Rindermarkt
        ((20, 1980), [(30, 1960), (150, 1960), (150, 2065), (30, 2065)]),
        ((150, 1990), [(74, 1969), (100, 1970), (142, 1987), (142, 1993)]),
        ((130, 1968), [(125, 1970), (142, 1970), (142, 1979)]),
        ((20, 1998), [(30, 1999), (133, 2031), (133, 2060), (100, 2055), (55, 2049), (30, 2047)]),
        ((20, 2025), [(30, 2005), (125, 2037), (111, 2052), (50, 2043), (30, 2040)]),
    ]),
    ((12, 2304, 458, 2368), [  # Hinterhöfe unter dem alten Nachweis
        ((60, 2380), [(0, 2300), (470, 2300), (470, 2380), (0, 2380)]),
        ((205, 2380), [(37, 2302), (130, 2370), (230, 2370), (281, 2302)]),
        ((230, 2292), [(134, 2302), (145, 2318), (163, 2322), (228, 2302)]),
        ((420, 2290), [(346, 2302), (475, 2302), (457, 2370), (312, 2370)]),
        ((340, 2298), [(336, 2302), (347, 2302), (318, 2370), (307, 2370)]),
        ((370, 2298), [(361, 2302), (374, 2302), (342, 2370), (329, 2370)]),
    ]),
    ((1302, 2216, 1600, 2376), [  # Häuserkante unter der alten Pille
        ((1287, 2345), [(1290, 2200), (1610, 2200), (1610, 2390), (1290, 2390)]),
        ((1290, 2240), [(1290, 2200), (1500, 2200), (1300, 2279), (1290, 2284)]),
        ((1290, 2289), [(1300, 2279), (1498, 2201), (1498, 2212), (1300, 2290)]),
        ((1290, 2302), [(1300, 2289), (1498, 2210), (1498, 2219), (1300, 2298)]),
        ((1290, 2310), [(1300, 2297), (1498, 2217), (1530, 2214), (1525, 2221), (1300, 2309)]),
        ((1352, 2392), [(1396, 2380), (1447, 2322), (1524, 2380)]),
        ((1490, 2385), [(1412, 2380), (1447, 2333), (1502, 2380)]),
    ]),
]

# Wohin die Kanten im Rest laufen: Bereich, Richtung. Der erste Treffer zählt.
# Neben der Figur geht es senkrecht, sonst liefe die Farbe ihrer Haare hinein.
RICHTUNGEN = [
    ((680, 1340, 800, 1408), (-30, 55)),  # Hauswand neben der Figur
    ((680, 1490, 800, 1520), (0, 1)),
    ((620, 678, 680, 712), (100, -58)),
    ((1490, 1605, 1570, 1690), (100, 24)),
    ((0, 0, 1600, 2560), (100, 13)),
]
RICHTUNGEN_HANDY = [((420, 1300, 500, 1345), (0, 1)), ((0, 0, 1080, 2340), (100, 13))]


def lesen(pfad):
    if not pfad.exists():
        raise SystemExit(f'Es fehlt {pfad}')
    return cv2.imdecode(np.fromfile(pfad, np.uint8), cv2.IMREAD_COLOR)


def schreiben(pfad, bild):
    cv2.imencode('.png', bild)[1].tofile(pfad)
    print(pfad, f'{bild.shape[1]}x{bild.shape[0]}')


class Aufnahme:
    def __init__(self, ordner, name):
        flecken = AUFNAHMEN[name]
        self.bild = lesen(ordner / f'{name}.png')
        self.luecke = np.zeros(self.bild.shape[:2], np.uint8)
        for x0, y0, x1, y1 in flecken['rechtecke']:
            self.luecke[y0:y1, x0:x1] = 255
        for x, y, r, fuss, haken in flecken['ballons']:
            cv2.circle(self.luecke, (x, y), r, 255, -1)
            if haken:
                cv2.circle(self.luecke, (x + round(r * .58), y - round(r * .58)), round(r * .6), 255, -1)
            if fuss > y:
                self.luecke[y:fuss, x - 6:x + 7] = 255
                cv2.ellipse(self.luecke, (x, fuss), (round(r * .6), round(r * .25)), 0, 0, 360, 255, -1)
        x0, y0, x1, y1 = flecken['figur']
        self.figur = np.zeros_like(self.luecke)
        self.figur[y0:y1, x0:x1] = 255
        frei = 255 - cv2.dilate(self.luecke | self.figur, np.ones((9, 9)))
        self.punkte, self.merkmale = cv2.SIFT_create(30000, contrastThreshold=.01).detectAndCompute(self.bild, frei)


def angeglichen(bild, quelle, bekannt):
    """[quelle] in Farbe und Dunst wie [bild], gemessen an den Pixeln [bekannt]."""
    zeile = (np.mgrid[:bild.shape[0], :bild.shape[1]][0] - bild.shape[0] / 2) / 100
    aus, sicher = quelle.copy(), bekannt
    for _ in range(3):
        fehler = np.zeros(bekannt.shape)
        for k in range(3):
            q = quelle[..., k]
            werte = np.stack([q, q * zeile, np.ones_like(q), zeile], -1)
            a, ziel = werte[sicher], (bild[..., k] - q)[sicher]
            m = a.T @ a / len(a) + np.diag([10, 100, 0, .5])
            aus[..., k] = q + werte @ np.linalg.solve(m, a.T @ ziel / len(a))
            fehler = np.maximum(fehler, abs(aus[..., k] - bild[..., k]))
        sicher = bekannt & (fehler < max(6, np.percentile(fehler[bekannt], 70)))
    weich = lambda t: cv2.GaussianBlur(t, (0, 0), 25)
    rest = weich(np.where(sicher[..., None], bild - aus, 0))
    return np.clip(aus + rest / np.maximum(weich(sicher.astype(np.float64)), .02)[..., None], 0, 255)


def aus_aufnahme(ziel, bild, luecke, quelle, zu):
    """Füllt [luecke], soweit [quelle] dort außerhalb von [zu] echte Karte zeigt."""
    paare = [a for a, b in cv2.BFMatcher().knnMatch(quelle.merkmale, ziel.merkmale, k=2) if a.distance < .75 * b.distance]
    von = np.float32([quelle.punkte[p.queryIdx].pt for p in paare])
    nach = np.float32([ziel.punkte[p.trainIdx].pt for p in paare])
    alle, treffer = cv2.findHomography(von, nach, cv2.USAC_MAGSAC, 8)
    gut = treffer.ravel() > 0
    von, nach = von[gut], nach[gut]
    h, b = luecke.shape
    anzahl, nummer, kasten, _ = cv2.connectedComponentsWithStats(luecke)
    for j in range(1, anzahl):
        x, y, w, t = kasten[j][:4]
        # Dächer liegen höher als der Boden, deshalb zählt zuerst, was nahe ist.
        abbildung = alle
        nah = (abs(nach[:, 0] - x - w / 2) < w / 2 + 150) & (abs(nach[:, 1] - y - t / 2) < t / 2 + 150)
        if nah.sum() >= 14:
            hier, passt = cv2.findHomography(von[nah], nach[nah], cv2.RANSAC, 2.5)
            if hier is not None and passt.sum() >= 12:
                abbildung = hier
        s = np.s_[max(0, y - 70):y + t + 70, max(0, x - 70):x + w + 70]
        da = (cv2.warpPerspective(255 - cv2.dilate(zu, np.ones((7, 7))), abbildung, (b, h), flags=cv2.INTER_NEAREST) > 0)[s]
        neu = (nummer[s] == j) & da
        bekannt = da & (cv2.dilate(ziel.luecke | ziel.figur, np.ones((5, 5)))[s] == 0)
        if bekannt.sum() < 400 or not neu.any():
            continue
        gebogen = cv2.warpPerspective(quelle.bild, abbildung, (b, h), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)[s]
        fertig = angeglichen(bild[s].astype(np.float64), gebogen.astype(np.float64), bekannt)
        bild[s][neu] = fertig[neu]
        luecke[s][neu] = 0


def malen(bild, luecke):
    for (x0, y0, x1, y1), flaechen in MALEN:
        stueck = cv2.resize(bild[y0:y1, x0:x1], None, fx=4, fy=4, interpolation=cv2.INTER_NEAREST)
        for (fx, fy), ecken in flaechen:
            farbe = np.median(bild[fy - 1:fy + 2, fx - 1:fx + 2].reshape(-1, 3), 0)
            cv2.fillPoly(stueck, [np.int32([((x - x0) * 4, (y - y0) * 4) for x, y in ecken])], farbe.tolist())
        neu = luecke[y0:y1, x0:x1] > 0
        bild[y0:y1, x0:x1][neu] = cv2.resize(stueck, (x1 - x0, y1 - y0), interpolation=cv2.INTER_AREA)[neu]
        luecke[y0:y1, x0:x1] = 0


def entlang(bild, luecke, richtungen):
    """Zieht die Farben entlang der Kanten von einem Rand der Lücke zum anderen."""
    h, b = luecke.shape
    for (x0, y0, x1, y1), (dx, dy) in richtungen:
        hier, alt = luecke.copy(), bild.copy()
        lang = np.hypot(dx, dy)
        dx, dy = dx / lang, dy / lang
        for y, x in zip(*np.nonzero(hier[y0:y1, x0:x1])):
            enden = []
            for z in (-1, 1):
                for weit in range(1, 1200):
                    px, py = round(x0 + x + z * weit * dx), round(y0 + y + z * weit * dy)
                    if not (0 <= px < b and 0 <= py < h):
                        break
                    if not hier[py, px]:
                        enden.append((weit, alt[py, px].astype(np.float64)))
                        break
            if len(enden) == 2:
                (a, fa), (c, fc) = enden
                bild[y0 + y, x0 + x] = (fa * c + fc * a) / (a + c)
            elif enden:
                bild[y0 + y, x0 + x] = enden[0][1]
            if enden:
                luecke[y0 + y, x0 + x] = 0


def main():
    ordner = Path(sys.argv[1])
    alle = {name: Aufnahme(ordner, name) for name in AUFNAHMEN}
    handy, tablet = alle['roh-handy'], alle['roh-tablet']
    hilfen = [alle['hilfe-nord'], alle['hilfe-quer'], alle['hilfe-ost']]

    # Was unter der alten Leiste liegt, verschwindet hinter der neuen.
    leiste = np.s_[2350:2508, 270:1332]
    bild, luecke = tablet.bild.copy(), tablet.luecke.copy()
    for quelle in [handy, *hilfen]:
        aus_aufnahme(tablet, bild, luecke, quelle, quelle.luecke | quelle.figur)
    malen(bild, luecke)
    unten = np.zeros_like(luecke)
    unten[leiste] = luecke[leiste]
    luecke[leiste] = 0
    entlang(bild, luecke, RICHTUNGEN)
    bild = cv2.inpaint(bild, unten, 5, cv2.INPAINT_TELEA)

    # Das Handy zeigt denselben Boden und nimmt ihn vom fertigen Tablet.
    tablet.bild = bild
    klein, luecke = handy.bild.copy(), handy.luecke.copy()
    aus_aufnahme(handy, klein, luecke, tablet, tablet.figur | unten)
    entlang(klein, luecke, RICHTUNGEN_HANDY)
    schreiben(ordner / 'handy.png', klein)

    # Im Testlauf sitzt die Leiste 16 Pixel tiefer als am Emulator, die Karte
    # rückt mit. Der Versatz steht auch in szene.js.
    schreiben(ordner / 'tablet-10.png', cv2.copyMakeBorder(bild[:-16], 16, 0, 0, 0, cv2.BORDER_REFLECT))
    # Dieselbe Karte auf 600 statt 800 Punkten Breite: gleicher Maßstab, kleinerer
    # Ausschnitt. Die Figur steht darin so weit unten wie auf dem großen.
    schreiben(ordner / 'tablet-7.png', bild[402:2322, 200:1400])


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main()
