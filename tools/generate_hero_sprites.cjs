// Offline sprite renderer. Run: node tools/generate_hero_sprites.cjs
// The angler is built in 3D here and baked into a directional 2D atlas.
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const W=64, H=64, S=32, E=0.35, CE=Math.sqrt(1-E*E);
const poses=['idle0','idle1','idle2','walk0','walk1','walk2','walk3',
  'run0','run1','run2','run3','aim','charge','cast0','cast1','reel0','reel1','reel2',
  'interact','sit','sit_aim','sit_charge','sit_cast0','sit_cast1','sit_reel0','sit_reel1','sit_reel2','interact_start','interact_end',
  'sit_interact_start','sit_interact','sit_interact_end'];
const C={coat:'#315b90',light:'#527fb1',dark:'#193352',trim:'#e4ae39',
  pants:'#34445e',boot:'#784626',sole:'#392519',skin:'#edb78a',
  hair:'#a95322',hairHi:'#db8434',hat:'#68401f',hatHi:'#99603a',
  scarf:'#bf282a',scarfHi:'#ed4840',leather:'#77421e',eye:'#282039',glove:'#824c27'};
const add=(a,b)=>a.map((v,i)=>v+b[i]), sub=(a,b)=>a.map((v,i)=>v-b[i]);
const mul=(a,n)=>a.map(v=>v*n), dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0);
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const norm=a=>mul(a,1/(Math.sqrt(dot(a,a))||1));
function rgb(s) { const n=parseInt(s.slice(1),16); return [n>>16&255,n>>8&255,n&255]; }
function render(dir,p,reelPhase=null,action=null) {
  const pixels=new Uint8Array(W*H*4), depth=new Float64Array(W*H).fill(-Infinity);
  const angle=dir*Math.PI/4, ca=Math.cos(angle), sa=Math.sin(angle);
  const rotate=v=>[v[0]*ca+v[2]*sa,v[1],v[2]*ca-v[0]*sa];
  const project=v=>[32+v[0]*S,60-(v[1]*CE-v[2]*E)*S,v[1]*E+v[2]*CE];
  const light=norm([-0.55,0.85,0.65]), eye=norm([0,E,CE]);
  function tri(a,b,c,col) {
    a=rotate(a); b=rotate(b); c=rotate(c);
    let n=norm(cross(sub(b,a),sub(c,a)));
    if(dot(n,eye)<0) n=mul(n,-1);
    const lum=Math.max(0,dot(n,light));
    const shade=0.62+Math.round(lum*5)/5*0.48;
    const color=rgb(col).map((v,i)=>Math.max(0,Math.min(255,Math.round(v*shade+(i===2?(1-shade)*14:0)))));
    const A=project(a), B=project(b), D=project(c);
    const den=(B[1]-D[1])*(A[0]-D[0])+(D[0]-B[0])*(A[1]-D[1]);
    if(Math.abs(den)<1e-7) return;
    const x0=Math.max(0,Math.floor(Math.min(A[0],B[0],D[0]))), x1=Math.min(W-1,Math.ceil(Math.max(A[0],B[0],D[0])));
    const y0=Math.max(0,Math.floor(Math.min(A[1],B[1],D[1]))), y1=Math.min(H-1,Math.ceil(Math.max(A[1],B[1],D[1])));
    for(let y=y0;y<=y1;y++) for(let x=x0;x<=x1;x++) {
      const u=((B[1]-D[1])*(x+.5-D[0])+(D[0]-B[0])*(y+.5-D[1]))/den;
      const v=((D[1]-A[1])*(x+.5-D[0])+(A[0]-D[0])*(y+.5-D[1]))/den, w=1-u-v;
      if(u<0||v<0||w<0) continue;
      const z=u*A[2]+v*B[2]+w*D[2], k=y*W+x;
      if(z<=depth[k]) continue;
      depth[k]=z;
      pixels.set([...color,255],k*4);
    }
  }
  function quad(a,b,c,d,col) { tri(a,b,c,col); tri(a,c,d,col); }
  function rings(rows,col,n=12) {
    for(let j=0;j<rows.length-1;j++) for(let i=0;i<n;i++) {
      const at=(r,t)=>[r[0]+Math.cos(t)*r[3],r[1],r[2]+Math.sin(t)*r[4]];
      const a=i*2*Math.PI/n,b=(i+1)*2*Math.PI/n;
      quad(at(rows[j],a),at(rows[j],b),at(rows[j+1],b),at(rows[j+1],a),col);
    }
  }
  function ball(c,r,col,n=12,m=7) {
    const rows=[];
    for(let j=0;j<=m;j++) {
      const a=-Math.PI/2+j*Math.PI/m, k=Math.max(0.001,Math.cos(a));
      rows.push([c[0],c[1]+Math.sin(a)*r[1],c[2],r[0]*k,r[2]*k]);
    }
    rings(rows,col,n);
  }
  function limb(a,b,ra,rb,col,n=8) {
    const axis=norm(sub(b,a)), u=norm(cross(axis,Math.abs(axis[1])>.9?[1,0,0]:[0,1,0])), v=cross(axis,u);
    const pt=(c,r,t)=>add(c,add(mul(u,Math.cos(t)*r),mul(v,Math.sin(t)*r)));
    for(let i=0;i<n;i++) {
      const t=i*2*Math.PI/n, q=(i+1)*2*Math.PI/n;
      quad(pt(a,ra,t),pt(a,ra,q),pt(b,rb,q),pt(b,rb,t),col);
    }
    ball(a,[ra,ra,ra],col,8,4); ball(b,[rb,rb,rb],col,8,4);
  }
  function strip(a,b,width,col) {
    const d=norm(sub(b,a)), u=mul(norm(cross(d,[0,0,1])),width*.5);
    quad(add(a,u),sub(a,u),sub(b,u),add(b,u),col);
  }
  const seated=action?action.seated:p===19||(p>=20&&p<=26)||p>=29;
  const pose=p>=29?[27,18,28][p-29]:p>=20&&p<=26?p-9:p;
  const walking=pose>=3&&pose<=10, running=pose>=7&&pose<=10;
  const phase=walking?((pose-3)%4)*Math.PI/2:0;
  const swing=walking?Math.cos(phase)*(running?.88:.53):0;
  const bob=walking?Math.abs(Math.sin(phase))*(running?.045:.025):pose===1?.018:0;
  const crouch=seated?.22:0, lean=action?(action.type==='cast'?Math.sin(action.t*Math.PI*2)*-.10:Math.sin(action.t*Math.PI)*-.045):reelPhase!==null?-.05+Math.sin(reelPhase)*.025:running?.09:pose===12?.045:pose===13?-.045:pose===14?.08:pose>=15&&pose<=17?-.05:0;
  const combat=action&&['left','right','hook','recover'].includes(action.type);
  const sideLean=combat?(action.type==='left'?-1:action.type==='right'?1:0)*(.035+.11*Math.pow(Math.sin(action.t*Math.PI),2)):0;
  const hipY=.70-crouch+bob, hipZ=0, shoulderY=1.20-crouch+bob, shoulderZ=lean;
  for(const side of [-1,1]) {
    const a=side*swing, bend=seated?1.15:walking?(running?.62:.30)*(0.55+side*Math.sin(phase)*.45):.08;
    const hip=[side*.105,hipY,hipZ];
    const knee=[side*.105,hipY-Math.cos(seated?1.15:a)*.34,Math.sin(seated?1.15:a)*.34];
    const sh=seated?-0.25:a-bend;
    const ankle=[side*.105,knee[1]-Math.cos(sh)*.30,knee[2]+Math.sin(sh)*.30];
    limb(hip,knee,.095,.075,C.pants);
    limb(knee,ankle,.078,.058,C.boot);
    const cuff=add(knee,mul(sub(ankle,knee),.17));
    limb(knee,cuff,.085,.083,C.hatHi);
    ball(add(ankle,[0,-.025,.065]),[.075,.062,.145],C.boot);
    ball(add(ankle,[0,-.069,.064]),[.079,.025,.15],C.sole);
  }
  // Split coat tails, with the opening at the front.
  for(let i=0;i<10;i++) {
    const a=.52+i*(2*Math.PI-1.04)/10, b=.52+(i+1)*(2*Math.PI-1.04)/10;
    const pt=(t,y,rx,rz,z)=>[Math.sin(t)*rx,y,Math.cos(t)*rz+z];
    const y=hipY-.26, z=-.035-(walking?.025:0);
    quad(pt(a,hipY+.10,.19,.13,0),pt(b,hipY+.10,.19,.13,0),
      pt(b,y,.28,.20,z),pt(a,y,.28,.20,z),C.coat);
    quad(pt(a,y+.035,.276,.196,z),pt(b,y+.035,.276,.196,z),
      pt(b,y,.282,.203,z),pt(a,y,.282,.203,z),C.trim);
  }
  rings([[0,hipY+.04,0,.18,.13],[sideLean*.4,hipY+.23,lean*.55,.20,.135],
    [sideLean,shoulderY,shoulderZ,.235,.145],[sideLean,shoulderY+.045,shoulderZ,.13,.105]],C.coat);
  // Shirt opening and leather cross-body straps.
  quad([-.075,shoulderY+.025,shoulderZ+.127],[.075,shoulderY+.025,shoulderZ+.127],
    [.035,hipY+.11,.14],[-.035,hipY+.11,.14],'#e4d3ae');
  for(const z of [-1,1]) {
    strip([-.18,shoulderY,shoulderZ+z*.105],[.14,hipY+.12,z*.13],.054,C.leather);
  }
  rings([[0,hipY+.055,0,.187,.137],[0,hipY+.13,0,.19,.14]],C.leather);
  ball([0,hipY+.09,.145],[.058,.045,.025],C.trim);
  for(const side of [-1,1]) {
    let armAngle=walking?-side*swing*.9:0.10, elbow=.25;
    if(pose>=11&&pose<=17) {
      armAngle=pose===12?1.75:pose===13?2.2:pose===14?1.05:1.10;
      elbow=pose>=15?.65:.25;
      if(pose>=15) armAngle+=Math.sin((pose-15)*2*Math.PI/3)*.35;
      if(reelPhase!==null) {
        armAngle=1.10+Math.sin(reelPhase+(side===1?0:Math.PI))*.27;
        elbow=.65+Math.cos(reelPhase)*.12;
      }
    }
    if(pose===18||pose===27||pose===28) {
      armAngle=side===1?(pose===27?.7:pose===28?.45:1.45):.15; elbow=.3;
    }
    if(action) {
      const smooth=t=>t*t*(3-2*t);
      const t=action.t;
      if(combat) {
        if(action.type==='hook') {
          armAngle=1.1+Math.sin(t*Math.PI)*1.15; elbow=.60;
        } else if(action.type==='recover') {
          armAngle=1.35-.30*Math.sin(t*Math.PI); elbow=.58;
        } else {
          armAngle=1.38+Math.sin(t*Math.PI*2+(side===1?0:Math.PI))*.22; elbow=.68;
        }
      } else if(action.type==='cast') {
        const keys=[1.75,2.35,2.45,1.40,0.80,0.92,1.03,1.10];
        armAngle=keys[Math.min(7,Math.round(t*7))]; elbow=0.26;
      } else {
        armAngle=0.85+1.75*smooth(Math.min(1,t*1.7));
        elbow=0.38;
      }
    }
    const shoulder=[side*.205+sideLean,shoulderY-.035,shoulderZ];
    const elbowP=add(shoulder,[side*.025,-Math.cos(armAngle)*.235,Math.sin(armAngle)*.235]);
    const wrist=add(elbowP,[0,-Math.cos(armAngle+elbow)*.205,Math.sin(armAngle+elbow)*.205]);
    limb(shoulder,elbowP,.078,.063,C.coat);
    limb(elbowP,wrist,.065,.050,C.coat);
    const cuff=add(elbowP,mul(sub(wrist,elbowP),.82));
    limb(cuff,wrist,.054,.052,C.trim);
    ball(add(wrist,[0,-.022,.01]),[.052,.066,.05],C.glove);
  }
  const head=[sideLean*.85,1.48-crouch+bob,shoulderZ+.015];
  ball(add(head,[0,.015,-.035]),[.225,.235,.21],C.hair);
  ball(add(head,[0,0,.055]),[.19,.195,.165],C.skin);
  for(const side of [-1,1]) {
    ball(add(head,[side*.185,-.015,.015]),[.045,.072,.047],C.skin,8,5);
    if(pose!==2) {
      ball(add(head,[side*.079,.015,.197]),[.036,.046,.025],C.eye,8,5);
      ball(add(head,[side*.079-.009,.030,.217]),[.012,.014,.009],'#fff0cd',6,4);
    }
    ball(add(head,[side*.157,.087,.12]),[.052,.084,.051],C.hairHi,8,5);
  }
  for(let i=0;i<4;i++)
    ball(add(head,[-.12+i*.075,.13-(i%2)*.025,.15]),[.059,.058,.05],i%2?C.hair:C.hairHi,8,5);
  const neckY=1.285-crouch+bob;
  rings([[0,neckY-.06,shoulderZ,.18,.145],[0,neckY+.045,shoulderZ,.16,.13]],C.scarf);
  ball([0,neckY,-.13+shoulderZ],[.10,.073,.08],C.scarfHi);
  const wave=walking?Math.sin(phase)*.06:0;
  quad([-.055,neckY,-.14+shoulderZ],[.065,neckY,-.14+shoulderZ],
    [.10,neckY-.11,-.42+wave],[.0,neckY-.12,-.42+wave],C.scarf);
  quad([.0,neckY-.12,-.42+wave],[.10,neckY-.11,-.42+wave],
    [.14,neckY-.20,-.60+wave],[.04,neckY-.22,-.57+wave],C.scarfHi);
  const hatY=1.64-crouch+bob;
  ball([0,hatY,shoulderZ+.015],[.375,.045,.335],C.hat,16,5);
  rings([[0,hatY,shoulderZ,.205,.18],[0,hatY+.17,shoulderZ-.025,.17,.15],
    [0,hatY+.20,shoulderZ-.025,.11,.10],[0,hatY+.20,shoulderZ-.025,.001,.001]],C.hatHi,14);
  rings([[0,hatY+.02,shoulderZ,.207,.183],[0,hatY+.065,shoulderZ-.01,.199,.177]],C.scarf,14);
  // One-pixel ink silhouette and depth creases retain a crisp sprite at game scale.
  const out=new Uint8Array(pixels);
  for(let y=1;y<H-1;y++) for(let x=1;x<W-1;x++) {
    const k=y*W+x;
    if(!pixels[k*4+3]) {
      if([-1,1,-W,W].some(d=>pixels[(k+d)*4+3])) out.set([39,24,31,255],k*4);
    } else {
      const crease=[-1,1,-W,W].some(d=>Number.isFinite(depth[k+d])&&depth[k+d]-depth[k]>.19);
      if(crease) for(let c=0;c<3;c++) out[k*4+c]=Math.round(out[k*4+c]*.75);
    }
  }
  return out;
}
function crc32(b) {
  let c=0xffffffff;
  for(const v of b) { c^=v; for(let j=0;j<8;j++) c=(c>>>1)^((c&1)?0xedb88320:0); }
  return (c^0xffffffff)>>>0;
}
function chunk(type,data) {
  const name=Buffer.from(type), len=Buffer.alloc(4), crc=Buffer.alloc(4);
  len.writeUInt32BE(data.length); crc.writeUInt32BE(crc32(Buffer.concat([name,data])));
  return Buffer.concat([len,name,data,crc]);
}
const fishingOnly=process.argv.includes('--fishing');
const actionsOnly=process.argv.includes('--actions');
const combatOnly=process.argv.includes('--combat')||process.argv.includes('--boat-combat');
const boatCombat=process.argv.includes('--boat-combat');
const cols=actionsOnly||fishingOnly||combatOnly?8:poses.length, rows=combatOnly?32:actionsOnly?32:fishingOnly?16:8;
const width=128*cols,height=128*rows,raw=Buffer.alloc((width*4+1)*height);
for(let d=0;d<rows;d++) for(let p=0;p<cols;p++) {
  const frame=combatOnly?render(d%8,15,null,{type:['left','right','hook','recover'][Math.floor(d/8)],seated:boatCombat,t:p/7}):
    actionsOnly?render(d%8,d<16?13:18,null,{type:d<16?'cast':'catch',seated:Math.floor(d/8)%2===1,t:p/7}):
    fishingOnly?render(d%8,d<8?15:24,p*Math.PI*2/8):render(d,p);
  for(let y=0;y<128;y++) for(let x=0;x<128;x++) {
    const src=(Math.floor(y/2)*W+Math.floor(x/2))*4;
    const dst=(d*128+y)*(width*4+1)+1+(p*128+x)*4;
    raw.set(frame.subarray(src,src+4),dst);
  }
}
const ihdr=Buffer.alloc(13); ihdr.writeUInt32BE(width); ihdr.writeUInt32BE(height,4); ihdr[8]=8; ihdr[9]=6;
const png=Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ihdr),
  chunk('IDAT',zlib.deflateSync(raw,{level:9})),chunk('IEND',Buffer.alloc(0))]);
const dest=path.join(__dirname,'../assets/characters'); fs.mkdirSync(dest,{recursive:true});
fs.writeFileSync(path.join(dest,combatOnly?(boatCombat?'angler_boat_fight.png':'angler_fight.png'):actionsOnly?'angler_actions.png':fishingOnly?'angler_fishing.png':'angler_directions.png'),png);
console.log('Exported '+width+'x'+height+' directional atlas');
