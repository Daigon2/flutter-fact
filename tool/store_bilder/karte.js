// Stadt im Kartenstil der App. Blickwinkel wie im Drohnenbild: volle Bildfläche 5760x3240, Horizont bei 412, Ausschnitt ab -600.
// Aufruf: karte.html#stadt,1920 oder #turm,2200. Die Zahl ist die Höhe der gerenderten Fläche.
const [WAS,HOCH]=location.hash.slice(1).split(','),NUR=WAS==='turm',W=5400,H=+HOCH,F=3753,TH=Math.atan(1208/F),CH=100;
let sd=7;const R=()=>{sd=(sd*16807)%2147483647;return sd/2147483647},rr=(a,b)=>a+(b-a)*R();
const sc=new THREE.Scene(),cam=new THREE.PerspectiveCamera(2*Math.atan(1620/F)*180/Math.PI,5760/3240,1,20000);
cam.position.set(0,CH,0);cam.rotation.set(-TH,0,0);cam.setViewOffset(5760,3240,0,-600,W,H);cam.updateProjectionMatrix();cam.updateMatrixWorld();
const ray=(X,Y)=>{const v=new THREE.Vector3((X-2880)/F,-((Y-600)-1620)/F,-1).normalize();return v.applyEuler(cam.rotation)};
const boden=(X,Y,h=0)=>{const v=ray(X,Y),t=(h-CH)/v.y;return new THREE.Vector3(v.x*t,h,v.z*t)};
const bei=(X,Y,d)=>{const v=ray(X,Y),t=-d/v.z;return new THREE.Vector3(v.x*t,CH+v.y*t,-d)};
const M=(c,o={})=>new THREE.MeshLambertMaterial(Object.assign({color:c},o));
sc.add(new THREE.HemisphereLight(0xffffff,0xf3e6cc,1.95));
const sun=new THREE.DirectionalLight(0xfff2de,1.9);sun.position.set(-520,620,60);sun.target.position.set(100,0,-900);sc.add(sun,sun.target);
if(!NUR){sc.background=null;sc.fog=new THREE.Fog(0xfdf5e8,900,3400);
 sun.castShadow=true;sun.shadow.mapSize.set(4096,4096);Object.assign(sun.shadow.camera,{left:-1100,right:1100,top:900,bottom:-1100,near:10,far:3000});sun.shadow.bias=-.0006;sun.shadow.normalBias=.6;sun.shadow.radius=3}
// ---- Geometrie sammeln
const G={};function tri(k,a,b,c){(G[k]=G[k]||[]).push(...a,...b,...c)}
function prisma(k,ks,p,y0,y1,loch){const n=p.length;for(let i=0;i<n;i++){const a=p[i],b=p[(i+1)%n];tri(ks,[a[0],y0,a[1]],[b[0],y0,b[1]],[b[0],y1,b[1]]);tri(ks,[a[0],y0,a[1]],[b[0],y1,b[1]],[a[0],y1,a[1]]);
  if(loch){const c=loch[i],d=loch[(i+1)%n];tri(k,[a[0],y1,a[1]],[b[0],y1,b[1]],[d[0],y1,d[1]]);tri(k,[a[0],y1,a[1]],[d[0],y1,d[1]],[c[0],y1,c[1]]);tri(ks,[d[0],y0,d[1]],[c[0],y0,c[1]],[c[0],y1,c[1]]);tri(ks,[d[0],y0,d[1]],[c[0],y1,c[1]],[d[0],y1,d[1]])}}
 if(!loch)for(let i=1;i<n-1;i++)tri(k,[p[0][0],y1,p[0][1]],[p[i][0],y1,p[i][1]],[p[i+1][0],y1,p[i+1][1]])}
