// Run with Node 22+ after cloning Sculta. Coordinates in Sculta's Z-up metres.
// +X is east, -Y faces the audience. Keep each moving assembly in its own GLB.
import {emit} from './sculta_mesh.mjs';
const ink='172335', jade='17615e', night='102635', teal='108587', copper='*b56636', gold='*f2b14b', brass='*d08836', cream='ffe2a3', paper='ffefce', lamp='!ffce46';
const red='b83627', crimson='82261f', wood='854233', dark='46272a', iron='*384555', roof='264457', blue='1845b9', black='211724';
const f=n=>Number(n.toFixed(5));
const vec=a=>'('+a.map(f).join(',')+')';
const path=points=>'['+points.map(vec).join(',')+']';
let lines=[];
function part(shape,at,color,rotation) {
  const finish=color[0]==='*'?'metal':color[0]==='!'?'light':'paint';
  const c=color.slice(-6), rgb=c.match(/../g).map(s=>parseInt(s,16)/255);
  const rot=rotation?' | rot'+vec(rotation):'';
  lines.push('p'+lines.length+' = '+shape+rot+' | move'+vec(at)+' | mat("'+finish+'_'+c+'",color='+vec(rgb)+')');
}

const box=(p,s,c,b=0,r)=>part('box'+vec(s)+(b?' | bevel(all,'+b+')':''),p,c,r);
const cyl=(p,r,h,c,n=16,rot)=>part('cyl('+[r,h]+',segs='+n+')',p,c,rot);
const taper=(p,r,t,h,c,n=12,rot)=>part('cone('+[r,t,h]+',segs='+n+')',p,c,rot);
const ball=(p,s,c,n=12,rot)=>part('sphere(1,segs='+n+',rings='+Math.max(5,n/2)+') | scale'+vec(s),p,c,rot);
const hoop=(p,R,r,c,rot,n=32)=>part('torus('+R+','+r+',segs='+n+',rings=6)',p,c,rot);
const rod=(points,r,c)=>part('tube('+path(points)+',r='+r+',segs=8)',[0,0,0],c);
const profile=(p,points,d,c)=>part('extrude2d('+path(points)+','+(-d/2)+','+d/2+')',p,c,[90,0,0]);
const lathe=(p,points,c,n=24,r)=>part('revolve('+path(points)+',segs='+n+')',p,c,r);
const save=async name=>{await emit(name,lines);lines=[]};
const both=[-1,1], vertical=[90,0,0];
function radial(count,fn) {
  for(let i=0;i<count;i++){const a=2*Math.PI*i/count;fn(Math.cos(a),Math.sin(a),360*i/count,i)}
}
function lampion(x,y,z,s=1) {
  ball([x,y,z],[.13*s,.13*s,.2*s],'e33b1a');
  cyl([x,y,z],.135*s,.071*s,lamp,12);
  for(const k of both) cyl([x,y,z+k*.182*s],.09*s,.062*s,brass,8);
}
function roofline(x,y,z,w,d,h,c=roof) {
  const rim=[[-w*.55,.16*h],[-w*.48,0],[w*.48,0],[w*.55,.16*h],[w*.35,.35*h],[0,h],[-w*.35,.35*h]];
  profile([x,y,z],rim,d,c);
  for(const k of both) {
    rod([[-.55,.16],[-.48,0],[.48,0],[.55,.16]].map(([u,v])=>[x+u*w,y+k*d*.5,z+v*h]),.045,brass);
    for(let i=-2;i<=2;i++) rod([[0,1],[.35,.35],[.55,.16]].map(([u,v])=>[x+k*u*w,y+i*d*.22,z+v*h]),.036,ink);
  }
  cyl([x,y,z+h],.066,d+.14,brass,10,vertical);
}
function shop(x,y,z,w=2,d=1.55,h=1.22,c=paper,top=roof) {
  box([x,y,z+h*.5],[w,d,h],c,.035);
  for(const k of both) {
    box([x,y,z+(k>0?h:0)],[w+.12,d+.10,.15],wood,.025);
    for(const t of both) box([x+k*w*.48,y+t*d*.495,z+h*.5],[.104,.11,h],crimson);
    box([x+k*w*.31,y-d*.51,z+h*.58],[w*.235,.065,h*.48],ink);
    for(const j of both) box([x+k*w*.31+j*w*.05,y-d*.54,z+h*.58],[w*.073,.044,h*.32],lamp);
    box([x+k*w*.504,y,z+h*.58],[.07,d*.6,h*.38],dark);
    for(let j=-1;j<=1;j++) box([x+k*w*.525,y+d*j*.157,z+h*.58],[.05,d*.119,h*.275],lamp);
  }
  box([x,y-d*.51,z+h*.39],[w*.25,.1,h*.78],dark);
  box([x,y-d*.54,z+h*.79],[w*.37,.12,.16],red);
  roofline(x,y,z+h+.04,w*1.1,d*1.24,w*.26,top);
}
shop(0,0,0); lampion(.68,-.99,.93); lampion(-.68,-.99,.93);
await save("teahouse");
shop(0,0,0,2.64,2,1.5,'d09d62',red);
shop(0,.12,1.7,1.65,1.45,1.15,cream,teal);
for(let i=-3;i<=3;i++) box([i*.35,-1.31,1.03],[.35,.84,.10],i%2?cream:'c93f2b',0,[17,0,0]);
for(const k of both) {
  cyl([k*1.16,-1.6,.48],.046,.96,dark,8);
  lampion(k*.87,-1.66,.79,1.06);
}
await save("bazaar");
for (let i=0;i<3;i++) {
  const w=1.8-i*.34,z=i*1.07;
  taper([0,0,z+.57],w*.52,w*.48,1.32,i===2?lamp:red,8);
  cyl([0,0,z+.1],w*.63,.18,brass,8);
  for(let j=0;j<8;j++) {
    const a=(j+.5)*Math.PI/4;
    cyl([Math.cos(a)*w*.51,Math.sin(a)*w*.51,z+.55],.06,.9,ink,8);
  }
  lathe([0,0,z+1],[[0,0],[w*.79,0],[w*.91,.14],[w*.62,.21],[w*.24,.55],[0,.69]],roof,8);
  cyl([0,0,z+1.025],w*.85,.075,gold,8);
}
taper([0,0,4],.14,.03,.82,gold,12);ball([0,0,4.08],[.17,.17,.17],lamp);
await save("pagoda");

