"""Erzeugt App-Symbole und Startbild-Marke aus dem Vektor-Logo der PWA (P34).

Aufruf aus dem Projektwurzelverzeichnis:

    python tool/generate_launcher_icon.py

Braucht nur Pillow und die Standardbibliothek. Das Skript ist kein Teil eines
Builds: es läuft von Hand, wenn sich die Marke ändert, und schreibt seine
Ergebnisse ins Repository.

## Die Quelle

`tool/brand/fact_icon.svg` ist eine unveränderte Kopie von
`02_Frontend/app/icon.svg` aus dem Lese-Repo, Stand `3744b99` (23.10.2026,
„FACT-„!“ statt altem F-Pin überall“), md5 `fd8f95ae3db4cdea85713f8dd0433553`.
Die PWA erzeugt diese Datei und alle ihre PNG-Symbole mit
`02_Frontend/build/make_brand_images.py`. Genommen wird von dort:

- **das „!“ als Pfad** aus der SVG, also Nunito Black als Umriss. Damit hängt
  hier nichts an einer Schrift, und die Flutter-Fassung der Startbild-Marke
  (`lib/app/launch/fact_glyph.dart`) zeichnet exakt denselben Pfad. Ein Test
  dort vergleicht beide Zeichenketten.
- **der Eckradius** aus `rx` der SVG, 152 von 512, also 19 von 64 wie in
  `make_brand_images.py`.
- **die Farben** aus den beiden `stop`-Angaben, `#FF6B3D` nach `#E8380D`.
- **die Glyphgröße** aus `make_brand_images.py`: Schriftgröße gleich der
  halben Kachel (`bang=0.5`), beim randlosen Android-Symbol 0,42 der sichtbaren
  Fläche (`icon-maskable-512.png`). Das Zeichen sitzt ein Vierundsechzigstel
  über der Mitte, wie dort (`n / 2 - n / 64`) und wie in der SVG
  (`ty = 256 - 8`).

**Der Verlauf ist der CSS-Verlauf mit 145 Grad**, wie in den PNG-Symbolen der
PWA (`gradient()` in `make_brand_images.py`) und in `FactWordmark`. Die
`linearGradient`-Endpunkte der SVG (`0.21 0.09` nach `0.79 0.91`) sind eine
Näherung mit kürzerer Verlaufslänge; sie stehen in der PWA nur im Favicon.

## Was entsteht

Android (`android/app/src/main/res/`):

- `mipmap-*/ic_launcher.png`: die Kachel mit runden Ecken, für Android 7 und
  älter (`icon-512.png` der PWA).
- `drawable-*/ic_launcher_background.png` und `ic_launcher_foreground.png`:
  die beiden Ebenen des adaptiven Symbols ab Android 8. Sichtbar sind die
  inneren 72 von 108 dp; Verlauf und Glyph sind auf genau diese Fläche
  bemessen, wie `icon-maskable-512.png` auf seine volle Fläche.
- `drawable-*/launch_mark.png`: die Marke des Startbildschirms.

iOS (`ios/Runner/Assets.xcassets/`):

- `AppIcon.appiconset/*`: randlos und ohne Alphakanal, iOS rundet selbst ab
  (`apple-touch-icon.png` der PWA). Das 1024er-Symbol für den App Store darf
  keinen Alphakanal haben.
- `LaunchImage.imageset/*`: dieselbe Marke wie auf Android.

## Die Startbild-Marke

Kachel 64 mal 64 Punkte mit Schlagschatten `0 4px 0 #A82508`, genau die
Kachel aus `draw_mark()` in `make_brand_images.py`. Die Leinwand ist 64 breit
und 72 hoch, die Kachel steht von 4 bis 68: so liegt die **Mitte der Kachel**
in der Mitte des Bildes, und beide Plattformen zentrieren das Bild. Flutter
zentriert in `LaunchVeil` dieselbe Kachel, dadurch steht sie beim Übergang
vom System zum ersten Flutter-Bild auf demselben Punkt.

Ohne Schriftzug „FACT“ und ohne Lade-Kringel, anders als die Startbilder der
PWA. Der Kringel gehört zum Babel-Lauf im Browser. Der Schriftzug fehlt, weil
Android ab Version 12 nur ein Symbol in einem Kreis zeigt und alle drei
Startwege (iOS, Android bis 11, Android ab 12) dasselbe Bild zeigen müssen,
sonst springt die Marke beim Übergang zu Flutter. Offen als J11 in
`docs/rebuild/fragen.md`.
"""

