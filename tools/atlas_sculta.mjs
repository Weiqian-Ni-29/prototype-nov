// Original sets for 明日欠收. Dimensions are Z-up metres in Sculta.
// Model space +x goes right in the paintings. The audience faces +y.
import {box,cyl,taper,ball,hoop,rod,profile,lathe,save,both,vertical,radial} from './sculta_shapes.mjs';
const tau=2*Math.PI, rad=d=>d*tau/360;
const brass='*b9753e', gilt='*ecb55a', sand='d6ae7c', dark='362430', rim='*583b34', ivory='f4ddb4',
  patina='*5d776f', rust='*984933', red='b1432c', plank='995639', lamp='!ffd264', glass='749694', ink='252633';
const tube=(a,b,r,c)=>rod([a,b],r,c);
const arc=(p,r,h,a,b,w,c,n=18)=>rod(Array.from({length:n+1},(_,i)=>{
  const t=rad(a+(b-a)*i/n);
  return [p[0]+Math.cos(t)*r,p[1],p[2]+Math.sin(t)*h]
}),w,c);
const pin=(x,y,z,r,c)=>cyl([x,y,z],r,.064,c,r>.13?40:8,vertical);

// Refine only the curved portion of a silhouette. Keep the ends where they
// meet a pier, a metal collar or the axis of a lathed solid.
function roundProfile(points) {
  for(let pass=0;pass<2;pass++) {
    const smooth=[points[0]];
    for(let j=1;j<points.length;j++) {
      const [x,y]=points[j-1], [u,v]=points[j];
      for(const t of [.25,.75]) smooth.push([x+(u-x)*t,y+(v-y)*t]);
    }
    smooth.push(points.at(-1));
    points=smooth;
  }
  return points;
}
function pane(x,y,z,w,h,color=lamp) {
  box([x,y,z],[w+.08,.08,h+.08],dark);
  box([x,y-.05,z],[w,.04,h],color);
  for(const k of [-1,0,1]) {
    box([x+w*k*.5,y-.082,z],[.033,.045,h+.06],rim);
    box([x,y-.082,z+h*k*.5],[w+.06,.045,.032],rim);
  }
}

// Waterfront hardware and painted timber slats for the landing platforms.
for(let j=0;j<17;j++) {
  const t=j/16;
  const z=.49-1.86*t+.98*t*t;
  hoop([.167*j,0,z],.111,.033,j%2?rim:brass,j%2?[80,0,0]:[13,0,0],12);
}
cyl([0,0,.364],.151,.728,rim,12);
cyl([0,0,.728],.204,.118,brass,12);
await save("mooring_chain");

for(let j=0;j<18;j++) {
  const x=(j-8.5)*.467;
  box([x,0,-.127],[.458,4.96,.242],['80503c','935738','9b684d','955d42'][j%4]);
  for(const k of both)pin(x,-2.487,-.115,.042,rim);
}
for(const k of both) {
  for(let i=0;i<6;i++) cyl([k*(1.2+.546*i),2.35,.317],.041,.656,rim,8);
  for(const h of [.21,.56]) box([k*2.59,2.35,h],[2.86,.045,.054],brass);
  for(const j of [-1,1])cargo(k*(2.79+.26*j),-1.901,0,.479);
}
await save("market_jetty");

// A ribbed casting under the hammer keeps the piston separate from the sky.
for(const k of both) {
  box([k*1.036,0,1.74],[1.96,.488,3.48],'4b302c');
  pane(k*1.216,-.264,1.249,1.084,1.517);
  arc([k*1.216,-.35,2.006],.592,.51,0,180,.06,gilt);
  for(let i=0;i<4;i++) cyl([k*(.21+i*.194),-.346,1.72],.051,3.46,i%2?brass:rim,8);
}
await save("seal_backing");