for (const [file,hue] of [['pine','137666'],['plum','e3584d']]) {
  taper([0,0,.65],.145,.08,1.3,dark,7);
  if(file==='plum') {
    for(let i=-1;i<=1;i++) {
      rod([[0,0,.45],[i*.34,-.05,.89],[i*.58,0,1.14]],.065,dark);
      ball([i*.56,0,1.22+(1-Math.abs(i))*.39],[.64,.54,.53],i===-1?'c33238':hue,8);
      ball([i*.55,-.15,1.49+(1-Math.abs(i))*.39],[.4,.37,.36],'ff9472',8);
    }
  } else for(let i=0;i<3;i++) taper([0,0,.99+i*.44],.69-.116*i,.03,1.11,[jade,hue,'4d9960'][i],8);
  await save(file);
}
for(const [i,col] of ['654643','38645e','443842','6c749f'].entries()) {
  taper([0,0,-1.68],.76,1,3.14,col,9);
  taper([0,0,-.12],1,.94,.23,['ac6947','658857','773f31','afa4bc'][i],9);
  taper([0,0,-3.71],.18,.78,1.12,col,9);
  for(let j=0;j<5;j++) {
    let a=1.25*j;
    taper([.84*Math.cos(a),.84*Math.sin(a),-1.04-.27*(j%3)],.13,.23,1.68,col,6);
  }
  await save("karst"+i);
}
box([0,0,-.124],[1,1,.24],'a8643c',.035);
box([0,0,-.31],[.64,.85,.21],dark);
for (const i of both) cyl([i*.38,0,0],.042,.025,brass,8);
await save("boardwalk");
cyl([0,0,-.82],.1,1.64,wood,8);
for(const z of [-.24,-.42,-1.52]) cyl([0,0,z],.116,.082,brass,8);
await save("pier");
cyl([0,0,.61],.045,1.22,dark,8);
cyl([0,0,.13],.125,.25,brass,8);
taper([0,0,1.49],.17,.03,.16,iron,8);
cyl([0,0,1.28],.128,.26,lamp,8);
for(const k of both)cyl([0,0,1.28+k*.124],.155,.052,gold,8);
await save("lightpost");
profile([0,0,.32],[[-1.74,.4],[-1.43,-.23],[.97,-.29],[1.7,.36],[.68,.17],[-.9,.17]],.77,wood);
profile([0,-.402,.33],[[-1.68,.35],[-1.6,.20],[.97,.06],[1.68,.31],[.18,.16]],.035,gold);
box([-.24,0,.64],[1.16,.73,.33],teal,.06);
roofline(-.23,0,.83,1.21,.87,.38,red);
cyl([.59,0,1.17],.044,2.09,dark,8);
profile([.6,0,1.61],[[0,-.63],[.92,-.55],[.67,-.08],[0,.52]],.044,cream);
lampion(-1.1,0,.79);
await save("junk_body");