const ein=(p,d)=>{const cx=p.reduce((s,q)=>s+q[0],0)/p.length,cy=p.reduce((s,q)=>s+q[1],0)/p.length;return p.map(q=>{const dx=q[0]-cx,dy=q[1]-cy,l=Math.hypot(dx,dy),f=Math.max(.05,(l-d*1.41)/l);return [cx+dx*f,cy+dy*f]})};
const lerp=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t];
if(!NUR){
 const b0=boden(905,1290),b1=boden(918,2100),rot=-.2,cs=Math.cos(rot),sn=Math.sin(rot);
 const dist=(x,z,a,b)=>{const vx=b.x-a.x,vz=b.z-a.z,t=Math.max(0,Math.min(1,((x-a.x)*vx+(z-a.z)*vz)/(vx*vx+vz*vz)));return Math.hypot(x-a.x-vx*t,z-a.z-vz*t)};
 const fluss=(x)=>-1080-Math.sin(x/420)*90-x*.14;            // Isar
 const kirche=bei(3300,1700,372),theater=boden(625,1850),fig=boden(230,1900);
 const cell=66,pt=(i,j)=>{sd=((i+700)*7919+(j+900)*104729+13)%2147483647||1;R();const x=i*cell+rr(-13,13),z=-j*cell+rr(-13,13);return [x*cs-z*sn,x*sn+z*cs-150]};
 for(let j=-20;j<90;j++)for(let i=-60;i<=60;i++){
  let p=[pt(i,j),pt(i+1,j),pt(i+1,j+1),pt(i,j+1)];const cx=(p[0][0]+p[2][0])/2,cz=(p[0][1]+p[2][1])/2;
  if(cz>-250||cz<-4200||Math.abs(cx)>-cz*.86+140)continue;
  sd=((i+300)*48271+(j+100)*9973)%2147483647||1;R();R();
  if(dist(cx,cz,b0,b1)<44)continue;if(Math.abs(cz-fluss(cx))<72)continue;
  if(Math.hypot(cx-kirche.x+16,cz-kirche.z)<58)continue;if(Math.hypot(cx-theater.x,cz-theater.z-6)<52)continue;if(Math.hypot(cx-fig.x,cz-fig.z)<44)continue;
  prisma('rand','rand',ein(p,5.2),0,.35);const q=ein(p,6.4),art=R();
  if(art<.17){prisma('park','park',q,0,.5);const n=4+R()*9|0;for(let k=0;k<n;k++){const a=lerp(lerp(q[0],q[1],rr(.14,.86)),lerp(q[3],q[2],rr(.14,.86)),rr(.14,.86)),r=rr(2.6,4.6),h=rr(6,10);
    const s=[...Array(7)].map((_,m)=>[a[0]+Math.cos(m/7*6.283)*r,a[1]+Math.sin(m/7*6.283)*r]);for(let m=0;m<7;m++){const u=s[m],v=s[(m+1)%7],t=[a[0],h*1.25,a[1]];tri('baum',[u[0],h*.45,u[1]],[v[0],h*.45,v[1]],t);tri('baum',[u[0],h*.45,u[1]],[a[0],1,a[1]],[v[0],h*.45,v[1]])}}continue}
  prisma('hof','hof',q,0,.6);const h=rr(8,15);
  if(art<.62){prisma('dach','wand',ein(p,8),0,h,ein(p,8+rr(9,13)))}
  else{const u=ein(p,8),a=rr(.36,.64),b=rr(.36,.64),g=.05,Q=(s,t)=>lerp(lerp(u[0],u[1],s),lerp(u[3],u[2],s),t);
   for(const [s0,s1,t0,t1] of [[0,a-g,0,b-g],[a+g,1,0,b-g],[0,a-g,b+g,1],[a+g,1,b+g,1]])if(R()>.1)prisma(R()<.12?'rot':'dach','wand',[Q(s0,t0),Q(s1,t0),Q(s1,t1),Q(s0,t1)],0,h*rr(.65,1.25))}
 }
 const far=new THREE.Mesh(new THREE.PlaneGeometry(24000,14000),M(0xfffcf4));far.rotation.x=-Math.PI/2;far.position.z=-6000;far.receiveShadow=true;sc.add(far);
 for(let x=-3200;x<3200;x+=40){for(const [k,w,y] of [['ufer',56,.2],['fluss',46,.45]])prisma(k,k,[[x,fluss(x)-w],[x+40,fluss(x+40)-w],[x+40,fluss(x+40)+w],[x,fluss(x)+w]],0,y)}
 // Boulevard mit Baumreihe
 const dx=b1.x-b0.x,dz=b1.z-b0.z,L=Math.hypot(dx,dz),ux=dx/L,uz=dz/L,B=(t,s)=>[b0.x+ux*t-uz*s,b0.z+uz*t+ux*s];
 prisma('rand','rand',[B(-60,-15),B(-60,15),B(L,15),B(L,-15)],0,.7);prisma('strasse','strasse',[B(-60,-12.6),B(-60,12.6),B(L,12.6),B(L,-12.6)],0,.9);
 for(let t=0;t<L;t+=15)for(const s of [-20,20]){const a=B(t,s),r=3.4,sN=[...Array(7)].map((_,m)=>[a[0]+Math.cos(m/7*6.283)*r,a[1]+Math.sin(m/7*6.283)*r]);for(let m=0;m<7;m++){const u=sN[m],v=sN[(m+1)%7];tri('baum',[u[0],3.4,u[1]],[v[0],3.4,v[1]],[a[0],10,a[1]]);tri('baum',[u[0],3.4,u[1]],[a[0],1,a[1]],[v[0],3.4,v[1]])}}
 const C={rand:0xe6d29a,park:0xa4dd7c,hof:0xb9e08f,dach:0xf6f7e6,wand:0xdfe6cb,rot:0xf0a183,baum:0x7fbf62,ufer:0xe6d29a,fluss:0x7cc6f0,strasse:0xfffef9};
 for(const k in G){const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(G[k],3));g.computeVertexNormals();const m=new THREE.Mesh(g,M(C[k],{side:THREE.DoubleSide,flatShading:true}));m.castShadow=!/rand|hof|park|ufer|fluss|strasse/.test(k);m.receiveShadow=true;sc.add(m)}
 // Theater mit Giebel, am Ende des Boulevards ein Palast
 const kasten=(x,z,w,h,d,c,dy=0)=>{const m=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),M(c));m.position.set(x,h/2+dy,z);m.castShadow=m.receiveShadow=true;sc.add(m);return m};
 const giebel=(x,y,z,w,h,d,c)=>{const s=new THREE.Shape();s.moveTo(-w/2,0);s.lineTo(w/2,0);s.lineTo(0,h);const m=new THREE.Mesh(new THREE.ExtrudeGeometry(s,{depth:d,bevelEnabled:false}),M(c));m.position.set(x,y,z);m.castShadow=m.receiveShadow=true;sc.add(m)};
 {const x=theater.x,z=theater.z-8;kasten(x,z-10,66,15,44,0xf3e6cb);kasten(x,z-14,40,27,34,0xf7ecd4);giebel(x,27,z-31,44,8,36,0x9cc7ae);for(let i=-3.5;i<=3.5;i++)kasten(x+i*5,z+16,1.7,13,1.7,0xfffaf0);kasten(x,z+14,42,1.6,9,0xfffaf0,13);giebel(x,14.6,z+9,42,6.4,9.5,0xf3e6cb);kasten(x,z+17,46,1.2,16,0xefe0c0)}
 {const e=boden(905,1286);kasten(e.x,e.z-20,250,30,26,0xf0b98a);kasten(e.x,e.z-16,56,46,30,0xf3c79c);kasten(e.x-125,e.z-18,26,42,32,0xf3c79c);kasten(e.x+125,e.z-18,26,42,32,0xf3c79c)}
}
// ---- Frauenkirche
function turm(X,d,w,yT,g){const o=new THREE.Group(),b=bei(X,1375,d),k=w/16;o.position.set(b.x,0,b.z);o.rotation.y=.42;const top=yT,ks=top-12*k,Z=0xb9654f,W2=0xf4e6d2;
 const add=(ge,c,y,q={})=>{const m=new THREE.Mesh(ge,M(c,q));m.position.y=y;m.castShadow=m.receiveShadow=true;o.add(m);return m};
 const ub=ks*.4;add(new THREE.BoxGeometry(w*1.12,ks-ub,w*1.12),Z,(ks-ub)/2);add(new THREE.CylinderGeometry(w*.6,w*.6,ub,8),Z,ks-ub/2).rotation.y=Math.PI/8;
 for(const y of [ks-ub,ks-ub-9*k,ks-ub-19*k,ks-ub-29*k])add(new THREE.BoxGeometry(w*1.2,1.3*k,w*1.2),W2,y);
 for(const [y,h,r] of [[ks-.6*k,1.6,.67],[ks-5.4*k,1.6,.635]])add(new THREE.CylinderGeometry(w*r,w*r,h*k,8),W2,y).rotation.y=Math.PI/8;
 // Haube
 const pr=[[.60,0],[.665,.1],[.69,.24],[.67,.4],[.6,.56],[.47,.7],[.3,.81],[.13,.88],[.05,.93],[0,.95]].map(([r,y])=>new THREE.Vector2(r*w,y*15*k));
 add(new THREE.LatheGeometry(pr,56),0x79b59c,ks);for(let i=0;i<24;i++){const a=i/24*6.283,pts=pr.slice(0,8).map(v=>new THREE.Vector3(Math.cos(a)*v.x*1.006,v.y,Math.sin(a)*v.x*1.006));add(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts),14,.13*k,5),0x5f9b83,ks)}
 add(new THREE.CylinderGeometry(.18*k,.3*k,2.6*k,8),0x5f9b83,ks+15*k);add(new THREE.SphereGeometry(.95*k,20,14),0xf5c518,ks+16.4*k);
 // Fenster und Uhren auf den sichtbaren Seiten
 for(let s=0;s<8;s++){const a=s*Math.PI/4,r=w*.557,p=new THREE.Group();p.rotation.y=a;o.add(p);const m=(ge,c,x,y,z)=>{const q=new THREE.Mesh(ge,M(c));q.position.set(x,y,z);p.add(q)};
  for(const x of [-.13,.13])m(new THREE.BoxGeometry(1.1*k,2.1*k,.5),0x4a2c26,x*w,ks-3*k,r);
  if(s%2===0){m(new THREE.BoxGeometry(2.7*k,8*k,.4),W2,0,ks-ub+7.2*k,r);m(new THREE.BoxGeometry(1.9*k,7.2*k,.7),0x4a2c26,0,ks-ub+7.2*k,r);
   const c=document.createElement('canvas');c.width=c.height=256;const x=c.getContext('2d');x.translate(128,128);x.fillStyle='#fff8ea';x.beginPath();x.arc(0,0,124,0,7);x.fill();x.fillStyle='#2a201a';x.beginPath();x.arc(0,0,72,0,7);x.fill();x.strokeStyle='#2a201a';x.lineWidth=12;for(let i=0;i<12;i++){x.rotate(Math.PI/6);x.beginPath();x.moveTo(0,-88);x.lineTo(0,-112);x.stroke()}x.strokeStyle='#f5c518';x.lineCap='round';x.lineWidth=13;x.beginPath();x.moveTo(0,0);x.lineTo(34,30);x.moveTo(0,0);x.lineTo(20,-58);x.stroke();
   const t=new THREE.CanvasTexture(c);t.colorSpace=THREE.SRGBColorSpace;t.anisotropy=8;const q=new THREE.Mesh(new THREE.CircleGeometry(3.6*k,48),new THREE.MeshLambertMaterial({map:t}));q.position.set(0,ks-ub-4.7*k,w*.575);p.add(q);
   for(const x of [-.36,-.12,.12,.36])m(new THREE.BoxGeometry(.7*k,46*k,.5),0xa4553f,x*w,ks-ub-33*k,w*.565)}}
 g.add(o);return o}