cyl([0,0,0],.95,.22,rim,56,vertical);
for(const r of [.417,.834,.985])hoop([0,-.122,0],r,.064,brass,vertical,72);
radial(12,(u,v,a,i)=>{
  box([u*.616,-.153,v*.616],[.66,.082,.111],i%2?brass:gilt,0,[0,-a,0]);
  pin(u*.68,-.211,v*.68,.039,rim);
});
pin(0,-.142,0,.232,brass);
await save("winch_drum");
function lantern(x,y,z,s) {
  cyl([x,y,z],.102*s,.253*s,lamp,8);
  for(const k of both) taper([x,y,z+k*.152*s],.16*s,.09*s,.096*s,rim,8);
  ball([x,y,z-.231*s],[.04*s,.04*s,.05*s],gilt,8);
}
function smokestack(x,y,z,h,r) {
  taper([x,y,z+h*.5],r*1.14,r,h,rim,14);
  for(const a of [.16,.73,1]) cyl([x,y,z+h*a],1.25*r,r*.44,brass,16);
  cyl([x,y,z+h+r*.26],.92*r,.025,dark,14);
}
function cargo(x,y,z,w) {
  box([x,y,z+w*.5],[w,w,w],plank,.022);
  for(const k of both) {
    box([x+k*w*.32,y,z+w*.51],[.052,w+.033,w+.033],rim);
    box([x,y-w*.5,z+w*(.5+k*.39)],[w,.05,.048],sand);
  }
  box([x,y-w*.54,z+w*.5],[w*1.14,.041,.06],sand,0,[0,-40,0]);
}
// Timber sheds, striped sunshades, warm windows and riveted industrial roofs.
function shed(x,y,z,w,d,h,tint,metal) {
  box([x,y,z+.5*h],[w,d,h],tint);
  profile([x,y,z+h],[[-w*.5,0],[w*.5,0],[0,w*.27]],d,tint);
  const front=y-d*.5;
  for(const k of both) {
    box([x+k*w*.26,y,z+h+w*.14],[.625*w,d+.28,.103],metal,0,[0,k*28,0]);
    for(let j=-3;j<=3;j++)
      box([x+k*w*.26,y+j*(d+.26)/6,z+h+w*.14+.046],[.622*w,.045,.075],rim,0,[0,k*28,0]);
    box([x+k*w*.444,front,z+.5*h],[.081,.117,h+.07],rim);
    pane(x+k*w*.279,front-.02,z+.59*h,w*.207,h*.44);
    tube([x,front-.13,z+h+w*.29],[x+k*.54*w,front-.13,z+h-.015],.052,rim);
  }
  box([x,front-.023,z+h*.391],[.246*w,.085,h*.782],dark);
  pane(x,front-.07,z+h*.53,w*.164,.23*h);
  box([x,front-.175,z+.07],[w*.386,.42,.14],sand);
  smokestack(x+w*.31,y+.25*d,z+h,.81,.108);
}
function awning(x,y,z,w,shade) {
  for(let i=-4;i<=4;i++) {
    const c=i%2?shade:ivory;
    box([x+w*i/9,y,z],[w/9+.002,.68,.052],c,0,[24,0,0]);
    box([x+w*i/9,y-.297,z-.195],[w/9+.002,.061,.13],c);
  }
  for(const k of both) cyl([x+k*w*.48,y-.26,z-.54],.029,.84,brass,8);
}
shed(0,0,0,2.28,1.56,1.44,'c39165',rust);
awning(.32,-1.07,1.22,1.44,red);
cargo(-.79,-1.09,0,.43);
lantern(-.84,-.96,1.3,1.3);
await save("quay_house");

