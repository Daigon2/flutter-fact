// Eine Reihe aus fünf Store-Bildern als eine lange Fläche, siehe docs/rebuild/p100-store-bilder.md.
// Aufruf durch bauen.py: szene.html?out=<Ordner>&photo=<Ordner>#hell,de,google-play,0
// Die letzte Zahl schiebt die Fläche nach links, damit in Kacheln gerendert werden kann.
// Gerechnet wird überall in Bildern von 1080 Breite. Für den App Store ist dieselbe Breite nur feiner gerendert.
// Zeichen, Farben und Knopftexte kommen als APP aus zeichen.js, erzeugt aus der App von zeichen.dart.
const [T, L, STORE, SCHUB] = location.hash.slice(1).split(',');
const Q = new URLSearchParams(location.search), OUT = Q.get('out'), FOTO = Q.get('photo');
const D = T === 'dunkel', A = STORE === 'app-store';
const TAB = STORE.startsWith('tablet'), T7 = STORE === 'tablet-7';
const HH = A ? 2868 * 1080 / 1320 : 1920;   // 1320x2868 bei 1080 Breite
const dy = A ? 250 : 0;                     // so viel tiefer liegt die Stadt im hohen Format
document.documentElement.style.setProperty('--h', HH + 'px');

const TEXT = {
  de: {
    t1: 'Man sieht\nnur, was man\nweiß', unter: 'Ein Stadtführer zum Spielen',
    t2: 'Unter jedem\nBallon ist\nwas passiert', t3: 'Lesen geht\nnur vor Ort', t4: 'Manche Orte\nfragen zurück', t5: 'Für jede Stadt\nein Band\nim Regal',
    t6: 'Jeden Morgen\neine neue\nGeschichte',
    frage: 'Welcher Turm der<br>Frauenkirche ist höher?', tagesfrage: 'Der Chinesische Turm in München hat<br>ein Vorbild in London. Stimmt das?',
    stadt: 'MÜNCHEN',
  },
  en: {
    t1: 'You only\nsee what you\nknow', unter: 'A city guide you can play',
    t2: 'There’s a story\nunder every\nballoon', t3: 'To read it,\ngo there', t4: 'Some places\nask questions', t5: 'A volume\nfor every city\non your shelf',
    t6: 'A new story\nevery morning',
    frage: 'Which tower of the<br>Frauenkirche is taller?', tagesfrage: 'Munich’s Chinese Tower was modelled<br>on a tower in London. Is that true?',
    stadt: 'MUNICH',
  },
}[L];

const S = document.getElementById('s');
S.className = T;
const add = (h) => S.insertAdjacentHTML('beforeend', h);
// Ein Zeichen der App, s breit, mittig um den Nullpunkt
const zeichen = ({teile, toene}, s) => `<g transform="scale(${s / 24}) translate(-12 -12)" fill-rule="evenodd" stroke-linecap="round" stroke-linejoin="round">${teile.map((t) => t.strich ? `<path d="${t.pfad}" fill="none" stroke="${toene[t.ton]}" stroke-width="${t.strich}"/>` : `<path d="${t.pfad}" fill="${toene[t.ton]}"/>`).join('')}</g>`;
let n = 0;