import math
import os
import re
import sys

from PIL import Image, ImageDraw

SVG = os.path.join("tool", "brand", "fact_icon.svg")
RES = os.path.join("android", "app", "src", "main", "res")
IOS = os.path.join("ios", "Runner", "Assets.xcassets")

# Überabtastung für glatte Kanten. Vierfach wie `app_icon()` der PWA.
SS = 4

# Schlagschatten der Startbild-Marke, `0 4px 0 #A82508`.
SCHATTEN = (0xA8, 0x25, 0x08)
SCHATTEN_VERSATZ = 4

VERLAUF_WINKEL = 145

# Android-Dichten: Faktor gegenüber mdpi.
DICHTEN = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

# iOS: Dateiname zu Kantenlänge in Pixeln, wie im vorhandenen Contents.json.
IOS_SYMBOLE = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}

# Startbild-Marke in Punkten (siehe Kopfkommentar).
MARKE_KACHEL = 64
MARKE_BREITE = 64
MARKE_HOEHE = 72


class Logo:
    """Was aus der SVG gelesen wird: Farben, Eckradius, Glyph-Umriss."""

    def __init__(self, svg_text: str):
        stops = re.findall(r'stop-color="#([0-9A-Fa-f]{6})"', svg_text)
        if len(stops) != 2:
            raise ValueError("Erwartet genau zwei Farbstopps in der SVG.")
        self.farbe_von = _hex(stops[0])
        self.farbe_bis = _hex(stops[1])

        rx = re.search(r'<rect[^>]*\brx="([\d.]+)"', svg_text)
        self.radius_anteil = float(rx.group(1)) / 512

        pfad = re.search(
            r'<path[^>]*transform="translate\(([-\d.]+) ([-\d.]+)\) '
            r'scale\(([-\d.]+) ([-\d.]+)\)"[^>]*\bd="([^"]+)"',
            svg_text,
        )
        if pfad is None:
            raise ValueError("Kein Glyph-Pfad mit translate/scale gefunden.")
        tx, ty, sx, sy = (float(pfad.group(i)) for i in range(1, 5))
        # Umrisse im 512er-Raum der SVG.
        self.umrisse = [
            [(tx + sx * x, ty + sy * y) for x, y in umriss]
            for umriss in _pfad_umrisse(pfad.group(5))
        ]
        xs = [x for u in self.umrisse for x, _ in u]
        ys = [y for u in self.umrisse for _, y in u]
        self.tinte_mitte = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)

    def glyph(self, maske: Image.Image, mitte, kachel: float, bang: float):
        """Zeichnet das „!“ weiß in [maske].

        [kachel] ist die Kantenlänge der Fläche, auf die sich [bang] bezieht,
        [mitte] deren Mittelpunkt, beides in Pixeln der Maske. Wie in der PWA
        sitzt die Tinte ein Vierundsechzigstel der Kachel über der Mitte.
        """
        faktor = kachel / 512 * (bang / 0.5)
        cx, cy = self.tinte_mitte
        ziel_x, ziel_y = mitte[0], mitte[1] - kachel / 64
        d = ImageDraw.Draw(maske)
        for umriss in self.umrisse:
            d.polygon(
                [
                    (ziel_x + (x - cx) * faktor, ziel_y + (y - cy) * faktor)
                    for x, y in umriss
                ],
                fill=255,
            )


def _hex(wert: str):
    return tuple(int(wert[i : i + 2], 16) for i in (0, 2, 4))