function shedArch(w,h,r,d,col) {
  const y=d/2, r0=w/2;
  for(const k of both) {
    box([k*r0,0,h*.5],[.14,d,h],rim);
    for(let i=-2;i<=2;i++) box([k*r0,y*.48*i,h*.49],[.19,.117,h],brass);
  }
  const count=48;
  for(let i=0;i<count;i++) {
    const a=i*Math.PI/count,b=(i+1)*Math.PI/count;
    const segment=(t,s)=>[s*r0*Math.cos(t),h+s*r*Math.sin(t)];
    profile([0,0,0],[segment(a,1),segment(b,1),segment(b,.94),segment(a,.94)],d,Math.floor(i/3)%4===1?patina:col);
    for(const j of [-1,-.4,.28,1]) tube([r0*Math.cos(a),y*j,h+r*Math.sin(a)],[r0*Math.cos(b),y*j,h+r*Math.sin(b)],j===-1?.082:.044,j===-1?brass:rim);
    if(i%3===0) pin(r0*Math.cos(a),-y-.091,h+r*Math.sin(a),.04,gilt);
  }
  box([0,y,h*.5],[w,.15,h],dark);
  for(let i=-3;i<=3;i++) pane(i*w*.125,y-.11,h*.5,w*.093,h*.61);
}
shedArch(6.4,1.08,1.85,3.08,'*78655c');
for(const k of both) {
  awning(k*1.99,-1.38,1.58,2.12,red);
  box([k*1.93,-1.12,.3],[1.82,.82,.6],plank);
  for(let i=0;i<4;i++) cargo(k*(1.35+i*.35),-1.25,.62,.29);
}
for(let i=-3;i<=3;i++) {
  const z=1.93-.11*i*i;
  tube([i*.78,-.42,z],[i*.78,-.42,2.8-.051*i*i],.028,rim);
  lantern(i*.78,-.42,z,1.59);
}
smokestack(.7,1.17,2.4,1.33,.192);
await save("hull_market");

// The whale's brow is a sloped iron shell. Each tooth hangs from the lintel.
const edgePoints=[[-6.1,0],[-5.76,2.51],[-5.07,4.76],[-4.25,5.85],[-3.25,6.67],
  [-1.73,7.25],[.37,7.86],[3.47,8.68],[4.32,8.74],[5.09,8.38],[5.63,7.7],[5.61,6.89],
  [5.31,6.38],[4.41,5.89],[3.99,5.59],[3.83,0],[2.98,0],[2.98,5.32],[1.1,5.06],[-1.64,4.73],[-2.53,4.32],[-3.24,3.53],[-3.49,2.28],[-3.49,0]];
const brow=[edgePoints[0], ...roundProfile(edgePoints.slice(1,14)), ...edgePoints.slice(14,18),
  ...roundProfile(edgePoints.slice(18,23)), edgePoints[23]];