// Ballon wie in paintFactBalloon: Kopf, heller Innenrand, harte Unterkante, Stiel, Bodenschatten.
// (x,y) = Fußpunkt, r = Kopfradius, l = Stiel
function ballon(x, y, r, l, k, {ziel = false, schein = D, dreh = 0} = {}) {
  const {farbe: c, dunkel: d} = APP.kategorien[k], id = 'g' + n++, cy = y - l - r, R = r + (ziel ? r * .26 : 0), w = Math.max(4, r * .085), G = R * 1.9;
  return `<svg style="left:${x - G}px;top:${cy - G}px;transform-origin:${G}px ${y - cy + G}px;transform:rotate(${dreh}deg)" width="${2 * G}" height="${y - cy + G + r}" viewBox="${-G} ${-G} ${2 * G} ${y - cy + G + r}"><defs>
 <linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop stop-color="${c}" stop-opacity=".95"/><stop offset="1" stop-color="${c}" stop-opacity="${D ? .35 : .4}"/></linearGradient>
 <radialGradient id="${id}h"><stop offset=".48" stop-color="${c}" stop-opacity="${schein ? .55 : 0}"/><stop offset=".7" stop-color="${c}" stop-opacity="${schein ? .17 : 0}"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>
 <radialGradient id="${id}b"><stop stop-color="${c}" stop-opacity="${D ? .8 : .5}"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>
 <filter id="${id}f" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="${r * .16}"/></filter></defs>
 <ellipse cx="0" cy="${y - cy}" rx="${r * .8}" ry="${r * .2}" fill="url(#${id}b)"/>
 <rect x="${-w / 2}" y="${R * .9}" width="${w}" height="${y - cy - R * .9}" fill="url(#${id})"/>
 <circle r="${G}" fill="url(#${id}h)"/>
 <circle cy="${r * .2}" r="${R}" fill="${D ? '#000' : '#4a3218'}" opacity="${D ? .5 : .3}" filter="url(#${id}f)"/>
 ${ziel ? `<circle cy="${r * .11}" r="${R}" fill="#A82508"/><circle r="${R}" fill="#E8380D"/><circle r="${r * 1.13}" fill="#fff"/>` : `<circle cy="${r * .15}" r="${r}" fill="${d}"/>`}
 <circle r="${r}" fill="${c}"/><circle r="${r * .925}" fill="none" stroke="#fff" stroke-opacity=".3" stroke-width="${r * .15}"/>
 ${zeichen(APP.kategorien[k], 2 * r * APP.imBallon)}</svg>`;
}

// Handy oder Tablet: cx = Mitte, y = Oberkante vor der Drehung, w = Breite, a = Winkel.
// Die Höhe folgt der Aufnahme und dem gleichmäßigen Rand. Nie die Höhe von Hand setzen.
const RAND = TAB ? 34 : 22, BILD = TAB ? (T7 ? [1200, 1920] : [1600, 2560]) : [1080, 2340];
const hoch = (w) => (w - 2 * RAND) * BILD[1] / BILD[0] + 2 * RAND;
const handy = ([cx, y, w, a], f) => `<div class="p${TAB ? ' t' : ''}" style="left:${cx - w / 2}px;top:${y}px;width:${w}px;height:${hoch(w)}px;transform:rotate(${a}deg)"><div class="sch"><img src="${OUT}/quelle${TAB ? `-${STORE}` : ''}/${L}/${f}.png"></div></div>`;
// Punkt in der Aufnahme -> Punkt auf der Fläche
function auf([cx, y, w, a], px, py) {
  const s = (w - 2 * RAND) / BILD[0], h = hoch(w), r = a * Math.PI / 180, dx = (px - BILD[0] / 2) * s, d = RAND + py * s - h / 2;
  return [cx + dx * Math.cos(r) - d * Math.sin(r), y + h / 2 + dx * Math.sin(r) + d * Math.cos(r)];
}
function muenze(x, y, r, a = 0, sx = 1) {
  const i = 'm' + n++;
  return `<svg class="pop" style="left:${x - r * 1.2}px;top:${y - r * 1.2}px;transform:rotate(${a}deg)" width="${r * 2.4}" height="${r * 2.5}" viewBox="-1.2 -1.2 2.4 2.5"><defs><linearGradient id="${i}" x1=".2" y1="0" x2=".8" y2="1"><stop stop-color="${APP.muenze.von}"/><stop offset="1" stop-color="${APP.muenze.bis}"/></linearGradient></defs><g transform="scale(${sx} 1)"><circle cy=".17" r="1" fill="${APP.muenze.kante}"/><circle r="1" fill="url(#${i})"/><circle r=".86" fill="none" stroke="#fff" stroke-opacity=".28" stroke-width=".05"/>${zeichen(APP.muenze, 2)}</g></svg>`;
}
const box = (cx, cy, w, h, a, css, inn) => `<div class="pop" style="left:${cx - w / 2}px;top:${cy - h / 2}px;width:${w}px;height:${h}px;transform:rotate(${a}deg)"><div style="width:100%;height:100%;${css}">${inn}</div></div>`;
const H = (x, y, t, s = 126) => `<div class="h" style="left:${x}px;top:${y}px;font-size:${s}px">${t}<i>.</i></div>`;
// gepunkteter Weg entlang eines Pfads
function weg(d, g, {farbe = '#FF6A3D', halo = () => D ? 'rgba(14,17,22,.55)' : 'rgba(255,255,255,.75)', flach = .62} = {}) {
  const p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  p.setAttribute('d', d);
  const lang = p.getTotalLength();
  let o = '', l = 0;
  while (l < lang) {
    const q = p.getPointAtLength(l), r = g(l / lang), at = `cx="${q.x.toFixed(1)}" cy="${q.y.toFixed(1)}"`;
    o += `<ellipse ${at} rx="${(r * 1.32).toFixed(1)}" ry="${(r * 1.32 * flach).toFixed(1)}" fill="${halo(q.x)}"/><ellipse ${at} rx="${r.toFixed(1)}" ry="${(r * flach).toFixed(1)}" fill="${farbe}"/>`;
    l += r * 3.3;
  }
  return `<svg style="left:0;top:0" width="5400" height="${HH}">${o}</svg>`;
}