def _pfad_umrisse(d: str):
    """Zerlegt einen SVG-Pfad aus M, L, Q, C und Z in Polygonzüge.

    Kurven werden in kurze Strecken aufgelöst. Andere Befehle kommen im Logo
    nicht vor; tauchen sie auf, bricht das Skript ab, statt falsch zu zeichnen.
    """
    teile = re.findall(r"[A-Za-z]|-?\d*\.?\d+(?:[eE][-+]?\d+)?", d)
    umrisse, umriss = [], []
    i, befehl, stift = 0, None, (0.0, 0.0)

    def zahlen(n):
        nonlocal i
        werte = [float(teile[i + k]) for k in range(n)]
        i += n
        return werte

    while i < len(teile):
        if teile[i].isalpha():
            befehl = teile[i]
            i += 1
            if befehl in "Zz":
                if umriss:
                    umrisse.append(umriss)
                umriss = []
                continue
        if befehl == "M":
            if umriss:
                umrisse.append(umriss)
            stift = tuple(zahlen(2))
            umriss = [stift]
            befehl = "L"
        elif befehl == "L":
            stift = tuple(zahlen(2))
            umriss.append(stift)
        elif befehl == "Q":
            x1, y1, x, y = zahlen(4)
            x0, y0 = stift
            for k in range(1, 17):
                t = k / 16
                u = 1 - t
                umriss.append(
                    (
                        u * u * x0 + 2 * u * t * x1 + t * t * x,
                        u * u * y0 + 2 * u * t * y1 + t * t * y,
                    )
                )
            stift = (x, y)
        elif befehl == "C":
            x1, y1, x2, y2, x, y = zahlen(6)
            x0, y0 = stift
            for k in range(1, 25):
                t = k / 24
                u = 1 - t
                umriss.append(
                    (
                        u**3 * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t**3 * x,
                        u**3 * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t**3 * y,
                    )
                )
            stift = (x, y)
        else:
            raise ValueError(f"Pfadbefehl {befehl!r} wird nicht unterstützt.")
    if umriss:
        umrisse.append(umriss)
    return umrisse


def verlauf(logo: Logo, breite: int, hoehe: int, kachel_links, kachel_oben, kachel):
    """CSS-Verlauf `linear-gradient(145deg, …)` über die Kachel.

    Bemessen auf die Kachel und außerhalb davon festgehalten. So zeigt die
    sichtbare Fläche des adaptiven Symbols denselben Verlauf wie die Kachel.
    """
    a = math.radians(VERLAUF_WINKEL)
    dx, dy = math.sin(a), -math.cos(a)
    laenge = (abs(dx) + abs(dy)) * kachel
    mx, my = kachel_links + kachel / 2, kachel_oben + kachel / 2
    bild = Image.new("RGB", (breite, hoehe))
    px = bild.load()
    for y in range(hoehe):
        for x in range(breite):
            t = ((x + 0.5 - mx) * dx + (y + 0.5 - my) * dy) / laenge + 0.5
            t = min(1.0, max(0.0, t))
            px[x, y] = tuple(
                round(logo.farbe_von[i] + (logo.farbe_bis[i] - logo.farbe_von[i]) * t)
                for i in range(3)
            )
    return bild


def _verkleinern(maske: Image.Image, groesse) -> Image.Image:
    return maske.resize(groesse, Image.Resampling.BOX)


def kachel_rund(logo: Logo, n: int) -> Image.Image:
    """Kachel mit runden Ecken und „!“, transparent außerhalb."""
    form = Image.new("L", (n * SS, n * SS), 0)
    ImageDraw.Draw(form).rounded_rectangle(
        [0, 0, n * SS - 1, n * SS - 1], radius=n * SS * logo.radius_anteil, fill=255
    )
    glyph = Image.new("L", (n * SS, n * SS), 0)
    logo.glyph(glyph, (n * SS / 2, n * SS / 2), n * SS, 0.5)
    bild = verlauf(logo, n, n, 0, 0, n).convert("RGBA")
    bild.putalpha(_verkleinern(form, (n, n)))
    weiss = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    weiss.putalpha(_verkleinern(glyph, (n, n)))
    return Image.alpha_composite(bild, weiss)


def kachel_randlos(logo: Logo, n: int) -> Image.Image:
    """Randloses Quadrat mit „!“, ohne Alphakanal (iOS)."""
    glyph = Image.new("L", (n * SS, n * SS), 0)
    logo.glyph(glyph, (n * SS / 2, n * SS / 2), n * SS, 0.5)
    bild = verlauf(logo, n, n, 0, 0, n)
    bild.paste((255, 255, 255), None, _verkleinern(glyph, (n, n)))
    return bild