profile([0,0,0],brow,1.92,'*73615a');
for(const y of [-.997,.997]) {
  rod(brow.map(([x,z])=>[x,y,z]),.081,rim);
  rod([[-5.53,y,0],[-5.19,y,2.88],[-4.04,y,5.33],[-2.67,y,6.31],[.5,y,7.19],[4.11,y,8.18],[5.3,y,7.66]],.052,brass);
}
for(let i=0;i<=12;i++) {
  const x=-2.88+i*.47, z=4.4+.146*(x+3);
  taper([x,-.47,z-.286],.038,.184,.99-(i%3)*.14,'ab7352',18);
  cyl([x,-.47,z+.105],.214,.136,rim,20);
}
for(let i=-3;i<=4;i++) {
  const x=i+.27,edge=7.71+x*.248;
  tube([x,-1.019,edge],[x-.31,-1.019,5.11+x*.12],.036,rim);
  for(let j=0;j<4;j++) pin(x-j*.078,-1.06,edge-j*.45,.054,brass);
}
pin(-2.16,-1.05,5.81,.55,rim);
pin(-2.16,-1.1,5.81,.427,brass);
pin(-2.16,-1.141,5.81,.338,lamp);
for(const k of both) box([-2.16,-1.196,5.81],[.805,.06,.045],rim,0,[0,k*45,0]);
for(const k of [-1,1]) {
  const x=k<0?-4.42:3.39;
  for(const s of both) cyl([x+s*.36,-1.06,1.72],.116,3.44,brass);
  box([x,-.76,.38],[1.54,1.42,.76],rim,.075);
  for(let j=-1;j<=1;j++) box([x+j*.34,-1.51,.39],[.21,.05,.71],j%2?red:sand,0,[0,26,0]);
}
for(const x of [5.09,5.79]) {
  const end=x>5.4?3.77:2.95;
  tube([x,0,end],[x,0,7.38],.037,rim);
  box([x,0,7.38],[.71,.38,.22],brass);
  for(let i=0;i<4;i++) cyl([x,0,end-i*.19],.302,.171,brass,32);
}
await save("whale_lock");
for(const z of [0,.37,1.64])cyl([0,0,z],1.06,.13,rim,64);
cyl([0,0,.99],.749,1.2,lamp,50);
radial(10,(u,v)=>cyl([.78*u,.78*v,1],.036,1.34,brass,8));
for(const z of [.52,.84,1.27,1.57])hoop([0,0,z],.8,.039,rim,null,64);
taper([0,0,1.99],1.14,.15,.65,rust,64);
ball([0,0,2.42],[.13,.13,.21],gilt,20);
await save("pilot_light");
for(const k of both){
  const x=.71*k;
  lathe([x,0,0],[[0,0],[.57,0],[.57,1.76],[.51,1.97],[.32,2.13],[0,2.19]],k===1?patina:rust,40);
  for(const z of [.21,1.55,1.81])cyl([x,0,z],.608,.101,brass,40);
  rod([[x,0,2],[x,0,2.38],[x*1.16,0,2.54],[x*2.29,0,2.54],[x*2.52,0,2.31],[x*2.52,0,.04]],.127,brass);
  pin(x,-.61,1.29,.257,rim);
  pin(x,-.66,1.29,.214,ivory);
  tube([x,-.72,1.29],[x-.12,-.72,1.4],.029,red);
}
await save("pump_pair");
cyl([0,0,.36],.35,.72,plank,12);
for(const z of [.061,.27,.65])hoop([0,0,z],.355,.036,rim,null,16);
cargo(.77,.07,0,.63);
cargo(1.39,.16,0,.506);
cargo(.74,.09,.63,.42);
await save("quay_cargo");