// ---------- Hintergrund
if (D) {
  add(`<div style="inset:0;background:linear-gradient(#120E0C 0,#120E0C ${300 + dy}px,#17181d ${620 + dy}px,#1a2230 ${1000 + dy}px)"></div>`);
  add(`<img src="${FOTO}/stadt.png" style="left:0;top:${600 + dy}px;filter:saturate(.92) contrast(1.04) brightness(.96);-webkit-mask-image:linear-gradient(transparent 0,#000 400px)">`);
  add(`<div style="inset:0;background:linear-gradient(transparent ${HH - 360}px,rgba(18,14,12,.55) ${HH}px)"></div>`);
} else {
  add(`<div style="inset:0;background:linear-gradient(#FDF5E8 0,#FDF5E8 ${430 + dy}px,#DCEDF3 ${790 + dy}px,#E9F1EC ${930 + dy}px,#FDF5E8 ${1041 + dy}px)"></div><img src="${OUT}/teile/stadt.png" style="left:0;top:${dy}px;width:5400px">`);
}

// ---------- Handys und Tablets: [Mitte, Oberkante, Breite, Winkel]
const [P2, P3, P4, P5] = TAB
  ? [[1552, 560, 900, 6], [2700, 452, 900, -3], T7 ? [3786, 548, 820, 3] : [3786, 640, 960, 3], [4886, 560, 900, -4]]
  : A
  ? [[1432, 660, 860, 8], [2656, 560, 860, -3], [3806, 560, 860, 3], [4934, 680, 850, -5]]
  : [[1420, 555, 774, 8], [2646, 480, 770, -3], [3796, 480, 790, 3], [4934, 590, 770, -5]];
const g = TAB ? 1 : (P2[2] - 2 * RAND) / 716;  // Maßstab der Teile, die am Handy hängen
// Punkt der Aufnahme vom Emulator -> Punkt im Kartenbild, Ausschnitte wie in karten.py
const roh = (x, y) => T7 ? [x - 200, y - 402] : TAB ? [x, y + 16] : [x, y];
const F = auf(P2, ...(TAB ? roh(1077, 1465) : [895, 1277]));  // Rathaus: Fuß des Ballons auf der Karte im Gerät