// The tide gate opens onto a walkable gap between the two cast-iron cheeks.
for(const k of both) {
  box([k*1.97,0,1.24],[.96,2.42,2.48],iron,.14);
  for (const z of [.25,1.94])box([k*1.97,0,z],[1.12,2.64,.28],copper,.06);
  cyl([k*1.97,0,2.46],.57,.28,gold);
  box([k*1.97,-1.29,1.14],[.25,.22,1.54],red,.04,[0,0,k*9]);
  rod([[k*2.32,-1.35,.24],[k*2.32,-1.35,2.48],[k*1.97,-1.35,2.93],[k*1.18,-1.35,3.26]],.11,brass);
  cyl([k*1.66,-1.31,2.71],.35,.21,dark,20,vertical);
  cyl([k*1.66,-1.44,2.71],.24,.11,lamp,20,vertical);
}
const arch=[[-2.55,2.1],[-2.37,2.86],[-1.6,3.45],[-.84,3.68],[0,3.77],[.84,3.68],[1.6,3.45],[2.37,2.86],[2.55,2.1],[1.4,1.8],[.99,2.28],[0,2.45],[-.99,2.28],[-1.4,1.8]];
profile([0,0,0],arch,2.5,'25536a');
rod(arch.slice(0,9).map(([x,z])=>[x,-1.28,z]),.085,gold);
for(let i=-4;i<=4;i++) taper([i*.31,-1.13,2.32-.022*i*i],.018,.136,.54,cream,7);
box([0,-1.27,2.91],[1.88,.15,.44],crimson,.05);
for(let i=-3;i<=3;i++) box([i*.24,-1.37,2.91],[.12,.04,.31],gold,0,[0,18,0]);
for(let i=-1;i<=1;i++){
  cyl([i*.63,.47,3.78],.22,.96,iron,12);
  cyl([i*.63,.47,4.23],.27,.15,copper,12);
}
await save("whale_gate");

// A pair of glazed conservatories with horizontal ribs and brass mullions.
for (const k of both){
  const x=k*1.12;
  cyl([x,0,1.18],1.09,2.36,'258b86',16);
  ball([x,0,2.34],[1.09,1.09,1.57],'54d3b9',16);
  for(const h of [.32,1.05,1.92,2.4,3.07,3.56])
    cyl([x,0,h],h<2.5?1.13:h<3.3?1.01:.71,.085,brass);
  radial(12,(u,v)=>{
    const dome=[[1.09,0],[1.09,2.35],[1.006,2.95],[.77,3.45],[.426,3.8],[.07,3.95]];
    rod(dome.map(([r,h])=>[x+u*r,v*r,h]),.043,gold);
  });
  cyl([x,0,3.98],.18,.24,copper);
  taper([x,0,4.38],.083,.015,.66,gold);
}
box([0,-.88,.95],[1.59,1.42,1.90],cream,.055);
roofline(0,-.91,1.94,1.85,1.66,.48,teal);
box([0,-1.615,.57],[.73,.13,1.15],night,.055);
cyl([0,-1.68,1.62],.4,.1,gold,24,vertical);
cyl([0,-1.75,1.62],.335,.1,paper,24,vertical);
for(const a of [0,90]) box([0,-1.84,1.62],[.14,.08,.51],red,0,[0,a,0]);
await save("conservatory");