// Twin glasshouses. A lattice of arched ribs wraps the planted galleries.
const jade='*477169', zinnia='ce7060';
function palm(x,y,z,s) {
  taper([x,y,z+s*.57],.087*s,.052*s,1.17*s,'775133',8);
  radial(9,(u,v,a,i)=>{
    const h=z+1.14*s, f=i%2?.47:.66;
    ball([x+u*s*f*.53,y+v*s*f*.53,h+s*.055],[s*f*.59,s*.119,s*.05],['467040','729243','94a54f'][i%3],8,[0,9+i%3*8,a]);
  });
}
for(const k of both) {
  const x=k*2.41;
  cyl([x,0,.475],2.35,.95,'d6c099',64);
  for(const h of [.27,.93])cyl([x,0,h],2.42,.147,ivory,64);
  // The far glazed half is backed by tinted curved glass and visible planting.
  lathe([x,.25,.89],[[0,0],[1.76,0],...roundProfile([[1.76,2.17],[1.61,2.91],[1.15,3.66],[.57,4.04],[0,4.19]])],'74a599',64);
  for(const [h,r] of [[1,2.28],[1.81,2.28],[2.69,2.27],[3.44,2.22],[4.13,1.975],[4.72,1.52],[5.18,.83]])hoop([x,0,h],r,.04,brass,[0,0,0],80);
  radial(20,(u,v,a,i)=>{
    const curve=[[2.27,.92],...roundProfile([[2.27,2.76],[2.22,3.44],[1.975,4.13],[1.52,4.72],[.83,5.18],[.18,5.4]])];
    rod(curve.map(([r,h])=>[x+u*r,v*r,h]),.039,i%4?rim:brass);
    if(i%2===0) cyl([x+2.31*u,2.31*v,.46],.087,.91,sand,8);
    if(v<-.15 && i%2===1) palm(x+1.92*u,2.054*v,.94,.85+(i%3)*.39);
  });
  cyl([x,0,5.37],.46,.24,brass,32);
  taper([x,0,5.72],.318,.046,.54,gilt);
  rod([[x,.11,5.32],[x,.11,5.78],[x*.82,.11,6.1],[x*.6,.11,6.1],[x*.34,.11,5.76],[x*.34,.11,4.41]],.161,brass);
}
lathe([0,.2,0],[[0,0],[.69,0],[.69,3.23],[1.08,4.53],[.55,5.31],[.35,5.47],[0,5.47]],rust,48);
for(let i=0;i<9;i++) cyl([0,.2,3.22+i*.208],1.112-Math.abs(i-5)*.075,.108,brass,48);
smokestack(0,.2,5.23,1.23,.269);
box([0,-1.68,1.103],[2.29,1.52,2.204],ivory,.052);
cyl([0,-2.27,2.026],1.12,.36,ivory,48,vertical);
arc([0,-2.49,2.026],1.11,1.11,0,180,.074,brass,36);
for(const a of [0,90]) box([0,-2.59,2.442],[.565,.09,.167],zinnia,0,[0,a,0]);
box([0,-2.52,.61],[.92,.064,1.21],lamp);
pin(0,-2.54,1.21,.468,lamp);
for(const k of both){
  cyl([k*.72,-2.86,.8],.079,1.6,brass,12);
  lantern(k*.93,-2.65,1.27,1.41);
}
arc([0,-2.86,1.56],.92,.506,0,180,.117,jade,32);
arc([0,-2.67,1.56],.92,.506,0,180,.137,jade,32);
await save("lung_garden");

palm(0,0,0,1.4);
palm(-.48,.16,0,.82);
palm(.53,.13,0,.69);
for(let i=0;i<12;i++) {
  const x=i*.127-.702;
  ball([x,-.21,.2],[.19,.21,.193],i%3?'698740':'a1a950',8);
  if(i%3===0) ball([x,-.21,.38],[.101,.106,.112],i%2?'b291c7':'ffd188',8);
  rod([[x,0,.19],[x,-.34,.12],[x+.07,-.47,-.21],[x-.05,-.49,-.42-(i*7%5)*.261]],.047,i%3?'567333':'8a983b');
}
await save("hanging_fern");

cyl([0,0,.1],1.18,.2,ivory,48);
radial(10,(u,v)=>{
  cyl([u,v,.966],.045,1.87,brass,8);
  cyl([u,v,.36],.076,.43,sand,8);
  rod([[u,v,1.84],[u*.91,v*.91,2.21],[u*.52,v*.52,2.48],[0,0,2.58]],.037,gilt);
});
for(const h of [.51,1.8,1.88])hoop([0,0,h],1.026,.063,brass,null,64);
lathe([0,0,1.899],[[0,0],[1.13,0],[.92,.25],[.38,.61],[0,.638]],'72a387',56);
lantern(0,0,1.42,2.3);
taper([0,0,2.714],.11,.02,.36,gilt);
await save("spring_pavilion");

for(const k of both) {
  tube([0,k*.22,0],[0,k*.22,-.36],.04,rim);
  box([0,0,-.77+k*.39],[1.02,.71,.1],rim,.022);
}
pin(0,-.27,0,.083,brass);
box([0,0,-.87],[.952,.688,.486],red,.035);
for(let i=-1;i<=1;i++) pane(i*.292,-.337,-.635,.245,.296);
box([0,0,-1.026],[.98,.71,.044],gilt);
await save("cable_car");