add(ballon(905, 1165 + dy + (D ? 60 : 0), 46, 92, 'arch'));
add(ballon(690, 1190 + dy + (D ? 60 : 0), 30, 58, 'hist'));
add(D ? ballon(625, 1628 + dy, 84, 165, 'kult') : ballon(735, 1532 + dy, 84, 140, 'kult'));
add(ballon(430, 1235 + dy, 42, 84, 'kirche'));
add(ballon(D ? 765 : 560, (D ? 1372 : 1350) + dy, 34, 74, 'nat'));
add(ballon(2128, 1150 + dy, 30, 60, 'fun'));
add(ballon(4300, 1190 + dy, 34, 70, 'kirche'));
// Faden aus Punkten, der hinter den Handys durch die ganze Reihe läuft
{
  const y = (v) => v + dy;
  add(weg(`M ${F[0]} ${F[1]} C 1760 ${y(1190)} 1850 ${y(1215)} 1930 ${y(1290)} C 2010 ${y(1370)} 2110 ${y(1425)} 2210 ${y(1400)} C 2380 ${y(1350)} 2700 ${y(1500)} 2900 ${y(1440)} C 3020 ${y(1400)} 3060 ${y(1300)} 3170 ${y(1296)} C 3290 ${y(1294)} 3340 ${y(1400)} 3440 ${y(1430)} C 3700 ${y(1500)} 4050 ${y(1330)} 4190 ${y(1370)} C 4270 ${y(1392)} 4330 ${y(1470)} 4420 ${y(1462)} C 4480 ${y(1456)} 4500 ${y(1420)} 4540 ${y(1400)}`, () => 11.5, {flach: 1}));
}
add(ballon(2090, 1520 + dy, 88, 210, 'myth'));
add(ballon(A ? 4306 : 4334, 1595 + dy, A ? 76 : 84, 215, 'kul'));
if (!TAB) { const q = auf(P2, 1306, 790); add(ballon(q[0], q[1], 52, 92, 'hist')); }   // Dekoration neben dem Gerät
add(handy(P3, '02-geschichte'));
add(handy(P5, '03-reisebuch'));
add(handy(P4, TAB ? '06-tagesgeschichte' : '04-raetsel'));
add(handy(P2, '01-karte'));
// Weg vom Boulevard im Hintergrund auf die Karte im Handy
{
  const q = (x, y) => auf(P2, ...(TAB ? roh(x, y) : [x, y])).map((v) => v.toFixed(0)).join(' '), [ex, ey] = auf(P2, 6, T7 ? 1352 : TAB ? 1848 : 1604), sx = D ? 902 : 907, sy = (D ? 1318 : 1290) + dy;
  add(weg(`M ${sx} ${sy} C ${sx - 3} ${sy + 60} ${sx} ${ey - 40} ${sx + 6} ${ey} C ${sx + 12} ${ey + 62} ${ex - 40} ${ey + 34} ${ex} ${ey} ${TAB
    ? `C ${q(270, 1740)} ${q(400, 1690)} ${q(520, 1655)} C ${q(640, 1625)} ${q(700, 1662)} ${q(800, 1660)} C ${q(930, 1655)} ${q(1040, 1590)} ${q(1074, 1484)}`
    : `C ${q(110, 1530)} ${q(210, 1455)} ${q(300, 1435)} C ${q(400, 1420)} ${q(420, 1512)} ${q(545, 1512)} C ${q(700, 1512)} ${q(850, 1440)} ${q(892, 1300)}`}`,
    (t) => t < .3 ? 4.4 + t * 26 : 12.2 - (t - .3) * 4, {halo: (x) => D && x < ex ? 'rgba(14,17,22,.55)' : 'rgba(255,255,255,.8)'}));
}
// Türme der Frauenkirche: Spitze immer unter dem Knopf für den Tipp, auf dem Tablet unter „Mehr über München“
{
  // Im Englischen hat die Geschichte auf 7 Zoll eine Zeile mehr, die Knöpfe sitzen tiefer.
  const tief = TAB ? (T7 && L === 'en' ? 1712 : 1668) : auf(P4, 40, 1640)[1] + 36;
  if (D) add(`<img src="${FOTO}/turm.png" style="left:3280px;top:${tief - 30}px;filter:saturate(.95) brightness(1.02) drop-shadow(10px 6px 16px rgba(20,10,4,.5))">`);
  else add(`<img src="${OUT}/teile/turm.png" style="left:-54px;top:${tief - 1322}px;width:5400px;filter:drop-shadow(12px 8px 16px rgba(74,50,24,.4))">`);
}

