# Baut die Store-Bilder der hellen und dunklen Reihe (P100, docs/rebuild/p100-store-bilder.md).
#
# Wird von `dart run tool/store_screenshots.dart --rows --out=<Ordner>` gestartet.
# Allein, wenn die Aufnahmen schon in <Ordner>/quelle/{de,en}/ liegen. Vorher legt
# `dart run tool/store_bilder/zeichen.dart <Ordner>` die Zeichen der App dazu.
#   python tool/store_bilder/bauen.py --out=<Ordner> [--photo=<Ordner>]
#       [--only=hell/google-play/de] [--fein=1] [--teile-neu]
#
# --photo zeigt auf stadt.png und turm.png der dunklen Reihe. Das Foto liegt mit
# Absicht nicht im Repo. Ohne den Schalter entsteht nur die helle Reihe.
import argparse
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

Image.MAX_IMAGE_PIXELS = None
sys.stdout.reconfigure(encoding='utf-8')
HIER = Path(__file__).resolve().parent
REPO = HIER.parent.parent
NAMEN = ['01-auftakt', '02-karte', '03-geschichte', '04-raetsel', '05-reisebuch']
HANDYS = {'google-play': (1080, 1920), 'app-store': (1320, 2868)}
TABLETS = {'tablet-7': (1080, 1920), 'tablet-10': (1440, 2560)}  # Google Play, 7 und 10 Zoll
STORES = HANDYS | TABLETS
TITEL = {'hell': 'Hell: die Kartenwelt der App', 'dunkel': 'Dunkel: München zur blauen Stunde'}
GL = ('--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist')


def namen(store):
    """Auf dem Tablet steht statt des Rätsels die Geschichte des Tages."""
    return [n.replace('raetsel', 'tagesgeschichte') for n in NAMEN] if store in TABLETS else NAMEN


def aufnahmen(out, store):
    """Der Ordner mit den Bildschirmen, die in den Geräten zu sehen sind."""
    return out / (f'quelle-{store}' if store in TABLETS else 'quelle')


def edge_pfad():
    orte = [os.environ.get('EDGE', ''), r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
            r'C:\Program Files\Microsoft\Edge\Application\msedge.exe']
    for ort in orte:
        if ort and Path(ort).exists():
            return ort
    raise SystemExit('Microsoft Edge nicht gefunden. Pfad in EDGE angeben.')


def foto(url, ziel, w, h, dpr=1.0, alpha=False, extra=()):
    """Rendert eine Seite ohne Fenster und gibt das Bild zurück."""
    ziel.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as profil:
        # Edge zieht ohne Fenster unten einen Streifen ab, deshalb höher und dann schneiden.
        befehl = [edge_pfad(), '--headless=new', '--hide-scrollbars', '--no-first-run',
                  f'--force-device-scale-factor={dpr}', f'--window-size={w},{int(h) + 240}',
                  '--allow-file-access-from-files', '--virtual-time-budget=15000',
                  f'--user-data-dir={profil}', f'--screenshot={ziel}', '--force-color-profile=srgb', *extra]
        if alpha:
            befehl.append('--default-background-color=00000000')
        subprocess.run([*befehl, url], capture_output=True, timeout=280, check=False)
        for _ in range(300):
            try:
                with Image.open(ziel) as im:
                    bild = im.convert('RGBA' if alpha else 'RGB')
                break
            except OSError:
                time.sleep(.2)
        else:
            raise SystemExit(f'kein Bild: {url}')
    ziel.unlink(missing_ok=True)
    return bild.crop((0, 0, round(w * dpr), round(h * dpr)))


def teile_bauen(out, neu):
    """Figur, Stadt und Türme, alles aus dem Code der App gerendert."""
    teile = out / 'teile'
    teile.mkdir(parents=True, exist_ok=True)
    if not (teile / 'zeichen.js').exists():
        raise SystemExit(f'Es fehlt {teile / "zeichen.js"}: dart run tool/store_bilder/zeichen.dart "{out}"')
    if neu or not (teile / 'figur.png').exists():
        foto((HIER / 'figur.html').as_uri() + '#walk,0.35,700', teile / 'roh.png', 1100, 1500, 1, True, GL).save(teile / 'figur.png')
    for name, hoehe in (('stadt', 2100), ('turm', 2200)):
        if neu or not (teile / f'{name}.png').exists():
            im = foto((HIER / 'karte.html').as_uri() + f'#{name},{hoehe}', teile / 'roh.png', 5400, hoehe, 1.5, True, GL)
            im.resize((6600, round(hoehe * 6600 / 5400)), Image.LANCZOS).save(teile / f'{name}.png')