const K=new THREE.Group();if(NUR)sc.add(K);
const yl=bei(3440,1385,345).y,yr=bei(3650,1360,362).y;turm(3440,345,15.6,yl,K);turm(3652,362,15.6,yr,K);
if(!NUR){const b=bei(3440,1375,345),s=new THREE.Shape();s.moveTo(-15,0);s.lineTo(-15,22);s.lineTo(0,40);s.lineTo(15,22);s.lineTo(15,0);const g=new THREE.Group();g.position.set(b.x+4,0,b.z-14);g.rotation.y=.42-Math.PI/2;
 const m=new THREE.Mesh(new THREE.ExtrudeGeometry(s,{depth:86,bevelEnabled:false}),[M(0xc97a62),M(0xc97a62)]);g.add(m);for(const q of [-1,1]){const p=new THREE.Mesh(new THREE.BoxGeometry(24.4,1.2,89),M(0xcf5a3c));p.position.set(q*7.6,31.4,43);p.rotation.z=-q*.876;p.castShadow=true;g.add(p)}m.castShadow=true;sc.add(g)}
// In Kacheln rendern und auf eine 2D-Fläche legen, das hält der Software-Renderer aus
const TW=1350,re=new THREE.WebGLRenderer({antialias:true,alpha:true,preserveDrawingBuffer:true}),aus=document.createElement('canvas');aus.width=W*1.5;aus.height=H*1.5;aus.style.cssText=`width:${W}px;height:${H}px`;document.body.appendChild(aus);const cx2=aus.getContext('2d');
re.shadowMap.enabled=true;re.shadowMap.type=THREE.PCFSoftShadowMap;re.setPixelRatio(1);re.setSize(TW*1.5,H*1.5);re.setClearColor(0,0);
for(let i=0;i<4;i++){cam.setViewOffset(5760,3240,i*TW,-600,TW,H);cam.updateProjectionMatrix();re.render(sc,cam);cx2.drawImage(re.domElement,i*TW*1.5,0)}
