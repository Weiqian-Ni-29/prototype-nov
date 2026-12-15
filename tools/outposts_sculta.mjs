// Street-scale details for the eight new stops. Sculta +Z is up, -Y faces
// the viewer. The wheel and the meridian clock have separate turning pivots.
import {box,cyl,taper,ball,hoop,rod,profile,save,both,vertical,radial,lampion,
  ink,jade,night,teal,copper,gold,brass,cream,paper,lamp,red,crimson,wood,dark,iron,roof,black} from './sculta_shapes.mjs';

const ash='*636062', sandstone='cf9762', sea='*496775', rust='*a44b2e', green='*367465', pine='6d4630', ivory='fff2cc';
const rail=(a,b,w,c)=>rod([a,b],w,c);
function window(x,y,z,w,h){
  box([x,y,z],[w,.065,h],dark);
  box([x,y-.039,z],[w*.85,.028,h*.86],lamp);
  box([x,y-.068,z],[w,.028,.029],pine);
  box([x,y-.068,z],[.026,.028,h],pine);
}
function tileRoof(x,y,z,w,d,c){
  for(const k of both){
    box([x+k*w*.253,y,z-w*.115],[w*.59,d,.075],c,0,[0,k*25,0]);
    for(const f of both)rail([x,y+d*.5*f,z+.027],[x+k*w*.53,y+d*.5*f,z-w*.228],.048,brass);
  }
  cyl([x,y,z+.04],.07,d+.11,copper,10,vertical);
}
function pile(x,y,h){
  cyl([x,y,h*.5],.09,h,pine,10);
  for(const z of [.13,h-.17])cyl([x,y,z],.102,.117,brass,10);
}
function shack(x,y,z,w,h,c){
  box([x,y,z+h*.5],[w,1,h],c);
  profile([x,y,z+h],[[-w*.5,0],[w*.5,0],[0,w*.261]],1,c);
  tileRoof(x,y,z+h+w*.29,w*1.132,1.31,rust);
  for(const k of both)window(x+k*.255*w,y-.525,z+h*.57,.263*w,h*.48);
  cyl([x-w*.307,y+.23,z+h+.345],.097,.793,iron);
  cyl([x-w*.307,y+.23,z+h+.75],.136,.092,copper);
}
// A decommissioned river steamer in a wooden cradle, strung with signal flags.
for(const i of [-2,-1,0,1,2]){
  pile(i*.758,0,1.19);
  rail([i*.758,0,.224],[i*.758+.397,0,1.015],.05,pine);
}
const hull=[[-2.4,1.74],[-1.7,1.59],[.43,1.49],[2.11,1.855],[2.38,1.93],[1.76,1.075],[1.12,.826],[-1.61,.826],[-2.24,1.23]];
profile([0,0,0],hull,1.14,sea);
for(const k of both) {
  rod(hull.slice(0,5).map(([x,z])=>[x,k*.59,z]),.064,brass);
  rod([[-2.24,k*.59,1.23],[-1.61,k*.59,.842],[1.12,k*.59,.842],[1.76,k*.59,1.075]],.061,rust);
}
box([-.63,0,1.868],[1.76,.966,.69],sandstone);
box([-.63,0,2.252],[1.966,1.157,.103],dark);
for(let i=0;i<5;i++)window(-1.308+i*.336,-.499,1.88,.237,.323);
for(let i=0;i<13;i++){
  const x=-1.903+i*.319, z=1.256+.046*x*x;
  cyl([x,-.582,z],.081,.06,brass,14,vertical);
  cyl([x,-.621,z],.056,.041,ink,14,vertical);
}
for(const k of both){
  cyl([-.63+k*.318,0,2.652],.137,.814,iron);
  cyl([-.63+k*.318,0,2.951],.161,.144,rust);
}
for(const x of [-1.777,1.36])pile(x,0,3.48);
rod([[-2.245,0,1.678],[-1.777,0,3.46],[-.261,0,3.204],[1.36,0,3.46],[2.31,0,1.904]],.022,dark);
for(let i=0;i<9;i++){
  const x=-1.543+i*.32;
  profile([x,-.056,3.19+Math.abs(x+.261)*.161],[[0,0],[.179,0],[.052,-.226]],.041,i%2?ivory:red);
}
await save('slipway');

for(const k of both)for(const j of both)pile(k*.95,j*.57,1.51);
for(let i=0;i<11;i++){
  const x=(i-5)*.219;
  box([x,0,1.707-.039*Math.abs(i-5)],[.227,1.695,.078],i%3===0?cream:red,0,[9,0,0]);
  box([x,-.837,1.456-.039*Math.abs(i-5)],[.222,.05,.239],i%3===0?cream:red);
}
box([0,0,.36],[2.05,1.24,.685],wood);
box([0,0,.713],[2.2,1.33,.091],dark);
for(let i=0;i<6;i++){
  const x=(i-2.5)*.32;
  taper([x,-.36,.849],.096,.14,.218,brass);
  ball([x,-.36,.976],[.144,.144,.074],i%2?cream:ivory,10);
}
for(const k of both)lampion(k*.921,-.675,1.008,.666);
await save('salt_stall');