taper([0,0,1.37],2.15,1.77,2.74,crimson,12);
for(const h of [.2,1.92,2.52])cyl([0,0,h],2.22-.12*h,.22,copper,12);
radial(14,(u,v,a)=>{
  cyl([1.98*u,1.98*v,1.2],.124,1.92,gold,8);
  box([1.93*u,1.93*v,1.2],[.08,.41,1.10],lamp,.03,[0,0,a+13]);
});
taper([0,0,2.92],2.77,.66,1.18,roof,12);
cyl([0,0,3.72],.43,1.62,brass);
for(const z of [3.55,4.09,4.41])cyl([0,0,z],.59,.12,gold);
await save("mint");

box([0,0,0],[7.43,.33,.29],brass,.04);
for(const k of both) {
  box([k*1.71,0,.18],[3.58,.17,.088],gold,0,[0,k*4,0]);
  const x=k*3.2;
  ball([x,0,0],[.24,.24,.24],gold);
  radial(4,(u,v)=>rod([[x,0,0],[x+u*.99,v*.99,-1.71]],.035,brass));
  taper([x,0,-1.94],.42,1.09,.41,copper);
  hoop([x,0,-1.73],1.09,.064,gold);
  if(k>0) for(let j=-1;j<=1;j++) {
    box([x+j*.45,0,-1.52],[.42,.75,.33],gold,.046);
    if(j!==0) box([x+j*.22,0,-1.21],[.42,.75,.33],gold,.046);
  }
  else shop(x,0,-1.76,.97,.72,.53,cream,red);
}
cyl([0,0,0],.55,.45,gold,24,vertical);
cyl([0,-.25,0],.38,.12,red,24,vertical);
await save("balance");
for(let i=-1;i<=1;i++) {
  const x=1.05*i, h=i===0?3:2.14;
  taper([x,0,h*.5],.64,.32,h,iron,12);
  for(const m of [.18,.64,.91,1])cyl([x,0,h*m],.71-.29*m,.14,copper,12);
  cyl([x,0,h+.095],.28,.05,lamp);
  for(let j=-1;j<=1;j++)box([x+j*.22,-.54,.65],[.103,.098,.6],lamp);
}
await save("kilns");

for(const k of both) {
  box([k*1.67,0,1.82],[.42,.98,3.64],ink,.068);
  box([k*1.67,-.58,1.84],[.16,.18,3.61],gold,.024);
  for(const z of [.3,3.17])box([k*1.67,0,z],[.81,1.3,.5],copper,.054);
}
box([0,0,3.36],[3.91,.82,.59],brass,.09);
await save("press_frame");
lathe([0,0,0],[[0,1.36],[1.24,1.36],[1.24,1.56],[.97,1.68],[.96,1.82],[.4,2.12],[.32,2.53],[.32,3.76],[.73,4.01],[0,4.01]],red);
cyl([0,0,1.64],1.22,.16,gold);
cyl([0,0,2.04],.53,.12,gold);
ball([0,0,4.17],[.98,.98,.65],red,20);
hoop([0,0,4.17],.98,.058,gold);
await save("press_body");
part('gear(24,m=0.08,h=0.12,bore=0.62)',[0,0,0],brass);
cyl([0,0,0],.23,.23,iron);
for(let i=0;i<4;i++)box([0,0,0],[1.38,.081,.096],gold,0,[0,0,i*45]);
hoop([0,0,.097],.22,.03,gold);
await save("gear");
for(const r of [2.48,2.68,3.07])hoop([0,0,0],r,.064,gold,vertical,64);
cyl([0,.1,0],2.45,.24,'19375a',48,vertical);
for(const r of [1.48,1.64,2.03,2.38])hoop([0,-.052,0],r,.037,brass,vertical,48);
radial(60,(x,z,a,i)=>{
  const major=i%5===0;
  box([x*2.19,-.066,z*2.19],[major?.43:.17,.077,major?.111:.04],major?lamp:gold,0,[0,-a,0]);
  if(major){
    ball([x*2.84,0,z*2.84],[.114,.114,.114],gold,8);
    taper([1.09*x,-.082,1.09*z],.27,.013,.92,gold,4,[0,90-a,0]);
  }
});
hoop([0,-.28,0],.47,.094,gold,vertical);cyl([0,-.25,0],.36,.38,lamp,24,vertical);
await save("clock");
box([0,0,.73],[.096,.09,2.26],gold,.025);
profile([0,0,1.62],[[-.18,0],[0,.46],[.18,0],[0,-.28]],.096,lamp);
await save("needle");
taper([0,0,.46],.62,.43,.92,red);
cyl([0,0,.063],.68,.13,gold);
for(let i=0;i<2;i++) {
  cyl([0,0,1.11+i*.95],.41,.94,cream);
  cyl([0,0,1.02+i*.95],.425,.37,red);
}
cyl([0,0,2.61],.7,.21,iron);
cyl([0,0,3.02],.41,.79,lamp);
radial(6,(x,y)=>cyl([x*.43,y*.43,3.02],.043,.8,ink,8));
taper([0,0,3.56],.78,.08,.52,teal,8);
ball([0,0,3.83],[.1,.1,.1],gold);
await save("beacon");

