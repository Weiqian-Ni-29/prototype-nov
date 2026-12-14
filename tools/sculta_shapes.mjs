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
export { ink, jade, night, teal, copper, gold, brass, cream, paper, lamp, red, crimson, wood, dark, iron, roof, blue, black,
  part, box, cyl, taper, ball, hoop, rod, profile, lathe, save, both, vertical, radial, lampion };