// ---------- Ballons an ihren Orten auf der Karte im Handy, groß nachgezeichnet
for (const [px, py, r, l, k] of TAB ? [[...roh(299, 1152), 44, 66, 'kirche'], [...roh(607, 928), 38, 56, 'arch'], [...roh(753, 734), 32, 46, 'kult'], [...roh(998, 969), 40, 58, 'hist']] : [[487, 470, 38, 46, 'kult'], [314, 666, 44, 58, 'arch'], [745, 709, 44, 58, 'hist']]) {
  const q = auf(P2, px, py);
  add(ballon(q[0], q[1], r * g, l * g, k, {schein: false, dreh: P2[3]}));
}
add(ballon(F[0], F[1] + 8, 98 * g, 76 * g, 'kult', {ziel: true, schein: false}));
{
  const c = TAB ? auf(P2, ...(T7 ? [1000, 1640] : [1440, 2270])) : auf(P2, 892, A ? 1900 : 1842), k = (A ? .82 : .83) * g, z = APP.kategorien.kult;
  add(box(c[0] + (A ? 8 : TAB ? -75 : -30), c[1] - (A ? 0 : TAB ? 62 : 39), 540 * k, 196 * k, 4, `border-radius:${98 * k}px;background:#FDFBF6;border:${8 * k}px solid ${z.farbe};display:flex;align-items:center;gap:${26 * k}px;padding-left:${22 * k}px;font:600 ${76 * k}px JBM;color:#1a1208;white-space:nowrap;word-spacing:-.25em`, `<svg width="${140 * k}" height="${150 * k}" viewBox="-1.1 -1.1 2.2 2.34" style="flex:none"><circle cy=".16" r="1" fill="${z.dunkel}"/><circle r="1" fill="${z.farbe}"/><circle r=".94" fill="none" stroke="#fff" stroke-opacity=".9" stroke-width=".12"/>${zeichen(z, 2 * APP.imBallon)}</svg><span>63 m</span><svg width="${54 * k}" height="${34 * k}" viewBox="0 0 54 34"><path d="M6 28 27 8 48 28" fill="none" stroke="#1a1208" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/></svg>`));
}
// Sammelknopf
{
  const [x, y] = TAB ? auf(P3, ...(T7 ? [600, 1649] : [800, 2289])) : auf(P3, 540, 2008), by = A ? y : TAB ? y + 10 : y - 32;
  add(box(x + 14, by, 990, 166, -3, 'border-radius:46px;background:#DC360D;box-shadow:0 18px 0 #A62508;display:flex;align-items:center;justify-content:center;gap:14px;font:900 50px Nunito;color:#fff;white-space:nowrap', `<svg width="62" height="62" viewBox="-31 -31 62 62">${zeichen(APP.haken, 62)}</svg><span>${APP.texte[L].sammeln}</span>`));
  add(muenze(3176, by - 182, 84, 14)); add(T7 ? muenze(2262, by - 150, 50, -14, .8) : muenze(3000, by - 226, 54, -14, .8));
  add(muenze(3330, 1300 + dy, 46, 22, .9));
}
// Frage des Tages auf dem Tablet, Aufgabe auf dem Handy
if (TAB) {
  const c = auf(P4, ...(T7 ? [600, 505] : [800, 520]));
  add(box(c[0] - 6, c[1], 985, 232, 3, 'border-radius:52px;background:#FFF9F0;position:relative;overflow:hidden;padding:32px 34px 0 50px;font:900 46px/1.2 Nunito;color:#1a1208;letter-spacing:-.01em;white-space:nowrap', `<div style="font:900 32px/1.2 Nunito;letter-spacing:.14em;text-transform:uppercase;color:#C22E0A;margin-bottom:10px">${APP.texte[L].wahr}</div>${TEXT.tagesfrage}`));
} else {
  const c = auf(P4, 540, 545);
  add(box(c[0] - 10, c[1], 985, 268, 3, 'border-radius:52px;background:#F3ECE2;position:relative;overflow:hidden;padding:32px 40px 0 64px;font:400 70px/1.14 DM;color:#1a1208;letter-spacing:-.015em;white-space:nowrap', `<div style="position:absolute;left:0;top:0;bottom:0;width:16px;background:#E8380D"></div><div style="font:900 32px/1.2 Nunito;letter-spacing:.14em;color:#C22E0A;text-transform:uppercase;margin-bottom:8px">${APP.texte[L].aufgabe}</div>${TEXT.frage}`));
}
// Buchrücken München auf dem Regalbrett, vor seinem Platz im Regal
{
  const k = TAB ? .82 : (P5[2] - 2 * RAND) / 726, [x] = TAB ? auf(P5, ...(T7 ? [335, 1000] : [436, 1000])) : auf(P5, 318, 1300), [, y] = TAB ? auf(P5, 306, 690) : auf(P5, 306, 975), B = 350 * k, HB = 670 * k;
  add(`<div class="pop" style="left:${x - B - 20 * k}px;top:${y}px;width:${B + 40 * k}px;height:${HB}px;transform:rotate(-5deg)"><div style="zoom:${k};position:absolute;inset:0"><div style="position:absolute;left:0;right:0;bottom:0;height:34px;border-radius:12px;background:linear-gradient(#8a5a30,#5f3c1f 55%,#3d2413)"></div><div style="position:absolute;left:36px;right:22px;top:0;bottom:34px;border-radius:14px 14px 0 0;background:linear-gradient(90deg,#0f3b6d,#1b569c 14%,#1e5fad 24%,#1e5fad 78%,#3277df 97%,#2a68c6)"><div style="position:absolute;left:0;right:0;top:34px;height:22px;background:linear-gradient(90deg,#5d4a10,#F5C518 16%,#FFDF64 50%,#F5C518 84%,#5d4a10)"></div><div style="position:absolute;left:0;right:0;top:70px;bottom:154px;display:grid;place-items:center"><div style="writing-mode:vertical-rl;transform:rotate(180deg);font:900 ${L === 'de' ? 76 : 88}px Nunito;letter-spacing:.03em;color:#fff;text-shadow:-3px 3px 0 rgba(8,28,58,.65)">${TEXT.stadt}</div></div><div style="position:absolute;left:24px;right:24px;bottom:74px;height:66px;background:rgba(10,38,78,.42);border:solid rgba(255,255,255,.4);border-width:3px 0;font:500 40px/60px JBM;color:#fff;text-align:center">6/12</div><div style="position:absolute;left:0;right:0;bottom:16px;font:500 32px JBM;color:#fff;text-align:center">№ 1</div></div></div></div>`);
}
add(ballon(A ? 3122 : TAB ? 3178 : 3096, 1396 + dy - 90, 56, 96, 'hist'));