// A post rider with separate shoulder and hip pivots. The brim is tilted up
// above the forehead, keeping the eyes readable from the elevated camera.
taper([0,0,.82],.33,.254,.51,blue,12);
taper([0,0,.56],.47,.31,.35,'162872',12);
cyl([0,0,.68],.342,.116,crimson,12);
box([0,-.334,.68],[.19,.064,.105],gold,.02);
box([0,-.299,.907],[.086,.055,.51],wood,.015,[0,-37,0]);
box([.36,-.08,.55],[.26,.47,.39],red,.046);
box([.37,-.321,.59],[.23,.05,.065],gold);
ball([0,0,1.379],[.403,.377,.435],black,16);
ball([0,-.152,1.344],[.376,.32,.351],'ffae66',16);
for(const k of both){
  ball([k*.143,-.444,1.384],[.04,.037,.08],black,8);
  box([k*.139,-.443,1.464],[.134,.043,.038],black,.007,[0,-k*11,0]);
  ball([k*.337,-.16,1.325],[.08,.10,.107],'fa914b');
}
const tilt=[-24,0,0];
lathe([0,.067,1.62],[[0,0],[.72,0],[.78,.033],[.56,.119],[.16,.286],[0,.319]],'d59434',20,tilt);
hoop([0,.067,1.637],.748,.043,'5c3327',tilt,20);
cyl([0,.158,1.832],.348,.057,crimson,16,tilt);
ball([0,.21,1.96],[.086,.086,.093],red);
hoop([0,-.033,1.117],.316,.12,'ffb511',null,16);
ball([-.324,-.216,1.073],[.159,.13,.131],'ffdb30');
await save("rider");
profile([0,0,0],[[-.22,0],[.06,.09],[.38,.08],[.65,.19],[.92,.26],[.78,.106],[.96,.044],[.62,.02],[.42,-.106],[.12,-.151]],.095,'ffb30b');
await save("sash");
taper([0,0,-.16],.169,.123,.42,blue,9);
cyl([0,0,-.34],.148,.117,gold,10);
ball([0,0,-.451],[.127,.129,.135],'ec9146');
await save("sleeve");
cyl([0,0,-.14],.148,.39,ink,10);
box([0,-.058,-.391],[.29,.45,.224],dark,.044);
box([0,-.065,-.499],[.32,.47,.061],gold,.024);
await save("boot");
cyl([0,0,-.266],.132,.31,lamp,8);
hoop([0,0,-.099],.123,.019,brass,vertical,12);
for(const k of both)cyl([0,0,-.269+k*.172],.167,.064,gold,8);
radial(4,(x,y)=>cyl([.121*x,.121*y,-.269],.017,.354,brass,6));
await save("handlamp");