def adaptiv_hintergrund(logo: Logo, n: int) -> Image.Image:
    sichtbar = n * 72 / 108
    rand = (n - sichtbar) / 2
    return verlauf(logo, n, n, rand, rand, sichtbar).convert("RGBA")


def adaptiv_vordergrund(logo: Logo, n: int) -> Image.Image:
    glyph = Image.new("L", (n * SS, n * SS), 0)
    logo.glyph(glyph, (n * SS / 2, n * SS / 2), n * SS * 72 / 108, 0.42)
    bild = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    bild.putalpha(_verkleinern(glyph, (n, n)))
    return bild


def startbild_marke(logo: Logo, faktor: float) -> Image.Image:
    """Kachel 64 mit Schatten auf einer Leinwand 64 x 72, Kachel mittig."""
    b, h = round(MARKE_BREITE * faktor), round(MARKE_HOEHE * faktor)
    k = MARKE_KACHEL * faktor
    oben = (h - k) / 2
    radius = k * logo.radius_anteil

    schatten = Image.new("L", (b * SS, h * SS), 0)
    ImageDraw.Draw(schatten).rounded_rectangle(
        [0, (oben + SCHATTEN_VERSATZ * faktor) * SS, k * SS - 1,
         (oben + SCHATTEN_VERSATZ * faktor + k) * SS - 1],
        radius=radius * SS,
        fill=255,
    )
    form = Image.new("L", (b * SS, h * SS), 0)
    ImageDraw.Draw(form).rounded_rectangle(
        [0, oben * SS, k * SS - 1, (oben + k) * SS - 1], radius=radius * SS, fill=255
    )
    glyph = Image.new("L", (b * SS, h * SS), 0)
    logo.glyph(glyph, (b * SS / 2, (oben + k / 2) * SS), k * SS, 0.5)

    bild = Image.new("RGBA", (b, h), SCHATTEN + (0,))
    bild.putalpha(_verkleinern(schatten, (b, h)))
    kachel = verlauf(logo, b, h, 0, oben, k).convert("RGBA")
    kachel.putalpha(_verkleinern(form, (b, h)))
    bild = Image.alpha_composite(bild, kachel)
    weiss = Image.new("RGBA", (b, h), (255, 255, 255, 0))
    weiss.putalpha(_verkleinern(glyph, (b, h)))
    return Image.alpha_composite(bild, weiss)


def _speichern(bild: Image.Image, ziel: str):
    os.makedirs(os.path.dirname(ziel), exist_ok=True)
    bild.save(ziel, optimize=True)
    print(f"{ziel}  {bild.width}x{bild.height}  {bild.mode}")


def main() -> int:
    if not os.path.isfile(SVG):
        print(f"Logo nicht gefunden: {SVG}", file=sys.stderr)
        print("Aus dem Projektwurzelverzeichnis aufrufen.", file=sys.stderr)
        return 1
    with open(SVG, encoding="utf-8") as datei:
        logo = Logo(datei.read())

    for dichte, f in DICHTEN.items():
        _speichern(
            kachel_rund(logo, round(48 * f)),
            os.path.join(RES, f"mipmap-{dichte}", "ic_launcher.png"),
        )
        ordner = os.path.join(RES, f"drawable-{dichte}")
        _speichern(
            adaptiv_hintergrund(logo, round(108 * f)),
            os.path.join(ordner, "ic_launcher_background.png"),
        )
        _speichern(
            adaptiv_vordergrund(logo, round(108 * f)),
            os.path.join(ordner, "ic_launcher_foreground.png"),
        )
        _speichern(startbild_marke(logo, f), os.path.join(ordner, "launch_mark.png"))

    for name, n in IOS_SYMBOLE.items():
        _speichern(kachel_randlos(logo, n), os.path.join(IOS, "AppIcon.appiconset", name))

    for name, f in (
        ("LaunchImage.png", 1),
        ("LaunchImage@2x.png", 2),
        ("LaunchImage@3x.png", 3),
    ):
        _speichern(
            startbild_marke(logo, f), os.path.join(IOS, "LaunchImage.imageset", name)
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