// The bell is hung from a stepped canopy; the stone is inlaid with brass.
for(const k of both){
  const x=k*.899;
  box([x,0,.153],[.51,.514,.332],sandstone);
  cyl([x,0,1.071],.138,1.756,ivory,24);
  for(const h of [.355,1.405,1.879])cyl([x,0,h],.197,.132,gold,24);
  lampion(x,-.222,1.637,.73);
  rail([x,0,1.468],[.389*k,0,1.883],.043,green);
}
box([0,0,1.952],[2.42,.427,.186],green);
tileRoof(0,0,2.584,2.586,1.255,green);
for(const k of both)box([k*1.327,0,2.041],[.432,1.26,.078],green,0,[0,-29*k,0]);
cyl([0,0,1.787],.036,.34,brass);
taper([0,0,1.486],.29,.132,.383,brass,40);
hoop([0,0,1.291],.29,.037,gold,null,48);
ball([0,0,1.222],[.077,.077,.121],lamp);
await save('echo_portal');

shack(-.52,.26,.12,1.71,1.354,cream);
shack(.574,.502,.26,1.07,.711,sandstone);
for(let i=0;i<6;i++) {
  const x=-1.382+i*.494;
  cyl([x,-.279,-.511],.082,1.411,pine,10);
  box([x,-.149,.06],[.484,1.482,.138],wood);
}
for(let j=0;j<15;j++) {
  const x=-1.448+j*.193, h=.4+.23*Math.cos(j*1.62);
  ball([x,-.942,-h*.34],[.114,.132,h*.628],j%3?'63894e':'628552',10);
  ball([x,-1.03,-h*.72],[.054,.058,h*.38],j%2?'ad7bad':'795792',8);
}
await save('mill_house');
for(const z of [-.208,.208])hoop([0,z,0],.812,.059,pine,vertical,80);
radial(16,(u,v,a,i)=>{
  box([.816*u,0,.816*v],[.197,.536,.078],i%2?brass:green,0,[0,-a,0]);
  if(i%2===0)box([.442*u,0,.442*v],[.889,.082,.085],wood,0,[0,-a,0]);
});
cyl([0,0,0],.184,.566,brass,32,vertical);
cyl([0,-.306,0],.104,.083,dark,24,vertical);
await save('mill_wheel');

for(const k of both){
  box([k*.831,0,1.026],[.147,.237,2.052],iron);
  rod([[k*.831,0,1.699],[k*.831,0,2.255],[k*.63,0,2.448],[k*.206,0,2.448]],.111,copper);
  for(const h of [.186,.854,1.618,1.987])cyl([k*.831,0,h],.162,.131,brass,24);
  box([k*.842,-.128,.592],[.076,.072,.472],lamp);
}
for(let i=0;i<8;i++){
  const h=i*.169+.332;
  taper([0,0,h],.543,.714,.103,i%2?rust:dark,40);
  taper([0,0,h+.091],.718,.551,.085,copper,40);
}
for(const h of [.127,1.744])cyl([0,0,h],.718,.224,iron,40);
cyl([0,0,2.073],.282,.55,brass,32);
hoop([0,0,2.4],.27,.071,gold,null,48);
await save('bellows_tower');

for(const k of both) {
  box([k*.903,0,.96],[.261,.23,1.886],iron);
  box([k*.903,0,.127],[.529,.449,.254],rust);
  rail([k*.889,0,1.121],[.186*k,0,1.769],.069,brass);
  rail([k*.61,0,1.838],[k*.525,0,.879],.042,black);
}
box([0,0,1.889],[2.087,.366,.261],rust);
taper([0,0,.766],.402,.632,.652,iron,40,[18,0,0]);
cyl([0,-.116,1.081],.597,.085,lamp,40,[18,0,0]);
for(const k of both)cyl([.578*k,0,.8],.148,.21,brass,24,[0,90,0]);
for(const k of [-1,0,1])rod([[k*.077,-.276,1.093],[k*.087,-.748,.912],[k*.082,-.826,.401],[k*.179,-.911,.127]],.056,k?'!ff8b24':lamp);
await save('pour_station');

// Brass paper gallery and a planetary instrument for the lunar viaduct.
for(const k of both)for(const j of both){
  const x=k*1.058,y=j*.552;
  cyl([x,y,.92],.062,1.84,brass);
  for(const z of [.27,1.59,1.88])cyl([x,y,z],.096,.145,gold);
  ball([x,y,1.996],[.089,.089,.148],lamp);
}
for(const k of both) {
  rod([[-1.058,k*.534,1.95],[-.623,k*.534,1.694],[0,k*.534,1.626],[.623,k*.534,1.694],[1.058,k*.534,1.95]],.033,gold);
  for(let i=-3;i<=3;i++){
    const x=i*.258,h=1.465+i*i*.021;
    box([x,k*.536,h],[.208,.029,.374],i%3?paper:red,0,[k*18,0,i*6]);
    box([x,k*.536-.033,h],[.133,.034,.026],copper);
    ball([x,k*.536,h-.202],[.029,.031,.06],lamp,8);
  }
}
box([0,0,.018],[2.326,1.273,.095],gold);
await save('wind_gallery');

for(const r of [.367,.726,1.047])hoop([0,0,0],r,.032,gold,vertical,104);
hoop([0,0,0],.933,.044,brass,[26,23,0],104);
radial(24,(u,v,a,i)=>{
  box([.905*u,0,.905*v],[i%3?.107:.326,.044,.043],i%3?cream:brass,0,[0,-a,0]);
  if(i%6===0)ball([.715*u,0,.715*v],[.097,.097,.097],lamp);
});
ball([0,0,0],[.237,.237,.237],lamp,40);
await save('meridian_ring');