for (const [id,paint,tint] of [["jade","0d303b","16464b"],["ember","412333","642e29"]]){
  box([0,0,-.35],[5.95,3.44,.54],night,.1);
  box([0,0,-.24],[5.91,3.38,.057],copper,.026);
  box([0,0,-.142],[5.82,3.27,.227],paint,.076);
  box([0,0,-.039],[5.59,3.09,.077],tint,.03);
  for(const k of both){
    box([0,k*1.48,.012],[4.81,.024,.015],gold);
    box([k*2.74,0,.012],[.024,2.22,.015],gold);
    for(const j of both){
      rod([[k*2.37,j*1.47,.022],[k*2.52,j*1.47,.022],[k*2.74,j*1.24,.022],[k*2.74,j*1.105,.022]],.025,brass);
      cyl([k*2.69,j*1.436,.025],.084,.054,gold,8);
    }
  }
  const etch = id==="jade"?"397673":"884a36";
  for(const r of [.56,.88,.97])hoop([0,0,.013],r,.016,etch);
  radial(16,(x,y,a,i)=>box([x*.73,y*.73,.025],[i%4?.1:.29,.048,.035],etch,0,[0,0,a]));
  for(const k of both) {
    for(const r of [1.22,1.41,1.6])
      rod([[k*r,-.49,.018],[k*(r+.42),0,.018],[k*r,.49,.018]],.017,etch);
  }
  await save("tile_"+id);
  cyl([0,0,.086],.8,.145,night,32);
  cyl([0,0,.159],.759,.106,brass,32);
  cyl([0,0,.223],.691,.107,paint,32);
  hoop([0,0,.277],.59,.038,id==="jade"?"54fbe1":"ff5129");
  await save("base_"+id);
}
hoop([0,0,.06],.886,.039,lamp);
radial(8,(x,y,a)=>box([x*.91,y*.91,.08],[.17,.17,.09],lamp,.024,[0,0,a+45]));
await save("halo");
// Paired timber piles and a curved hemp rope carry a street of lamps.
for(const k of both) {
  cyl([k*2.5,0,1.08],.051,2.16,wood,8);
  for(const z of [0.15,1.94,2.11])cyl([k*2.5,0,z],.077,.083,brass,8);
}
const cord=Array.from({length:13},(_,i)=>[(i-6)*5/12,0,1.55+.48*((i-6)/6)**2]);
rod(cord,.022,dark);
for(let i=1;i<12;i+=2) {
  const [x,y,z]=cord[i];
  lampion(x,y,z-.219,.98);
  cyl([x,y,z-.452],.04,.138,red,8);
}
await save("lanterns");
for(const [id,hue] of [["red",red],["green",teal]]){
  cyl([0,0,1.19],.039,2.38,wood,8);
  cyl([0,0,2.03],.062,.21,brass,10);
  taper([0,0,2.47],.11,.012,.23,gold,8);
  profile([0,0,2.24],[[0,0],[1.33,-.19],[.96,-.3],[1.12,-.57],[.51,-.53],[.19,-.72],[0,-.71]],.044,hue);
  box([.364,-.029,1.942],[.261,.034,.261],gold,0,[0,45,0]);
  box([.364,-.051,1.942],[.153,.034,.153],hue,0,[0,45,0]);
  await save(id+"_pennant");
}
box([0,0,0],[1,1,1],dark);
await save("girder");