// ---------- Figur und Titel
{ const w = A ? 720 : 650; add(`<img src="${OUT}/teile/figur.png" style="left:-52px;top:${A ? 1530 : 1206}px;width:${w}px;${D ? 'filter:brightness(.9) saturate(.96) drop-shadow(0 0 26px rgba(10,6,4,.6))' : ''}">`); }
const to = A ? 150 : 104, t1 = A ? 380 : 296;
add(`<div class="logo" style="left:84px;top:${A ? 150 : 96}px"><b>!</b>FACT</div>`);
add(H(84, t1, TEXT.t1, 146));
add(`<div class="unter" style="left:88px;top:${t1 + 480}px">${TEXT.unter}</div>`);
add(H(1080 + 84, to, TEXT.t2));
add(H(2160 + 84, to, TEXT.t3, 138));
add(H(3240 + 84, to, TAB ? TEXT.t6 : TEXT.t4, TAB ? 126 : 138));
add(H(4320 + 84, to, TEXT.t5));
// Nachweise unten auf der Fläche, ort = Abstand von links oder rechts
const nachweis = (ort, zeilen, trenner = '<br>') => add(`<div style="${ort};top:${HH - (trenner === '<br>' ? 76 : 50)}px;padding:6px 12px;border-radius:14px;background:rgba(253,247,238,.94);font:400 20px/26px DM;color:#4a3d31;white-space:nowrap">${zeilen.join(trenner)}</div>`);
// Karte: derselbe Text wie in der App, auf jedem Bild, das sie zeigt
nachweis('right:3252px', APP.nachweis);
nachweis('right:4470px', APP.nachweis, ' · ');
// Foto von München: auf Bild 5 nur als Vorschau zu sehen, dort nennt die App keinen Namen
nachweis(STORE === 'google-play' ? 'right:12px' : T7 ? 'left:4325px' : 'left:4332px', APP.foto[L]);

// Kein Titel darf an den Bildrand stoßen: zu breite werden kleiner gesetzt.
document.fonts.ready.then(() => {
  for (const h of document.querySelectorAll('.h')) {
    const s = parseFloat(h.style.fontSize), w = h.offsetWidth;
    if (w > 936) h.style.fontSize = Math.floor(s * 936 / w) + 'px';
  }
});
S.style.left = -SCHUB + 'px';