// Council colonnade, balance and mining district.
for(const [h,r,height,col] of [[.1,3.48,.2,sand],[.32,3.28,.24,ivory],[1.28,2.35,2.27,'784534'],[2.41,3.16,.22,sand],[2.62,3.32,.21,ivory],[2.84,3.12,.26,brass],[3.03,2.83,.17,rim]])cyl([0,0,h],r,height,col,80);
radial(20,(u,v,a,i)=>{
  const x=3.02*u, y=3.02*v;
  taper([x,y,1.453],.124,.098,2.12,'d6b68e',24);
  for(const z of [.56,2.22])cyl([x,y,z],.182,.215,ivory,24);
  for(const z of [.73,2.09])cyl([x,y,z],.148,.079,brass,24);
  box([u*2.33,v*2.33,1.36],[.124,.377,1.62],lamp,0,[0,0,a+9]);
  if(i%3===0)box([u*3.236,v*3.236,1.61],[.051,.49,1.36],red,0,[0,0,a+9]);
  cyl([3.1*u,3.1*v,3.14],.046,.621,brass,8);
  ball([3.1*u,3.1*v,3.46],[.09,.09,.1],gilt,8);
});
hoop([0,0,3.318],3.13,.044,gilt,null,80);
for(let i=0;i<6;i++)box([0,-3.62+.16*i,.041*(i+1)],[1.5-.049*i,.35,.08*i+.078],sand);
lathe([0,0,3.09],[[0,0],[2.22,0],[1.89,.24],[1.43,.41],[.74,.63],[.494,1.13],[.33,3.26],[.73,3.57],[.43,3.88],[0,3.88]],brass,64);
for(const [h,r] of [[3.52,1.34],[3.82,.79],[4.16,.574],[5.2,.48],[6.39,.54],[6.64,.77]])cyl([0,0,h],r,.127,gilt,48);
await save("council_hall");

for(const k of both) {
  const x=3.51*k;
  profile([0,0,0],[[.05*k,-.22],[1.35*k,-.19],[2.83*k,.21],[3.49*k,.14],[3.49*k,.48],[2.72*k,.54],[1.29*k,.25],[0,.41]],.251,brass);
  rod([[.04*k,-.147,.28],[1.4*k,-.147,.103],[2.64*k,-.147,.411],[x,-.147,.327]],.047,gilt);
  for(let j=1;j<7;j++) pin(k*.453*j,-.151,.059+j*.02,.05,gilt);
  hoop([x,0,.346],.252,.085,gilt,vertical,48);
  hoop([x,0,.04],.115,.036,rim,vertical,32);
  // Open links run to the three suspension points on each pan.
  radial(3,(u,v)=>{
    const dx=u*1.46,dy=v*1.46;
    tube([x,0,0],[x+dx,dy,-2.74],.034,brass);
    for(let j=1;j<12;j++) {
      const s=j/12;
      hoop([x+dx*s,dy*s,-2.74*s],.079,.021,j%2?gilt:rim,[90,0,j%2?25:0],10);
    }
  });
  lathe([x,0,-3.28],[[0,0],[.41,0],[.99,.124],[1.28,.32],[1.48,.555],[1.45,.62],[0,.62]],brass,72);
  hoop([x,0,-2.68],1.481,.054,gilt);
  if(k<0) {
    for(let j=-1;j<=1;j++){
      const h=.57+(j===0?.34:0), c=x+j*.574;
      box([c,0,-2.66+h*.48],[.55,.77,h],ivory);
      profile([c,0,-2.67+h],[[-.35,0],[0,.28],[.35,0]],.87,rust);
      pane(c,-.404,-2.374,.229,.27);
    }
  } else {
    for(let j=0;j<3;j++) for(let i=0;i<4-j;i++)
      box([x+(i-(3-j)*.5)*.52,0,-2.49+j*.32],[.493,.96,.319],gilt,.064);
  }
}
pin(0,0,.233,.514,brass);
pin(0,-.06,.233,.357,gilt);
pin(0,-.117,.233,.196,rust);
taper([0,0,.952],.205,.061,.701,gilt);
await save("city_weighbeam");