// Distinct miniature actors share pivots, not skins. Keep details readable
// inside a single combat square and keep the glints high on the head.
for (const [id,tunic,mask,trim] of [
  ["marshal",crimson,iron,red],["jadeguard",teal,cream,jade],
  ["apothecary",paper,cream,teal],["watchman",night,copper,red],
  ["regent","912f4d",brass,night],["scout","4c458b",ink,teal]
]) {
  taper([0,0,.73],.43,.31,.69,tunic,10);
  cyl([0,0,.7],.397,.14,trim,10);
  cyl([0,0,.74],.41,.038,gold,10);
  box([0,-.376,.72],[.14,.04,.14],gold,.02,[0,45,0]);
  ball([0,0,1.36],[.422,.405,.441],mask,12);
  box([0,-.337,1.38],[.68,.14,.19],ink,.061);
  for(const k of both) {
    box([k*.15,-.412,1.39],[.16,.037,.064],lamp,.014,[0,-k*12,0]);
    ball([k*.354,0,1.04],[.213,.264,.162],trim,10);
    hoop([k*.427,0,1.33],.105,.035,gold,[0,90,0],12);
  }
  hoop([0,-.009,1.083],.314,.11,trim,null,12);
  if(id==="apothecary"){
    cyl([0,0,1.699],.464,.259,paper,12);
    for(const a of [0,90])box([0,-.462,1.701],[.051,.053,.212],red,0,[0,a,0]);
  } else if (id==="scout"){
    taper([0,.054,1.691],.621,.246,.371,trim,8);
    ball([0,.094,1.941],[.39,.272,.189],night,10);
  } else {
    taper([0,0,1.685],.56,.29,.327,trim,12);
    cyl([0,0,1.54],.552,.058,gold,12);
    if(id==="marshal"||id==="regent"){
      for(let i=-2;i<=2;i++) {
        taper([i*.155,0,1.94-.058*Math.abs(i)],.085,.014,.567,gold,6,[0,i*18,0]);
      }
      ball([0,-.33,1.774],[.118,.09,.121],red,10);
    } else cyl([0,0,1.883],.13,.116,brass);
  }
  await save(id+"_body");
}
taper([0,0,-.17],.182,.124,.439,ink,9);
cyl([0,0,-.34],.151,.117,brass,10);
ball([0,0,-.459],[.153,.159,.153],copper);
await save("gauntlet");
ball([0,0,.3],[.26,.25,.26],lamp,12);
for(const r of [.31,.38])hoop([0,0,.3],r,.019,gold,vertical,24);
await save("orb");

// Brass-backed clockwork boar and a many-legged mine crawler.
ball([0,.06,.769],[.546,.753,.526],dark,12);
for (let i=0;i<4;i++) {
  cyl([0,.398-i*.218,.848],.52,.115,i%2?copper:iron,12,vertical);
  box([0,.398-i*.218,1.346],[.302,.136,.184],red,.04);
}
ball([0,-.493,.786],[.505,.417,.425],red,12);
cyl([0,-.853,.745],.253,.287,brass,10,vertical);
for(const k of both){
  cyl([k*.096,-1,.741],.067,.035,ink,8,vertical);
  box([k*.22,-.838,.986],[.174,.102,.096],lamp,.021,[0,-k*21,0]);
  taper([k*.37,-.818,.666],.106,.013,.464,cream,8,[12,k*14,0]);
  taper([k*.306,-.432,1.17],.196,.018,.444,iron,5,[0,k*31,0]);
}
await save("boar_body");
ball([0,0,.797],[.555,.55,.49],iron,12);
taper([0,0,1.135],.501,.33,.272,crimson,8);
cyl([0,0,1.279],.256,.038,gold,8);
for(let i=-1;i<=1;i++){
  ball([i*.23,-.464,.904],[.09,.094,.091],lamp,8);
  box([i*.14,-.483,.651],[.079,.087,.168],brass,.021);
}
await save("crawler_body");
for(const k of both){
  rod([[0,0,0],[k*.43,0,.136],[k*.69,0,-.097],[k*.74,0,-.628]],.061,copper);
  ball([k*.43,0,.136],[.133,.133,.133],gold,8);
  ball([k*.69,0,-.097],[.113,.113,.113],iron,8);
  await save(k<0?"limb_left":"limb_right");
}

// Card stock. The painted faces sit within the brass lips on opposite sides.
box([0,0,0],[2,.072,2.8],night,.032);
for (const s of both){
  for(const k of both){
    box([k*.967,.036*s,0],[.042,.025,2.674],gold,.011);
    box([0,.036*s,k*1.355],[1.874,.025,.042],gold,.011);
    for(const j of both) {
      box([k*.934,.052*s,j*1.324],[.101,.023,.101],brass,.009,[0,45,0]);
      ball([k*.934,.068*s,j*1.324],[.036,.018,.036],lamp,8);
    }
  }
}
await save("folio_body");

