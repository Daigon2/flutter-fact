/* =========================================================================
 *  FACT — 3D Tourist Character
 *  ----------------------------------------------------------------------
 *  Self-contained Three.js component. Drop the file into your project and
 *  mount it into any element:
 *
 *      <div id="hero" style="width:280px;height:340px;"></div>
 *      <script src="tourist-character.js"></script>
 *      <script>
 *        const tourist = FactTourist.mount(document.getElementById('hero'), {
 *          background: 'transparent',     // or a hex colour
 *          animation: 'idle',             // 'idle' | 'walk' | 'wave'
 *          autoRotate: false,
 *        });
 *        tourist.play('walk');
 *        tourist.dispose();               // clean up when unmounting
 *      </script>
 *
 *  Vite / React usage:
 *      import { mount } from './tourist-character.js';
 *      useEffect(() => {
 *        const t = mount(ref.current, { animation: 'idle' });
 *        return () => t.dispose();
 *      }, []);
 *
 *  No external assets, no CSS bleed — the canvas is the only thing this
 *  component touches inside the host element.
 * =========================================================================
 */

(function (root) {
  'use strict';

  // ---- Brand palette (matches FACT CI) ---------------------------------
  const PALETTE = {
    skin:       0xf2c69a,
    skinShade:  0xd99e6c,
    shirt:      0xe85a2a, // brand orange
    shirtDark:  0xb8431d,
    pants:      0x2a3242, // brand navy
    pantsDark:  0x171c27,
    shoe:       0xf6efe2, // cream
    shoeAccent: 0xe85a2a,
    cap:        0xd84236, // brand red
    capDark:    0xa1271e,
    backpack:   0x6f4a2a,
    backpackD:  0x4a2f18,
    backpackA:  0xf4b84a, // yellow accent
    camera:     0x1f1f2e,
    cameraLens: 0x0a0a12,
    cameraRing: 0xf4b84a,
    hair:       0x3a2a1e,
    mouth:      0x6b1f15,
  };

  // Helpers --------------------------------------------------------------
  function toonMat(THREE, color, gradientMap) {
    return new THREE.MeshToonMaterial({ color, gradientMap });
  }

  // FACT P31: das neue Modell der PWA (`8631979`, Aufnäher-Plätze aus
  // `29882d3`), wörtlich `tourist-character.js:768-991` am Stand e24d67d
  // Herausgenommen sind die alten Bauten buildCharacter und
  // buildFemaleCharacter samt PALETTE_F und roundedBox: mount ruft sie in der
  // PWA seit `8631979` nicht mehr auf. Die Kiosk-Kleidung steht seit P44c
  // hinter buildExplorer.
  // ----------------------------------------------------------------------
  //  Großkopf-Entdecker (Grill R8, entschieden 2026-10-19)
  //  Chibi-Proportionen: großer Kopf, kompakter Körper, Entdecker-Weste,
  //  Goldschal, Entdeckerhut, Rucksack mit FACT-Nadel und Stadt-Aufnähern.
  //  Maße 1:1 wie im Figurenstudio. Gleiche Gelenke wie die alte Figur
  //  (hips, head, armL/R, legL/R, eyeL/R), damit die Animationen laufen.
  //  Kiosk: Kopf-Teile werden auf den großen Kopf skaliert, Rucksack und Schal
  //  färben die eigenen Teile der Figur um, der Mantel ist eigens gebaut.
  // ----------------------------------------------------------------------
  const EXPLORER = {
    male:   { skin: 0xf7c29a, skinShade: 0xdc9a6a, hair: 0x3b2414, brow: 0x3b2414, shirt: PALETTE.shirt,   shirtDark: PALETTE.shirtDark },
    female: { skin: 0xeab48c, skinShade: 0xcf9168, hair: 0x7c2d12, brow: 0x5a2410, shirt: 0x1f9d94,        shirtDark: 0x147169 },
    vest: 0xd9c29a, vestDark: 0xb89e70, shorts: 0x5b4a36, boot: 0x6b4a2b, bootDark: 0x4a2f18, sole: 0x2a1a0e,
    hat: 0xe8d8b6, hatBand: 0xe8380d, scarf: 0xf5c518, scarfDark: 0xc99a00,
    pack: 0x7a5232, packDark: 0x4a2f18, pin: 0xe8380d, gold: 0xf5c518, outline: 0x2a1a0e,
  };

  // Umrisslinie (invertierte Hülle) – macht die Figur auch klein auf der Karte lesbar
  function explorerOutlineMat(THREE) {
    return new THREE.MeshBasicMaterial({ color: EXPLORER.outline, side: THREE.BackSide });
  }
  function addHull(THREE, obj, w, outMat) {
    const list = [];
    obj.traverse(o => { if (o.isMesh && !o.userData.__hull && !o.userData.noHull) list.push(o); });
    list.forEach(o => {
      const h = new THREE.Mesh(o.geometry, outMat);
      h.userData.__hull = true;
      h.scale.setScalar(1 + (o.userData.hullW || w));
      o.add(h);
    });
  }

  // Hellerer 3-Stufen-Verlauf: die Standardstufen machten Haut grau-beige
  function makeExplorerGradient(THREE) {
    const c = document.createElement('canvas');
    c.width = 3; c.height = 1;
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#9a9a9a'; ctx.fillRect(0, 0, 1, 1);
    ctx.fillStyle = '#d6d6d6'; ctx.fillRect(1, 0, 1, 1);
    ctx.fillStyle = '#ffffff'; ctx.fillRect(2, 0, 1, 1);
    const tex = new THREE.CanvasTexture(c);
    tex.minFilter = THREE.NearestFilter; tex.magFilter = THREE.NearestFilter; tex.generateMipmaps = false;
    return tex;
  }

  function buildExplorer(THREE, female) {
    const grad = makeExplorerGradient(THREE);
    const m = (c) => toonMat(THREE, c, grad);
    const P = female ? EXPLORER.female : EXPLORER.male;
    const at = (o, x, y, z, rx, ry, rz) => { o.position.set(x || 0, y || 0, z || 0); o.rotation.set(rx || 0, ry || 0, rz || 0); return o; };
    const sc = (o, x, y, z) => { o.scale.set(x, y, z); return o; };
    const sph = (r, c) => new THREE.Mesh(new THREE.SphereGeometry(r, 24, 18), m(c));
    const cyl = (rt, rb, h, c) => new THREE.Mesh(new THREE.CylinderGeometry(rt, rb, h, 22), m(c));
    const cap = (r, len, c) => new THREE.Mesh(new THREE.CapsuleGeometry(r, len, 6, 14), m(c));
    const boxM = (w, h, d, c) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m(c));

    // Maße wie im Figurenstudio (Großkopf-Entdecker), Füße auf y = 0
    const root = new THREE.Group();
    root.name = 'explorer';
    const body = new THREE.Group();          // alles skaliert wie im Entwurf (0.92)
    body.scale.setScalar(0.92);
    root.add(body);
    const HY = 0.43;                          // Hüfthöhe im Entwurf
    const hips = new THREE.Group();
    hips.position.y = HY;
    body.add(hips);

    // Rumpf: Shirt (färbbar), Shorts, Weste
    const shirt = at(cyl(0.29, 0.35, 0.5, P.shirt), 0, 0.74 - HY, 0);
    hips.add(shirt);
    hips.add(at(cyl(0.34, 0.33, 0.2, EXPLORER.shorts), 0, 0, 0));
    const collar = at(new THREE.Mesh(new THREE.TorusGeometry(0.2, 0.03, 8, 20), m(P.shirtDark)), 0, 0.985 - HY, 0, Math.PI / 2);
    hips.add(collar);
    [-1, 1].forEach(s => {
      hips.add(at(boxM(0.2, 0.46, 0.06, EXPLORER.vest), s * 0.17, 0.74 - HY, 0.29, 0, s * 0.35));
      hips.add(at(boxM(0.11, 0.1, 0.035, EXPLORER.vestDark), s * 0.17, 0.66 - HY, 0.33, 0, s * 0.35));
      hips.add(at(boxM(0.12, 0.03, 0.04, EXPLORER.vestDark), s * 0.17, 0.72 - HY, 0.335, 0, s * 0.35));
      // Westen-Rücken: zwei Bahnen seitlich, vom Rucksack halb verdeckt
      hips.add(at(boxM(0.14, 0.44, 0.05, EXPLORER.vest), s * 0.2, 0.74 - HY, -0.3, 0, -s * 0.35));
    });

    // Goldschal (weicht einem gekauften Schal)
    const neckParts = [];
    const scarf = sc(at(new THREE.Mesh(new THREE.TorusGeometry(0.3, 0.085, 10, 26), m(EXPLORER.scarf)), 0, 0.98 - HY, 0.02, Math.PI / 2), 1, 1, 0.8);
    hips.add(scarf); neckParts.push(scarf);
    const scarfEnd = at(cap(0.065, 0.2, EXPLORER.scarfDark), -0.16, 0.82 - HY, 0.3, 0.25, 0, -0.3);
    hips.add(scarfEnd); neckParts.push(scarfEnd);

    // Arme: an der Schulter aufgehängt, im Entwurf um 0,35 rad abgespreizt
    const makeArm = (side) => {
      const shoulder = new THREE.Group();
      shoulder.position.set(side * 0.36, 0.94 - HY, 0);
      hips.add(shoulder);
      const tilt = new THREE.Group();
      tilt.rotation.z = side * 0.45;
      shoulder.add(tilt);
      tilt.add(at(cap(0.08, 0.13, P.shirt), 0, -0.1, 0));
      const forearm = new THREE.Group();
      forearm.position.y = -0.16;
      tilt.add(forearm);
      forearm.add(at(cap(0.07, 0.08, P.skin), 0, -0.07, 0));
      forearm.add(at(sph(0.08, P.skin), 0, -0.17, 0.01));
      shoulder.userData.forearm = forearm;
      return shoulder;
    };
    const armL = makeArm(-1), armR = makeArm(1);

    // Beine mit runden Wanderstiefeln
    const makeLeg = (side) => {
      const hip = new THREE.Group();
      hip.position.set(side * 0.15, -0.05, 0);
      hips.add(hip);
      hip.add(at(cap(0.08, 0.08, P.skin), 0, 0.3 - HY + 0.05, 0));
      hip.add(at(cyl(0.1, 0.11, 0.16, EXPLORER.boot), 0, 0.17 - HY + 0.05, 0));
      hip.add(at(cyl(0.112, 0.112, 0.035, EXPLORER.bootDark), 0, 0.23 - HY + 0.05, 0));
      hip.add(sc(at(sph(0.14, EXPLORER.boot), 0, 0.08 - HY + 0.05, 0.05), 1, 0.7, 1.4));
      hip.add(sc(at(sph(0.142, EXPLORER.sole), 0, 0.045 - HY + 0.05, 0.05), 1.02, 0.28, 1.42));
      return hip;
    };
    const legL = makeLeg(-1), legR = makeLeg(1);

    // Kopf
    const head = new THREE.Group();
    head.position.y = 1.52 - HY;
    hips.add(head);
    head.add(sc(sph(0.52, P.skin), 1, 0.96, 0.95));
    [-1, 1].forEach(s => head.add(sc(at(sph(0.1, P.skin), s * 0.5, -0.02, 0), 0.6, 1, 0.8)));

    // Gesicht (wie friendlyFace im Entwurf, r = 0.065)
    const r = 0.065, ey = 0, ez = 0.47, spread = 0.17;
    const noHull = (o) => { o.userData.noHull = true; return o; };
    const mkEye = (s) => {
      const e = noHull(sc(at(sph(r, 0x1b1410), s * spread, ey, ez), 0.85, 1.05, 0.5));
      const hl = noHull(at(sph(r * 0.32, 0xffffff), r * 0.3, r * 0.35, r * 0.75));
      e.add(hl);
      head.add(e);
      return e;
    };
    const eyeL = mkEye(-1), eyeR = mkEye(1);
    [-1, 1].forEach(s => {
      head.add(noHull(at(boxM(r * 1.5, r * 0.32, r * 0.3, P.brow), s * spread, ey + r * 2.0, ez - r * 0.2, 0, 0, s * -0.12)));
      if (female) head.add(noHull(at(boxM(r * 0.7, r * 0.22, r * 0.2, 0x1b1410), s * (spread + r * 0.95), ey + r * 0.7, ez - r * 0.1, 0, 0, s * -0.6)));
      head.add(noHull(sc(at(sph(r * 0.75, 0xf29a8a), s * (spread + r * 0.9), ey - r * 1.6, ez - r * 0.3), 1.2, 0.8, 0.4)));
    });
    head.add(noHull(sc(at(sph(r * 0.45, P.skinShade), 0, ey - r * 1.1, ez + r * 0.4), 1, 0.8, 0.8)));
    const mouth = new THREE.Mesh(new THREE.SphereGeometry(r * 0.8, 16, 12, 0, Math.PI * 2, Math.PI / 2, Math.PI / 2), m(0x7a2412));
    head.add(noHull(sc(at(mouth, 0, ey - r * 2.1, ez - r * 0.1), 1.2, 0.7, 0.6)));

    // Haare
    const hairMat = m(P.hair);
    head.add(sc(at(new THREE.Mesh(new THREE.SphereGeometry(0.54, 24, 18), hairMat), 0, 0.1, -0.06), 1.02, 0.9, 0.98));
    const fringe = sc(at(new THREE.Mesh(new THREE.SphereGeometry(0.4, 20, 14), hairMat), 0.08, 0.28, 0.22), 1.1, 0.45, 0.7);
    head.add(fringe);
    if (female) {
      head.add(at(new THREE.Mesh(new THREE.CapsuleGeometry(0.12, 0.42, 6, 12), hairMat), 0, -0.42, -0.5, 0.3));
      head.add(at(new THREE.Mesh(new THREE.TorusGeometry(0.09, 0.035, 8, 16), m(EXPLORER.gold)), 0, -0.12, -0.55, 1.2));
    } else {
      for (let i = 0; i < 4; i++) head.add(at(new THREE.Mesh(new THREE.ConeGeometry(0.1, 0.24, 10), hairMat), -0.24 + i * 0.16, -0.28, -0.44, -0.8));
    }

    // Entdeckerhut (Standard, weicht gekauften Kopf-Teilen); explorerHat(1.15) aus dem Entwurf
    const capParts = [];
    const hat = new THREE.Group();
    at(hat, 0, 0.46, -0.02, -0.12);
    hat.scale.setScalar(1.15);
    hat.add(cyl(0.5, 0.5, 0.05, EXPLORER.hat));
    hat.add(at(cyl(0.3, 0.36, 0.3, EXPLORER.hat), 0, 0.17, 0));
    hat.add(at(cyl(0.365, 0.365, 0.08, EXPLORER.hatBand), 0, 0.08, 0));
    head.add(hat); capParts.push(hat);

    // Rucksack (Entwurf: backpack(0.85) auf Höhe 0.78, z −0.42) mit FACT-Nadel und Aufnähern
    const backpack = new THREE.Group();
    at(backpack, 0, 0.78 - HY, -0.42);
    backpack.scale.setScalar(0.85);
    hips.add(backpack);
    const packBody = boxM(0.5, 0.56, 0.26, EXPLORER.pack);
    const packFlap = at(boxM(0.52, 0.2, 0.28, EXPLORER.packDark), 0, 0.22, -0.01);
    const packTrim = at(boxM(0.5, 0.06, 0.08, EXPLORER.vestDark), 0, 0.33, 0.05);
    backpack.add(packBody, packFlap, packTrim);
    const logo = new THREE.Group();
    at(logo, 0, 0.02, -0.16, 0, Math.PI);
    logo.scale.setScalar(0.9);
    logo.add(sph(0.12, EXPLORER.pin));
    logo.add(at(new THREE.Mesh(new THREE.ConeGeometry(0.1, 0.17, 18), m(EXPLORER.pin)), 0, -0.13, 0, Math.PI));
    logo.add(noHull(at(sph(0.05, EXPLORER.gold), 0, 0.01, 0.1)));
    backpack.add(logo);
    const patchSlots = [];
    [[-0.15, -0.15], [0.15, -0.15], [-0.15, 0.04], [0.15, 0.04]].forEach(([x, y]) => {
      const p = at(new THREE.Mesh(new THREE.CylinderGeometry(0.085, 0.085, 0.025, 18), m(0xffffff)), x, y, -0.14, Math.PI / 2);
      p.visible = false; p.userData.hullW = 0.12;
      backpack.add(p); patchSlots.push(p);
    });
    // Gurte über die Schultern
    const packStraps = [];
    [-1, 1].forEach(side => {
      const x = side * 0.17;
      const curve = new THREE.CatmullRomCurve3([
        new THREE.Vector3(x, 0.08, 0.31), new THREE.Vector3(x, 0.45, 0.31),
        new THREE.Vector3(x, 0.6, 0.0), new THREE.Vector3(x, 0.5, -0.3),
      ]);
      const strap = noHull(new THREE.Mesh(new THREE.TubeGeometry(curve, 12, 0.028, 6, false), m(EXPLORER.packDark)));
      hips.add(strap); packStraps.push(strap);
    });

    const camera = new THREE.Group(); camera.visible = false; hips.add(camera);

    const shadow = new THREE.Mesh(new THREE.CircleGeometry(0.5, 28),
      new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.2 }));
    shadow.rotation.x = -Math.PI / 2; shadow.position.y = 0.005; shadow.userData.noHull = true;
    root.add(shadow);

    addHull(THREE, hips, 0.05, explorerOutlineMat(THREE));

    root.userData = {
      hips, head, armL, armR, legL, legR, eyeL, eyeR, shadow,
      hipsY: HY, explorer: true,
      capParts, neckParts, backpack, packStraps, camera, patchSlots, hairUnderHat: [fringe],
      packMats: { body: packBody.material, flap: packFlap.material },
      scarfMats: { main: scarf.material, end: scarfEnd.material },
      palette: { shirt: P.shirt, shirtDark: P.shirtDark },
    };
    return root;
  }

  // ----------------------------------------------------------------------
  //  FACT P44c: Kiosk-Kleidung, nachgebaut nach der PWA am Stand e24d67d
  //  (`tourist-character.js:41-55`, `:777`, `:995-1176`, `:1448-1561`).
  //  Übernommen ist nur, was am Großkopf-Entdecker wirkt: Kopf-Teile, Brille,
  //  der eigens gebaute Mantel und das Umfärben von Hemd, Rucksack und Schal.
  //  Die Bauten für Rucksack, Schal und Mantel der alten Figur ruft die PWA am
  //  Entdecker nie auf (`isExplorer`), sie fehlen hier mit `roundedBox`.
  //  Kamera steht HINTER der Figur: Gesicht zeigt nach +z, der Rücken (−z)
  //  ist die Seite, die man auf der Karte sieht.
  // ----------------------------------------------------------------------

  // Kopf relativ zur alten Figur, für die Kiosk-Kopfteile (PWA :777).
  const EXPLORER_HEAD = 1.44;

  // Der Vier-Stufen-Verlauf, mit dem die PWA die Kiosk-Teile schattiert.
  function makeToonGradient(THREE) {
    const c = document.createElement('canvas');
    c.width = 4; c.height = 1;
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#555'; ctx.fillRect(0, 0, 1, 1);
    ctx.fillStyle = '#999'; ctx.fillRect(1, 0, 1, 1);
    ctx.fillStyle = '#cfcfcf'; ctx.fillRect(2, 0, 1, 1);
    ctx.fillStyle = '#ffffff'; ctx.fillRect(3, 0, 1, 1);
    const tex = new THREE.CanvasTexture(c);
    tex.minFilter = THREE.NearestFilter;
    tex.magFilter = THREE.NearestFilter;
    tex.generateMipmaps = false;
    return tex;
  }

  // Mantel für den Großkopf-Entdecker: offener Rock bis übers Knie,
  // Schulterpasse, Stehkragen, Ärmel an den Armgelenken.
  function buildExplorerCoat(THREE, item, grad) {
    const c = item.color != null ? item.color : 0x6b4a2b;
    const dk = new THREE.Color(c).multiplyScalar(0.72);
    const mat = (col, dbl) => new THREE.MeshToonMaterial({ color: col, gradientMap: grad, side: dbl ? THREE.DoubleSide : THREE.FrontSide });
    const main = new THREE.Group();
    const gap = 0.5;
    const skirt = new THREE.Mesh(new THREE.CylinderGeometry(0.33, 0.42, 0.66, 20, 1, true, gap, Math.PI * 2 - gap * 2), mat(c, true));
    skirt.position.y = 0.2;
    main.add(skirt);
    const yoke = new THREE.Mesh(new THREE.SphereGeometry(0.36, 20, 8, 0, Math.PI * 2, 0, Math.PI / 2), mat(c, true));
    yoke.position.y = 0.48; yoke.scale.set(1.05, 0.5, 1.02);
    main.add(yoke);
    const collar = new THREE.Mesh(new THREE.CylinderGeometry(0.27, 0.24, 0.12, 18, 1, true, 0.7, Math.PI * 2 - 1.4), mat(dk, true));
    collar.position.y = 0.6;
    main.add(collar);
    const belt = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.06, 0.04), mat(dk));
    belt.position.set(0, 0.16, -0.41);
    main.add(belt);
    const extras = [];
    ['armL', 'armR'].forEach((j, i) => {
      const sl = new THREE.Group();
      const side = i ? 1 : -1;
      sl.rotation.z = side * 0.45;
      const sleeve = new THREE.Mesh(new THREE.CapsuleGeometry(0.095, 0.15, 6, 12), mat(c));
      sleeve.position.y = -0.11;
      sl.add(sleeve);
      extras.push({ joint: j, obj: sl });
    });
    return { main, extras };
  }

  // Kopf-Teile und Brille. Jedes Teil ist eine eigene Gruppe am Kopfgelenk
  // und macht so jede Animation mit. Unbekanntes Modell: `null`, die Figur
  // trägt dann einfach nichts.
  function buildOutfitItem(THREE, slot, item, ctx) {
    const grad = ctx.grad;
    const col = (c) => new THREE.Color(c);
    const dk = (c, f) => col(c).multiplyScalar(f == null ? 0.72 : f);
    const lt = (c, f) => col(c).lerp(new THREE.Color(0xffffff), f == null ? 0.45 : f);
    const mat = (c, double) => new THREE.MeshToonMaterial({
      color: c, gradientMap: grad, side: double ? THREE.DoubleSide : THREE.FrontSide,
    });
    const mesh = (geom, material, x, y, z) => {
      const o = new THREE.Mesh(geom, material);
      o.position.set(x || 0, y || 0, z || 0);
      return o;
    };
    const c = item.color != null ? item.color : 0x888888;
    const g = new THREE.Group();
    g.name = 'outfit-' + slot;
    const parts = { main: g, extras: [] };

    if (slot === 'head') {
      switch (item.model) {
        case 'cap': {
          g.add(mesh(new THREE.SphereGeometry(0.385, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), mat(c), 0, 0.06, 0));
          const brim = mesh(new THREE.CylinderGeometry(0.34, 0.34, 0.035, 14, 1, false, -Math.PI / 2, Math.PI), mat(dk(c)), 0, 0.06, 0.19);
          brim.scale.set(1, 1, 1.4);
          g.add(brim);
          g.add(mesh(new THREE.SphereGeometry(0.035, 6, 5), mat(dk(c)), 0, 0.445, 0));
          // Verschluss-Bogen hinten: von der Kamera aus gut zu sehen
          const arch = mesh(new THREE.TorusGeometry(0.07, 0.016, 4, 8, Math.PI), mat(dk(c, 0.55)), 0, 0.075, -0.372);
          arch.rotation.y = Math.PI;
          g.add(arch);
          break;
        }
        case 'beanie': {
          const crown = mesh(new THREE.SphereGeometry(0.385, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2), mat(c), 0, 0.08, 0);
          crown.scale.set(1, 1.05, 1);
          g.add(crown);
          g.add(mesh(new THREE.CylinderGeometry(0.395, 0.4, 0.11, 16), mat(dk(c, 0.8)), 0, 0.09, 0));
          const ribMat = mat(dk(c, 0.62));
          const ribGeom = new THREE.BoxGeometry(0.02, 0.1, 0.015);
          for (let i = 0; i < 8; i++) {
            const a = (i / 8) * Math.PI * 2;
            const rib = mesh(ribGeom, ribMat, Math.sin(a) * 0.402, 0.09, Math.cos(a) * 0.402);
            rib.rotation.y = a;
            g.add(rib);
          }
          g.add(mesh(new THREE.SphereGeometry(0.085, 8, 6), mat(item.color2 != null ? item.color2 : lt(c, 0.6)), 0, 0.5, 0));
          break;
        }
        case 'sunhat': {
          g.add(mesh(new THREE.CylinderGeometry(0.3, 0.37, 0.24, 16), mat(c), 0, 0.24, 0));
          g.add(mesh(new THREE.CylinderGeometry(0.368, 0.375, 0.06, 16), mat(item.color2 != null ? item.color2 : dk(c, 0.5)), 0, 0.16, 0));
          const brim = mesh(new THREE.CylinderGeometry(0.66, 0.66, 0.025, 20), mat(lt(c, 0.12)), 0, 0.125, 0);
          brim.rotation.x = 0.05;
          g.add(brim);
          break;
        }
        case 'tracht': {
          g.add(mesh(new THREE.CylinderGeometry(0.24, 0.33, 0.26, 14), mat(c), 0, 0.25, 0));
          const top = mesh(new THREE.SphereGeometry(0.24, 12, 4, 0, Math.PI * 2, 0, Math.PI / 2), mat(c), 0, 0.38, 0);
          top.scale.set(1, 0.32, 1);
          g.add(top);
          g.add(mesh(new THREE.CylinderGeometry(0.47, 0.47, 0.025, 18), mat(dk(c, 0.85)), 0, 0.125, 0));
          const cord = mesh(new THREE.TorusGeometry(0.318, 0.02, 5, 20), mat(0xe9dcb8), 0, 0.165, 0);
          cord.rotation.x = Math.PI / 2;
          g.add(cord);
          // Gamsbart hinten links (zur Kamera gedreht), Spitze hell
          const a = Math.PI + 0.6;
          const tuft = new THREE.Group();
          tuft.position.set(Math.sin(a) * 0.3, 0.17, Math.cos(a) * 0.3);
          tuft.rotation.set(-0.25, 0, 0.3);
          tuft.add(mesh(new THREE.SphereGeometry(0.03, 6, 4), mat(0xc8c8c8), 0, 0, 0));
          const brush = mesh(new THREE.ConeGeometry(0.06, 0.22, 7), mat(0x3a3530), 0, 0.12, 0);
          brush.rotation.x = Math.PI;
          tuft.add(brush);
          const tip = mesh(new THREE.SphereGeometry(0.065, 7, 5), mat(0xd8cfbd), 0, 0.235, 0);
          tip.scale.set(1, 0.55, 1);
          tuft.add(tip);
          g.add(tuft);
          break;
        }
        case 'laurel': {
          const base = mesh(new THREE.TorusGeometry(0.372, 0.014, 4, 24), mat(dk(c, 0.55)), 0, 0.11, 0);
          base.rotation.x = Math.PI / 2;
          g.add(base);
          const leafGeom = new THREE.SphereGeometry(0.075, 6, 4);
          const leafA = mat(c), leafB = mat(dk(c, 0.75));
          const N = 12;
          for (let row = 0; row < 2; row++) {
            for (let i = 0; i < N; i++) {
              const a = ((i + row * 0.5) / N) * Math.PI * 2;
              const pivot = new THREE.Group();
              pivot.rotation.y = a;
              const leaf = mesh(leafGeom, row ? leafB : leafA, 0, row ? 0.13 : 0.09, 0.378);
              leaf.scale.set(1, 0.42, 0.25);
              leaf.rotation.z = row ? -0.55 : 0.55;
              pivot.add(leaf);
              g.add(pivot);
            }
          }
          break;
        }
        case 'skipper': {
          g.add(mesh(new THREE.CylinderGeometry(0.37, 0.37, 0.1, 16), mat(0x15181f), 0, 0.18, 0));
          g.add(mesh(new THREE.CylinderGeometry(0.41, 0.375, 0.14, 16), mat(c), 0, 0.3, 0));
          const visor = mesh(new THREE.CylinderGeometry(0.27, 0.27, 0.03, 12, 1, false, -Math.PI / 2, Math.PI), mat(0x0d0f14), 0, 0.15, 0.3);
          visor.scale.set(1, 1, 0.75);
          visor.rotation.x = 0.18;
          g.add(visor);
          const gold = mat(0xe0b040);
          g.add(mesh(new THREE.BoxGeometry(0.34, 0.018, 0.018), gold, 0, 0.205, 0.37));
          const btn = new THREE.SphereGeometry(0.025, 6, 4);
          g.add(mesh(btn, gold, -0.37, 0.19, 0.05));
          g.add(mesh(btn, gold, 0.37, 0.19, 0.05));
          break;
        }
        case 'tricorn': {
          const hm = mat(c, true);
          g.add(mesh(new THREE.CylinderGeometry(0.75, 0.67, 0.17, 3, 1, true), hm, 0, 0.225, 0));
          g.add(mesh(new THREE.CylinderGeometry(0.67, 0.67, 0.025, 3), hm, 0, 0.14, 0));
          const crownMat = mat(dk(c, 0.85));
          g.add(mesh(new THREE.CylinderGeometry(0.3, 0.34, 0.2, 14), crownMat, 0, 0.26, 0));
          const dome = mesh(new THREE.SphereGeometry(0.3, 12, 4, 0, Math.PI * 2, 0, Math.PI / 2), crownMat, 0, 0.36, 0);
          dome.scale.set(1, 0.35, 1);
          g.add(dome);
          const cock = mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.02, 10), mat(0xe8e0cc), -0.32, 0.25, 0.2);
          cock.rotation.set(Math.PI / 2, 0, -0.6);
          g.add(cock);
          break;
        }
        default: return null;
      }
      return parts;
    }

    if (slot === 'eyes') {
      if (item.model !== 'sunglasses') return null;
      const fz = ctx.female ? 0.365 : 0.34;
      const ex = ctx.female ? 0.392 : 0.372;
      const lens = mat(c);
      const frame = mat(dk(c, 0.6));
      const lensGeom = new THREE.CylinderGeometry(0.085, 0.085, 0.025, 12);
      [-1, 1].forEach(side => {
        const l = mesh(lensGeom, lens, side * 0.125, -0.01, fz);
        l.rotation.x = Math.PI / 2;
        l.scale.set(1.15, 1, 0.85);
        g.add(l);
        const x0 = side * 0.215, z0 = fz - 0.04, x1 = side * ex, z1 = -0.04;
        const dx = x1 - x0, dz = z1 - z0, len = Math.hypot(dx, dz);
        const arm = mesh(new THREE.BoxGeometry(0.022, 0.028, len), frame, (x0 + x1) / 2, 0.0, (z0 + z1) / 2);
        arm.rotation.y = Math.atan2(dx, dz);
        g.add(arm);
        g.add(mesh(new THREE.BoxGeometry(0.022, 0.07, 0.022), frame, x1 * 0.98, -0.035, z1 - 0.01));
      });
      g.add(mesh(new THREE.BoxGeometry(0.06, 0.022, 0.022), frame, 0, 0.02, fz + 0.005));
      // Sportband quer über den Hinterkopf: von hinten klar lesbar
      const band = mesh(new THREE.TorusGeometry(ex, 0.013, 4, 14, Math.PI), frame, 0, -0.03, -0.02);
      band.rotation.set(Math.PI / 2, 0, 0);
      g.add(band);
      return parts;
    }
    return null;
  }

  // ----------------------------------------------------------------------
  //  Animations — pure procedural, no external clips needed.
  // ----------------------------------------------------------------------
  // FACT P30: wie lange ein Jubel dauert, 1,3 s wie in der PWA.
  const CHEER_SECONDS = 1.3;

  // FACT P31: Hüfthöhe aus dem Modell (`joints.hipsY`, `8631979`), weil der
  // Großkopf-Entdecker bei 0.43 steht und nicht bei 0.95; das Winken mit dem
  // Fix aus `3c92372`.
  const ANIMATIONS = {
    idle(joints, t) {
      const { hips, head, armL, armR, legL, legR } = joints;
      const breath = Math.sin(t * 1.6) * 0.025;
      hips.position.y = (joints.hipsY || 0.95) + breath;
      hips.rotation.y = Math.sin(t * 0.6) * 0.08;
      head.rotation.y = Math.sin(t * 0.5 + 0.6) * 0.18;
      head.rotation.x = Math.sin(t * 0.4) * 0.04;
      armL.rotation.z =  0.08 + Math.sin(t * 1.6) * 0.02;
      armR.rotation.z = -0.08 - Math.sin(t * 1.6) * 0.02;
      armL.rotation.x = 0; armR.rotation.x = 0;
      legL.rotation.x = 0; legR.rotation.x = 0;
    },
    walk(joints, t) {
      const { hips, head, armL, armR, legL, legR } = joints;
      const s = t * 6;
      hips.position.y = (joints.hipsY || 0.95) + Math.abs(Math.sin(s)) * 0.04;
      hips.rotation.y = Math.sin(s) * 0.12;
      head.rotation.y = Math.sin(s * 0.5) * 0.15;
      head.rotation.x = -0.04;
      armL.rotation.x =  Math.sin(s) * 0.9;
      armR.rotation.x = -Math.sin(s) * 0.9;
      armL.rotation.z =  0.08;
      armR.rotation.z = -0.08;
      legL.rotation.x = -Math.sin(s) * 0.7;
      legR.rotation.x =  Math.sin(s) * 0.7;
    },
    // FACT P30: Jubel beim Sammeln und beim Antippen, einmalig CHEER_SECONDS.
    // Wörtlich `cheer` der PWA (tourist-character.js:1338-1356 am Stand
    // e24d67d): zwei Hüpfer, Arme im V mit Zittern, Kopf in den Nacken.
    // Zusätzlich gegenüber der PWA: Unterarme und Kopfneigung
    // zurückgesetzt, weil wave sie verstellt hinterlässt. Die feste
    // Hüfthöhe 0.95 aus P30 ist seit P31 `joints.hipsY` wie in der PWA.
    cheer(joints, t) {
      const { hips, head, armL, armR, legL, legR } = joints;
      const p = Math.min(1, Math.max(0, (t - (joints.__cheerT0 || 0)) / CHEER_SECONDS));
      const hop = p < 0.55
        ? Math.sin(Math.PI * p / 0.55) * 0.32
        : Math.sin(Math.PI * (p - 0.55) / 0.45) * 0.12;
      hips.position.y = (joints.hipsY || 0.95) + hop;
      hips.rotation.y = Math.sin(p * Math.PI * 2) * 0.15;
      head.rotation.x = -0.25 * Math.sin(Math.PI * Math.min(1, p * 1.4));
      head.rotation.y = 0;
      head.rotation.z = 0;
      const up = Math.sin(Math.PI * Math.min(1, p * 1.25));
      const wig = Math.sin(t * 22) * 0.18 * up;
      armL.rotation.z = -(0.08 + up * 1.75 + wig);
      armR.rotation.z =  (0.08 + up * 1.75 + wig);
      armL.rotation.x = 0; armR.rotation.x = 0;
      armL.userData.forearm.rotation.set(0, 0, 0);
      armR.userData.forearm.rotation.set(0, 0, 0);
      const tuck = hop > 0.05 ? 0.5 * (hop / 0.32) : 0;
      legL.rotation.x = -tuck; legR.rotation.x = -tuck;
    },
    wave(joints, t) {
      const { hips, head, armL, armR, legL, legR } = joints;
      hips.position.y = (joints.hipsY || 0.95) + Math.sin(t * 1.5) * 0.02;
      hips.rotation.y = Math.sin(t * 0.8) * 0.08;
      head.rotation.y = -0.15 + Math.sin(t * 2) * 0.06;
      head.rotation.z =  0.05;
      // Wie bei cheer: rechter Arm sitzt bei +x, also positives z = nach außen und hoch.
      // (Vorher -2.0: der Arm drehte nach innen hinter den großen Kopf, das Winken war unsichtbar.)
      armL.rotation.z = -0.08;
      armL.rotation.x =  0;
      armR.rotation.z =  2.2;
      armR.rotation.x = -0.15;
      const wave = Math.sin(t * 6) * 0.45;
      armR.userData.forearm.rotation.z = wave;
      armR.userData.forearm.rotation.x = -0.2;
      armL.userData.forearm.rotation.set(0, 0, 0);
      legL.rotation.x = 0; legR.rotation.x = 0;
    },
  };

  // Blink overlay — applied on top of any animation
  function applyBlink(joints, t) {
    const cycle = t % 4.5;
    const blinking = cycle > 4.2;
    const sy = blinking ? 0.1 : 1.2;
    joints.eyeL.scale.y = sy;
    joints.eyeR.scale.y = sy;
  }

  // ----------------------------------------------------------------------
  //  Public mount() — owns the renderer for one host element
  // ----------------------------------------------------------------------
  function mount(host, opts) {
    opts = Object.assign({
      background: 'transparent',
      animation: 'idle',
      autoRotate: false,
      gender: 'male',
      pixelRatio: Math.min(window.devicePixelRatio || 1, 2),
    }, opts || {});

    // Scene ----------------------------------------------------------
    const scene = new THREE.Scene();
    if (opts.background !== 'transparent') {
      scene.background = new THREE.Color(opts.background);
    }

    // Camera — behind the character (3rd-person back view)
    const aspect = host.clientWidth / Math.max(host.clientHeight, 1);
    const cam = new THREE.PerspectiveCamera(28, aspect, 0.1, 50);
    // FACT P31: Großkopf-Entdecker ist kleiner als die alte Figur: Kamera näher und tiefer
    cam.position.set(0, 1.75, -5.4);
    cam.lookAt(0, 1.05, 0);

    // Lights — rim (formerly back-light) is now the main key from behind
    const key = new THREE.DirectionalLight(0xfff2dc, 0.55);
    key.position.set(3, 5, 4);
    scene.add(key);

    const fill = new THREE.DirectionalLight(0xc7d6ff, 0.35);
    fill.position.set(-4, 2, 2);
    scene.add(fill);

    const rim = new THREE.DirectionalLight(0xffd6a8, 1.1);
    rim.position.set(0, 3, -4);
    scene.add(rim);

    // FACT P31: wärmeres, helleres Licht des neuen Modells (`8631979`).
    scene.add(new THREE.AmbientLight(0xffffff, 0.45));
    scene.add(new THREE.HemisphereLight(0xfff3e0, 0x9a7a5a, 0.55));

    // FACT P31: nur noch der Großkopf-Entdecker, in zwei Fassungen.
    const tourist = buildExplorer(THREE, opts.gender === 'female');
    scene.add(tourist);

    // FACT P31: Stadt-Aufnäher auf dem Rucksack. In der PWA Teil von
    // setOutfit (`outfit.patches`); hier gibt es keinen Kiosk, also ein
    // eigener Setzer. `colors` sind Zahlen 0xRRGGBB, höchstens vier; ein
    // fehlender Wert lässt den Platz leer.
    const J = tourist.userData;
    function setPatches(colors) {
      const slots = J.patchSlots || [];
      slots.forEach((p, i) => {
        const c = Array.isArray(colors) ? colors[i] : null;
        p.visible = c != null;
        if (c != null) {
          if (!p.userData.__ownMat) { p.material = p.material.clone(); p.userData.__ownMat = true; }
          p.material.color.set(c);
        }
      });
    }
    if (opts.patches) setPatches(opts.patches);

    // FACT P44c: Kiosk-Hemd. Färbt alle Hemdflächen um, die dunklere
    // Kragenfarbe wird abgeleitet. `null` heißt Originalfarbe (PWA :1435-1450).
    // Abweichung: erkannt wird über `Color.equals` statt über `getHex()`,
    // damit eine Farbraum-Umrechnung den Vergleich nicht verfehlt; und kein
    // Klonen der Materialien, weil der Entdecker jedem Mesh ein eigenes gibt
    // (die PWA klont und lässt das alte Material liegen).
    const basePal = J.palette;
    const baseShirt = new THREE.Color(basePal.shirt);
    const baseShirtDark = new THREE.Color(basePal.shirtDark);
    const shirtMeshes = [];
    tourist.traverse(o => {
      if (!o.isMesh || o.userData.__hull || !o.material || !o.material.color) return;
      if (o.material.color.equals(baseShirt)) shirtMeshes.push({ o, dark: false });
      else if (o.material.color.equals(baseShirtDark)) shirtMeshes.push({ o, dark: true });
    });
    function setShirt(color) {
      const main = color != null ? new THREE.Color(color) : baseShirt.clone();
      const dark = color != null ? main.clone().multiplyScalar(0.78) : baseShirtDark.clone();
      shirtMeshes.forEach(({ o, dark: isDark }) => o.material.color.copy(isDark ? dark : main));
    }

    // FACT P44c: Kiosk-Kleidung, outfit = { shirt, head, eyes, back, neck,
    // coat }. Kopf und Brille werden gebaut und auf den großen Kopf skaliert,
    // der Mantel ist eigens für den Entdecker gebaut, Rucksack und Schal
    // färben die eigenen Teile der Figur um.
    const outfitGrad = makeToonGradient(THREE);
    const outMat = explorerOutlineMat(THREE);
    const worn = { head: null, eyes: null, coat: null };
    const OUTFIT_JOINT = { head: 'head', eyes: 'head', coat: 'hips' };
    function fitToBody(slot, parts) {
      if (slot === 'head' || slot === 'eyes') {
        // Brille etwas schmaler als der Kopf-Faktor, sonst wirkt sie wuchtig
        parts.main.scale.multiplyScalar(slot === 'eyes' ? EXPLORER_HEAD * 0.92 : EXPLORER_HEAD);
        if (slot === 'head') parts.main.position.y += 0.06;
      }
      addHull(THREE, parts.main, 0.05, outMat);
      parts.extras.forEach(e => addHull(THREE, e.obj, 0.05, outMat));
    }
    const explorerTint = { back: null, neck: null };
    function tintExplorer(slot, it) {
      const key = it ? (it.model + '|' + it.color + '|' + it.color2) : '';
      if (explorerTint[slot] === key) return;
      explorerTint[slot] = key;
      if (slot === 'back') {
        const pm = J.packMats;
        const base = it && it.color != null ? new THREE.Color(it.color) : new THREE.Color(EXPLORER.pack);
        pm.body.color.copy(base);
        pm.flap.color.copy(it && it.color != null ? base.clone().multiplyScalar(0.72) : new THREE.Color(EXPLORER.packDark));
      } else {
        const sm = J.scarfMats;
        sm.main.color.set(it && it.color != null ? it.color : EXPLORER.scarf);
        sm.end.color.set(it && it.color2 != null ? it.color2 : (it && it.color != null ? new THREE.Color(it.color).multiplyScalar(0.8) : EXPLORER.scarfDark));
      }
    }
    // Abweichung von der PWA: die Umrisshülle teilt sich ein Material mit
    // allen Teilen. Die PWA entsorgt es mit dem ersten abgelegten Teil, und
    // three.js baut es beim nächsten Bild neu. Hier bleibt es bis dispose().
    function disposeOutfitObj(obj) {
      if (obj.parent) obj.parent.remove(obj);
      obj.traverse(o => {
        if (o.userData.__hull) return;
        if (o.geometry) o.geometry.dispose();
        if (o.material) (Array.isArray(o.material) ? o.material : [o.material]).forEach(mt => mt.dispose());
      });
    }
    function removeWorn(slot) {
      const w = worn[slot];
      if (!w) return;
      disposeOutfitObj(w.parts.main);
      w.parts.extras.forEach(e => disposeOutfitObj(e.obj));
      worn[slot] = null;
    }
    function setOutfit(outfit) {
      outfit = outfit || {};
      if (Object.prototype.hasOwnProperty.call(outfit, 'shirt')) setShirt(outfit.shirt);
      const ctx = { grad: outfitGrad, female: opts.gender === 'female' };
      ['coat', 'head', 'eyes', 'back', 'neck'].forEach(slot => {
        const it = outfit[slot] || null;
        if (slot === 'back' || slot === 'neck') { tintExplorer(slot, it); return; }
        const key = it && it.model ? (it.model + '|' + it.color + '|' + it.color2) : '';
        if (worn[slot] && worn[slot].key === key) return;
        removeWorn(slot);
        if (!key) return;
        const parts = slot === 'coat'
          ? (it.model === 'coat' ? buildExplorerCoat(THREE, it, outfitGrad) : null)
          : buildOutfitItem(THREE, slot, it, ctx);
        if (!parts) return; // unbekanntes Modell: einfach nichts tragen
        fitToBody(slot, parts);
        J[OUTFIT_JOINT[slot]].add(parts.main);
        parts.extras.forEach(e => J[e.joint].add(e.obj));
        worn[slot] = { key, parts };
      });
      // Standardhut und Haar darunter weg, sobald ein Kopf-Teil sitzt.
      (J.capParts || []).forEach(o => { o.visible = !worn.head; });
      (J.hairUnderHat || []).forEach(o => { o.visible = !worn.head; });
    }
    if (opts.outfit) setOutfit(opts.outfit);

    // Renderer -------------------------------------------------------
    const renderer = new THREE.WebGLRenderer({
      antialias: true,
      alpha: opts.background === 'transparent',
    });
    renderer.setPixelRatio(opts.pixelRatio);
    renderer.setSize(host.clientWidth, host.clientHeight, false);
    if (opts.background === 'transparent') renderer.setClearColor(0x000000, 0);
    renderer.outputColorSpace = THREE.SRGBColorSpace || THREE.sRGBEncoding;
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';
    host.appendChild(renderer.domElement);

    // Resize observer ------------------------------------------------
    const ro = new ResizeObserver(() => {
      const w = host.clientWidth, h = Math.max(host.clientHeight, 1);
      renderer.setSize(w, h, false);
      cam.aspect = w / h;
      cam.updateProjectionMatrix();
    });
    ro.observe(host);

    // Animate --------------------------------------------------------
    let current = opts.animation;
    // FACT P30: was nach dem Jubel weiterläuft.
    let afterCheer = 'idle';
    let raf = 0;
    const start = performance.now();
    let alive = true;
    // FACT P36: angehalten, solange die Karte nicht vorn oder die App im
    // Hintergrund ist (PWA screen-map.jsx:4214-4230, Akku).
    let paused = false;

    function frame() {
      if (!alive || paused) return;
      const t = (performance.now() - start) / 1000;
      if (current === 'cheer' && t - (tourist.userData.__cheerT0 || 0) > CHEER_SECONDS) {
        current = afterCheer || 'idle';
      }
      const fn = ANIMATIONS[current] || ANIMATIONS.idle;
      fn(tourist.userData, t);
      applyBlink(tourist.userData, t);
      if (opts.autoRotate) tourist.rotation.y = t * 0.3;
      // FACT P31: feste Drehung aus setYaw (`8631979`), in jedem Bild gesetzt.
      else if (opts.yaw != null) tourist.rotation.y = opts.yaw;
      renderer.render(scene, cam);
      raf = requestAnimationFrame(frame);
    }
    raf = requestAnimationFrame(frame);

    // Public API -----------------------------------------------------
    return {
      // FACT P30: `cheer` startet bei jedem Aufruf neu und merkt sich, was
      // danach weiterläuft (wie die PWA, tourist-character.js:1610-1616).
      // Abweichung: eine andere Animation während des Jubels bricht ihn nicht
      // ab, sie wird nur vorgemerkt. Ein Jubel endet nie nach einem halben
      // Hüpfer, nur weil gerade eine Ortung kam.
      play(name) {
        const next = ANIMATIONS[name] ? name : 'idle';
        if (next === 'cheer') {
          if (current !== 'cheer') afterCheer = current;
          tourist.userData.__cheerT0 = (performance.now() - start) / 1000;
          current = 'cheer';
          return;
        }
        if (current === 'cheer') { afterCheer = next; return; }
        current = next;
      },
      setRotation(yaw) { tourist.rotation.y = yaw; },
      setAutoRotate(v) { opts.autoRotate = !!v; },
      // FACT P31: feste Drehung (0 = Rücken zur Kamera wie auf der Karte,
      // Math.PI = Gesicht), wörtlich aus `8631979`.
      setYaw(v) { opts.autoRotate = false; opts.yaw = v; },
      // FACT P31: Stadt-Aufnäher, siehe setPatches oben.
      setPatches,
      // FACT P44c: Kiosk-Kleidung, siehe setOutfit oben.
      setShirt,
      setOutfit,
      // FACT P36: Bildschleife anhalten und wieder starten.
      setPaused(v) {
        const next = !!v;
        if (next === paused || !alive) return;
        paused = next;
        if (paused) {
          cancelAnimationFrame(raf);
          raf = 0;
        } else {
          raf = requestAnimationFrame(frame);
        }
      },
      get character() { return tourist; },
      get renderer() { return renderer; },
      dispose() {
        alive = false;
        cancelAnimationFrame(raf);
        ro.disconnect();
        renderer.dispose();
        if (renderer.domElement.parentNode) {
          renderer.domElement.parentNode.removeChild(renderer.domElement);
        }
        scene.traverse((obj) => {
          if (obj.geometry) obj.geometry.dispose();
          if (obj.material) {
            const mats = Array.isArray(obj.material) ? obj.material : [obj.material];
            mats.forEach((m) => {
              if (m.map) m.map.dispose();
              if (m.gradientMap) m.gradientMap.dispose();
              m.dispose();
            });
          }
        });
      },
    };
  }

  root.FactTourist = { mount, PALETTE };
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { mount, PALETTE };
  }
})(typeof window !== 'undefined' ? window : globalThis);