shedArch(3.86,1.05,1.02,2.32,rust);
for(const k of both) {
  const x=k*.96;
  box([x,-1.13,.51],[1.18,.19,1.08],rim);
  box([x,-1.24,.46],[.99,.12,.93],lamp);
  arc([x,-1.292,.91],.58,.54,0,180,.081,brass);
  for(let j=-2;j<=2;j++)cyl([x+j*.188,-1.313,.44],.029,.91,brass,7);
  smokestack(k*1.36,.86,0,k<0?3.45:2.74,.211);
}
rod([[-2.1,-1.42,0],[-2.1,-1.42,1.4],[-1.76,-1.42,1.76],[-.37,-1.42,1.76],[0,-1.42,1.42],[0,-1.42,0]],.089,brass);
await save("fire_box");
for(const k of both) {
  const y=k*.26;
  tube([-.49,y,0],[.51,y,2.29],.089,rim);
  tube([.52,y,0],[.51,y,2.29],.089,rim);
  tube([-.22,y,1.1],[-2.09,y,3.24],.086,brass);
  tube([.52,y,2.22],[-2.09,y,3.24],.083,rim);
  for(let j=1;j<6;j++)tube([-.22-.31*j,y,1.1+j*.356],[.52-.435*j,y,2.22+.17*j],.047,brass);
}
cyl([-2.09,0,3.24],.178,.717,brass,12,vertical);
tube([-2.09,0,3.11],[-2.09,0,1.19],.023,rim);
cargo(-2.09,0,.57,.621);
box([.46,0,1.37],[1.02,.811,.86],rust);
pane(.46,-.408,1.47,.711,.395);
await save("freight_hoist");

box([0,0,.23],[1.86,.761,.224],rim);
box([.43,0,.762],[.751,.77,.916],red,.044);
pane(.43,-.385,.896,.594,.41);
box([.437,0,1.239],[.945,.948,.113],rim);
cyl([-.341,0,.567],.316,.986,patina,16,[0,90,0]);
smokestack(-.631,0,.762,.435,.107);
for(let i=-1;i<=1;i++) for(const k of both) cyl([i*.633,k*.366,.233],.244,.141,brass,12,vertical);
await save("steam_tram");

// Moon bridge, concentric pierced calendar and brass press.
for(const [r,w,col] of [[1.23,.073,gilt],[1.79,.072,brass],[2.38,.092,gilt],[3.46,.077,brass],[4.17,.13,ivory],[4.32,.043,gilt],[5.11,.065,gilt],[5.23,.105,brass],[5.85,.097,ivory]])
  hoop([0,0,0],r,w,col,vertical,192);
radial(24,(u,v,a,i)=>{
  const spoke=(r,y,h,w,c)=>box([u*r,y,v*r],[h,.103,w],c,0,[0,-a,0]);
  if(i%2===0){
    spoke(3.26,0,5.17,.109,gilt);
    spoke(4.622,-.156,1.236,.201,brass);
    pin(4.211*u,-.235,4.211*v,.085,gilt);
    pin(5.243*u,-.235,5.243*v,.085,gilt);
  } else {
    spoke(4.72,0,.7,.728,'d3b484');
    const points=Array.from({length:10},(_,j)=>{
      const r=j%2?.097:.238,t=rad(a+36*j);
      return [r*Math.cos(t),r*Math.sin(t)];
    });
    profile([4.72*u,-.103,4.72*v],points,.11,ink);
  }
  spoke(3.366,0,.303,.064,brass);
  if(i%3===0)ball([2.38*u,-.182,2.38*v],[.18,.18,.18],gilt,12);
});
for(let i=0;i<4;i++)arc([0,-.04,0],6.36,6.36,90*i+8,90*i+78,.153,brass,48);
ball([0,-.13,0],[.774,.774,.774],lamp,56);
for(let j=0;j<6;j++)hoop([0,-.137,0],.792,.027,brass,[0,90,j*30],72);
for(let j=-1;j<=1;j++)hoop([0,-.137,.366*j],j===0?.801:.724,.023,gilt);
hoop([0,0,0],.919,.081,brass,vertical,96);
await save("astral_calendar");