// The spring-loaded dispensing tray and two bronze gear trains beside it.
box([0,.14,0],[2.65,.28,3.12],dark,.121);
box([0,-.01,0],[2.53,.055,3.01],brass,.026);
box([0,-.052,0],[2.43,.076,2.91],night,.034);
for(const k of both) {
  box([1.218*k,-.014,0],[.174,.318,2.77],wood,.068);
  for(const j of both){
    box([1.206*k,-.118,j*1.26],[.272,.314,.358],copper,.056);
    cyl([1.206*k,-.287,j*1.26],.087,.036,gold,10,vertical);
    box([1.206*k,-.307,j*1.26],[.114,.011,.022],ink,.004,[0,j*26,0]);
  }
  for(let i=-3;i<=3;i++) box([1.218*k,-.175,i*.169],[.086,.039,.056],i===0?lamp:gold,.014);
  box([0,-.138,1.439*k],[2.25,.141,.109],gold,.043);
}
await save("dispenser");
part('gear(14,m=0.035,h=0.084,bore=0.091)',[0,0,0],brass,vertical);
cyl([0,0,0],.083,.11,teal,14,vertical);
box([0,-.064,0],[.094,.02,.094],lamp,.005,[0,45,0]);
await save("ratchet_body");

// Inlaid corner braces of the two armies' table.
for (const k of both) {
  rod([[0,0,.12],[k*.137,0,.145],[k*.36,0,.397],[k*.474,0,.418],[k*.559,0,.356]],.027,gold);
  rod([[0,0,.25],[k*.216,0,.452],[k*.149,0,.526],[k*.103,0,.476]],.022,copper);
}
taper([0,0,.155],.126,.027,.31,brass,6);
cyl([0,0,.309],.099,.076,lamp,10,vertical);
await save("finial");

// Folding ferry kite. Slender separate vanes lift the courier over open water.
lathe([0,0,-.13],[[0,0],[.38,0],[.59,.058],[.64,.13],[0,.13]],teal,12);
hoop([0,0,-.024],.625,.043,gold);
cyl([0,0,-.179],.42,.087,lamp,16);
await save("skiff_body");
for(const k of both) {
  for(let i=0;i<3;i++){
    const angle=k*(i-1)*19;
    box([k*.48,(i-1)*.27,0],[1.07,.265,.091],i===1?red:cream,.038,[0,0,angle]);
    box([k*.76,(i-1)*.37,.051],[.074,.253,.026],brass,.009,[0,0,angle]);
  }
  cyl([0,0,0],.179,.206,copper,10);
  cyl([0,0,.123],.11,.046,lamp,10);
  await save(k<0?"port_body":"starboard_body");
}

// Side rails sit outside the playable grid. A visible drive chain runs
// inside the slotted casing, with a raised spindle at each board corner.
box([0,0,-.093],[.56,3.53,.43],dark,.089);
box([0,0,.146],[.51,3.47,.132],copper,.048);
box([0,0,.209],[.36,3.38,.054],ink,.022);
for(const k of both) {
  box([.217*k,0,.229],[.042,3.36,.062],gold,.018);
  for (const b of both) {
    box([k*.12,b*1.59,.241],[.149,.177,.12],brass,.041);
    cyl([k*.12,b*1.59,.315],.052,.047,iron,8);
  }
}
for(let j=-3;j<=3;j++){
  hoop([0,.372*j,.264],.115,.026,j%2?brass:copper,null,12);
  if(j<3) box([0,.372*j+.186,.267],[.058,.19,.051],gold,.018);
}
await save("chain_rail");
for(const [id,hue] of [["warm",red],["cool",teal]]) {
  cyl([0,0,.099],.42,.31,dark,10);
  cyl([0,0,.258],.396,.105,gold,10);
  cyl([0,0,.349],.32,.115,hue,10);
  cyl([0,0,.562],.248,.34,lamp,10);
  radial(6,(x,y)=>cyl([x*.239,y*.239,.572],.029,.365,dark,8));
  taper([0,0,.804],.396,.103,.192,roof,8);
  cyl([0,0,.713],.377,.051,gold,8);
  ball([0,0,.904],[.079,.079,.096],gold,8);
  await save("post_"+id);
}