def reihe_bauen(out, photo, reihe, store, sprache, fein):
    """Rendert die fünf Bilder als eine Fläche, in Kacheln mit Überlappung für die Schatten."""
    breite, hoehe = STORES[store]
    dpr = breite / 1080 * fein
    h = hoehe * 1080 / breite
    kachel = breite * fein
    ganz = Image.new('RGB', (5 * kachel, hoehe * fein))
    url = f'{(HIER / "szene.html").as_uri()}?out={out.as_uri()}&photo={photo.as_uri() if photo else ""}'
    for i in range(5):
        x = max(0, i * 1080 - 540)
        t = foto(f'{url}#{reihe},{sprache},{store},{x}', out / 'teile/roh.png', 2160, h, dpr)
        ab = round((i * 1080 - x) * dpr)
        c = t.crop((ab, 0, ab + kachel, hoehe * fein))
        assert len(c.resize((60, 60)).getcolors(9999)) > 50, 'leeres Bild'
        ganz.paste(c, (i * kachel, 0))
    ganz = ganz.resize((5 * breite, hoehe), Image.LANCZOS) if fein > 1 else ganz
    ziel = out / reihe / store / sprache
    ziel.mkdir(parents=True, exist_ok=True)
    for i, name in enumerate(namen(store)):
        datei = ziel / f'{name}.png'
        ganz.crop((i * breite, 0, (i + 1) * breite, hoehe)).save(datei, optimize=True)
        with Image.open(datei) as e:
            assert e.size == (breite, hoehe) and e.mode == 'RGB', datei
            assert ImageChops.difference(e, ganz.crop((i * breite, 0, (i + 1) * breite, hoehe))).getbbox() is None, datei
        assert datei.stat().st_size < 8_000_000, datei
        print(datei.relative_to(out).as_posix(), datei.stat().st_size // 1024, 'KB', flush=True)


def uebersicht(out, reihe, sprache, stores, zusatz=''):
    """Zwei Größen und die Vorschau mit 200 Pixeln Breite auf einem Blatt."""
    schrift = ImageFont.truetype(str(REPO / 'assets/fonts/Nunito-Black.ttf'), 46)
    b, luecke, rand = 540, 26, 80
    blatt = Image.new('RGB', (2 * rand + 5 * b + 4 * luecke, 3400), '#FFFFFF')
    d = ImageDraw.Draw(blatt)
    y = 50
    klein = []
    for store, (w, h) in stores.items():
        ordner = out / reihe / store / sprache
        if not all((ordner / f'{n}.png').exists() for n in namen(store)):
            return
        d.text((rand, y), f'{TITEL[reihe]} · {sprache} · {store} {w}×{h}', font=schrift, fill='#1E1712')
        y += 80
        hoehe = round(b * h / w)
        for i, name in enumerate(namen(store)):
            with Image.open(ordner / f'{name}.png') as im:
                blatt.paste(im.resize((b, hoehe), Image.LANCZOS), (rand + i * (b + luecke), y))
                klein.append(im.resize((200, round(200 * h / w)), Image.LANCZOS))
        y += hoehe + 60
    d.text((rand, y), 'So klein wie in der Suche: 200 Pixel breit', font=schrift, fill='#1E1712')
    y += 80
    for i, im in enumerate(klein):
        blatt.paste(im, (rand + i * 214 + (60 if i > 4 else 0), y))
    y += max(im.height for im in klein) + 50
    ziel = out / f'uebersicht-{reihe}-{sprache}{zusatz}.png'
    blatt.crop((0, 0, blatt.width, y)).save(ziel, optimize=True)
    print(ziel, flush=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--out', required=True, type=Path)
    p.add_argument('--photo', type=Path)
    p.add_argument('--only', default='')
    p.add_argument('--fein', type=int, default=2)
    p.add_argument('--teile-neu', action='store_true')
    a = p.parse_args()
    out = a.out.resolve()
    if out.is_relative_to(REPO):
        raise SystemExit('--out muss außerhalb des Repos liegen.')
    photo = a.photo.resolve() if a.photo else None
    reihen = ['hell'] + (['dunkel'] if photo else [])
    if not photo:
        print('Ohne --photo entsteht nur die helle Reihe.')
    teile_bauen(out, a.teile_neu)
    for reihe in reihen:
        for sprache in ('de', 'en'):
            for store in STORES:
                if a.only in f'{reihe}/{store}/{sprache}' and (aufnahmen(out, store) / sprache).exists():
                    reihe_bauen(out, photo, reihe, store, sprache, a.fein)
            uebersicht(out, reihe, sprache, HANDYS)
            uebersicht(out, reihe, sprache, TABLETS, '-tablet')


if __name__ == '__main__':
    main()
