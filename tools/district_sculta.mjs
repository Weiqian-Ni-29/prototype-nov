// Components of the four patrols. Bind to the game's boot, arm and leg
// pivots in animate_sculta, so every new figure supports all four clips.
import {box,cyl,taper,ball,hoop,rod,profile,save,both,vertical,radial,lampion,
  ink,jade,night,teal,copper,gold,brass,cream,paper,lamp,red,crimson,wood,dark,iron,roof,black} from './sculta_shapes.mjs';

const violet='563585', rose='bf3473', sky='499cb3', bone='f3d69a', orange='e55824';
function lens(x,y,z,r) {
  cyl([x,y,z],r,.095,brass,14,vertical);
  cyl([x,y-.06,z],r*.79,.06,black,14,vertical);
  ball([x,y-.095,z],[r*.55,.031,r*.55],lamp);
}
function sun(cx,y,z,r,count) {
  hoop([cx,y,z],r,.026,gold,vertical);
  radial(count,(u,v,a,i)=>{
    ball([cx+r*u,y,z+r*v],[.04,.04,.04],i%2?lamp:brass,8);
    if(!(i%2))box([cx+r*u,y,z+r*v],[.23,.044,.053],gold,0,[0,-a,0]);
  });
}
for (const [name,coat,trim] of [
  ['tide_scout',teal,orange],['anchor_elite',crimson,brass],['moss_doctor',jade,'9aba5c'],
  ['cliff_runner',orange,jade],['orchid_elite',rose,'f8c7bb'],['brass_clerk',night,brass],
  ['founder_elite',red,iron],['star_reader',violet,sky],['eclipse_elite',ink,violet]
]) {
  const elite=name.endsWith('_elite');
  taper([0,0,.803],.376,.285,.68,coat,12);
  cyl([0,0,.496],.38,.068,trim);
  cyl([0,0,.747],.349,.092,black);
  box([0,-.346,.752],[.19,.063,.122],brass,.017);
  for(const k of both){
    box([k*.123,-.298,.957],[.066,.048,.37],trim,0,[0,k*35,0]);
    ball([k*.356,0,1.082],[elite?.247:.158,.201,elite?.18:.115],elite?brass:trim);
    cyl([k*.356,0,1.045],elite?.229:.152,.053,coat,12);
    if(elite) ball([k*.356,-.205,1.103],[.054,.035,.057],lamp);
  }
  ball([0,0,1.388],[.309,.303,.316],black,16);
  for(const k of both)lens(.123*k,-.265,1.409,name==='brass_clerk'&&k===1?.14:.084);
  taper([0,0,1.201],.34,.286,.147,trim);
  if(name==='tide_scout'||name==='cliff_runner'){
    const wide=name==='tide_scout';
    taper([0,0,1.723],wide?.572:.408,.081,wide?.29:.144,wide?roof:bone,20);
    hoop([0,0,wide?1.578:1.654],wide?.562:.415,.036,trim);
    for(const k of both)box([.18*k,.355,1.395],[.142,.065,.845],trim,0,[31,22*k,14]);
    cyl([0,0,1.884],.067,.163,brass);
    if(wide)lens(0,-.353,1.69,.109);
    else for(const k of both)ball([.25*k,.058,1.825],[.063,.073,.304],crimson,10,[26,k*46,0]);
  } else if(name==='moss_doctor'||name==='orchid_elite'){
    taper([0,0,1.631],.392,.181,.144,coat);
    radial(elite?9:5,(u,v,a,i)=>{
      ball([.26*u,.26*v,1.771+(i%2)*.05],[.09,.146,elite?.342:.244],i%2?coat:trim,10,[0,47,a]);
    });
    ball([0,0,1.85],[.132,.132,.241],lamp);
    box([0,.304,1.074],[.76,.31,.72],wood,.045);
    for(const k of both){
      cyl([.398*k,.225,1.237],.101,.446,teal,12);
      cyl([.398*k,.225,1.464],.08,.079,brass);
    }
  } else if(name==='star_reader'||name==='eclipse_elite'){
    sun(0,.327,1.501,elite?.708:.532,12);
    taper([0,0,1.786],.335,elite?.22:.026,.408,trim,12);
    hoop([0,0,1.586],.344,.033,gold);
    if(elite){
      for(const k of both)rod([[.19*k,0,1.682],[.388*k,0,1.802],[.472*k,0,2.179]],.067,gold);
      lens(0,-.29,1.79,.119);
    }else ball([0,0,2.017],[.079,.079,.079],lamp);
  } else {
    ball([0,0,1.582],[.368,.37,.247],trim,16);
    hoop([0,0,1.526],.372,.04,brass);
    for(const k of both) {
      if(name==='brass_clerk'){
        box([k*.311,0,1.688],[.499,.143,.112],ink,0,[0,k*14,0]);
        box([k*.24,.299,1.269],[.181,.146,.744],cream,0,[0,k*23,0]);
      } else if(name==='anchor_elite'){
        hoop([k*.404,.124,1.383],.169,.047,brass,vertical,14);
        for(let j=0;j<3;j++)hoop([k*(.422+j*.048),-.214,1.264-j*.143],.096,.031,copper,j%2?[70,0,0]:vertical,12);
      } else {
        cyl([k*.318,.249,1.659],.105,.705,iron);
        cyl([k*.318,.249,2.037],.138,.098,copper);
        cyl([k*.318,.249,2.097],.079,.045,lamp);
      }
    }
    if(name==='anchor_elite')hoop([0,0,1.927],.182,.066,gold,vertical);
    if(name==='founder_elite')for(let j=-1;j<=1;j++)box([j*.099,-.346,1.652],[.054,.045,.107],lamp);
  }
  await save(name+'_body');
}