for(const k of both){
  const x=2.44*k;
  for(const h of [.1,.72,3.75,4.12])cyl([x,0,h],.542,.194,brass,48);
  cyl([x,0,2.13],.259,4.26,patina,40);
  box([x,0,.408],[.952,1.03,.76],rim,.046);
  for(let i=1;i<=6;i++)pin(x,-.278,.5+i*.466,.057,gilt);
}
profile([0,0,4.04],[[-2.83,-.25],[-2.72,.27],[-2.36,.961],[-1.92,1.17],[1.92,1.17],[2.36,.961],[2.72,.27],[2.83,-.25],[1.77,.424],[-1.77,.424]],.931,'*9b7152');
for(let i=-4;i<=4;i++)pin(i*.507,-.499,4.84,.083,gilt);
for(const k of both){
  pin(k*2.417,-.514,4.312,.259,brass);
  pin(k*2.417,-.591,4.312,.146,rim);
}
box([0,0,.147],[5.95,2.276,.292],sand,.066);
cyl([0,0,.467],1.724,.367,rim,80);
cyl([0,0,.68],1.53,.08,ivory,80);
await save("seal_gantry");

lathe([0,0,0],[[0,0],[1.578,0],[1.589,.292],[1.464,.634],[.724,1.42],[.496,1.55],...roundProfile([[.496,4.36],[.97,4.87],[1.44,5.295],[1.679,5.826],[1.604,6.242],[1.255,6.65],[.624,6.93],[0,6.999]])],'*9a3933',80);
for(const [z,r,h,c] of [[.368,1.663,.174,brass],[.722,1.48,.182,gilt],[1.209,1.019,.126,brass],[1.512,.741,.268,gilt],[2.89,.62,2.639,rim],[4.133,.755,.217,gilt],[4.378,.681,.134,brass],[5.955,1.667,.104,brass]])cyl([0,0,z],r,h,c,80);
radial(18,(u,v)=>ball([1.655*u,1.655*v,.356],[.062,.062,.062],gilt,8));
await save("seal_piston");

for(const [i,name,tone,trim] of [
  [0,'wharf','996447','694537'],[1,'terrace','dbc49c','ad9675'],
  [2,'rail','a56844','6a4739'],[3,'lunar','ecd7b4','bb906c']]){
  box([0,0,-.117],[1.012,1,.176],trim);
  box([0,0,-.037],[1.041,.921,.082],tone);
  for(const k of both) {
    pin(k*.413,-.5,-.093,.033,brass);
    if(i>=2)box([k*.344,0,.014],[.048,1.032,.037],i===3?gilt:rim);
  }
  if(i===3)box([0,0,.009],[.203,.381,.019],sand,0,[0,0,45]);
  await save("walk_"+name);
}
for(const [id,tone] of [['oak',rim],['iron',brass],['sun',gilt]]){
  cyl([0,0,.297],.034,.594,tone,8);
  cyl([0,0,.105],.067,.207,tone,8);
  ball([0,0,.604],[.058,.058,.064],tone,8);
  await save("railpost_"+id);
}
// Scaled as MultiMesh beams by Godot for ropes, metal rails and timber braces.
for(const [name,c] of [['timber',rim],['bronze',brass],['gold',gilt],['paper',ivory]]){
  box([0,0,0],[1,1,1],c);
  await save("span_"+name);
}