for(const name of ['dock_crab','coal_beetle']){
  const crab=name==='dock_crab';
  ball([0,0,.747],[.56,.622,.332],crab?red:iron,16);
  hoop([0,0,.813],.533,.052,brass);
  for(const k of both){
    rod([[.194*k,-.366,.769],[.181*k,-.556,1.064]],.048,copper);
    lens(.181*k,-.561,1.056,.115);
    if(crab) {
      rod([[.28*k,-.25,.737],[.64*k,-.41,.571],[.65*k,-.71,.784]],.103,brass);
      ball([.658*k,-.812,.82],[.231,.292,.208],orange);
      for(const h of both)taper([k*.652,-1.059,.829+.113*h],.128,.019,.395,red,10,[90+h*14,0,0]);
    } else {
      ball([.215*k,.034,.924],[.252,.577,.236],black);
      for(let j=0;j<3;j++)box([k*.213,j*.192-.106,1.15],[.212,.043,.029],lamp);
      cyl([.217*k,.341,1.185],.123,.393,copper);
      hoop([.217*k,.341,1.387],.123,.032,orange);
    }
  }
  if(crab)radial(8,(u,v)=>ball([.383*u,.383*v,1.0],[.067,.067,.057],gold,8));
  await save(name+'_body');
}
ball([0,.084,.768],[.384,.731,.357],sky);
ball([0,-.514,1.105],[.396,.39,.385],bone,16);
ball([0,-.782,.987],[.213,.257,.144],paper);
ball([0,-.984,1.025],[.113,.075,.062],black);
for(const k of both){
  taper([k*.242,-.428,1.551],.159,.021,.432,sky,8,[0,k*13,0]);
  lens(.172*k,-.817,1.181,.085);
  for(let i=0;i<3;i++)ball([k*.322,.43+i*.197,.967+i*.157],[.107,.232,.171],i===1?sky:paper);
}
hoop([0,-.396,.924],.426,.041,gold,[19,0,0]);
await save('cloud_hound_body');
