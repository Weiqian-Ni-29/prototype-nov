// Build glTF clips from rigid poses. inst() in the Rust backend computes each
// transform and handles Z-up to Y-up conversion. Sculta exports no time axis, so
// we map these numbered instances to glTF LINEAR translation/rotation channels.
import { readFile, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import { encode, exportMesh, output, recipes } from "./sculta_mesh.mjs";
const parse = b => JSON.parse(b.toString("utf8", 20, 20+b.readUInt32LE(12)));
const vec = v => "("+v.map(x=>Number(x.toFixed(6))).join(",")+")";
const list = arr => "["+arr.map(vec).join(",")+"]";

async function animate(name, parts, clips) {
  if (process.argv.length > 2 && !process.argv.slice(2).includes(name)) return;
  const doc = {asset:{version:"2.0",generator:"Sculta + animate_sculta.mjs"},scene:0,
    scenes:[{nodes:[0]}], nodes:[{name:"Root", children:[]}], animations:[], meshes:[],
    materials:[],buffers:[{byteLength:0}],bufferViews:[],accessors:[]};
  const chunks = [], loaded = new Map(), ids = {Root:0};
  for (const [joint,asset,parent="Root"] of parts) {
    if (!loaded.has(asset)) {
      const glb = await readFile(resolve(recipes,asset+".glb")), raw = parse(glb);
      const mat=doc.materials.length, base=doc.accessors.length, start=doc.bufferViews.length;
      for (const view of raw.bufferViews) view.byteOffset+=doc.buffers[0].byteLength;
      for (const a of raw.accessors) a.bufferView+=start;
      for (const p of raw.meshes[0].primitives) {
        p.indices+=base;
        p.material+=mat;
        for (const key of Object.keys(p.attributes)) p.attributes[key]+=base;
      }
      doc.materials.push(...raw.materials);
      doc.bufferViews.push(...raw.bufferViews);
      doc.accessors.push(...raw.accessors);
      loaded.set(asset,doc.meshes.push(raw.meshes[0])-1);
      chunks.push(glb.subarray(28+glb.readUInt32LE(12)));
      doc.buffers[0].byteLength+=chunks.at(-1).length;
    }
    const node={name:joint,mesh:loaded.get(asset)};
    ids[joint]=doc.nodes.push(node)-1;
    (doc.nodes[ids[parent]].children ??= []).push(ids[joint]);
  }
  function track(values, type) {
    const chunk=Buffer.from(new Float32Array(values.flat()).buffer);
    const a={bufferView:doc.bufferViews.length,type,componentType:5126,count:values.length};
    if(type==="SCALAR") {a.min=[0];a.max=[Math.fround(values.at(-1))]}
    doc.bufferViews.push({buffer:0,byteLength:chunk.length,byteOffset:doc.buffers[0].byteLength});
    doc.buffers[0].byteLength+=chunk.length;
    chunks.push(chunk);
    return doc.accessors.push(a)-1;
  }
  for (const [clip, seconds, pose] of clips) {
    const intervals=16, frames=Array.from({length:intervals+1},(_,i)=>pose(i/intervals));
    // A local pivot marker for each joint. Mesh geometry stays shared between poses.
    const code=["pivot = box(0.08,0.06,0.12)"];
    for (const joint of Object.keys(frames[0])) {
      const at=list(frames.map(f=>f[joint][0])), rot=list(frames.map(f=>f[joint][1]));
      code.push('inst(pivot,at='+at+',rot='+rot+',name="'+joint+'")');
    }
    const recipe=code.join("\n")+"\n";
    await writeFile(resolve(recipes,name+"_"+clip+".sculta"),recipe);
    const samples=parse(Buffer.from(await exportMesh(recipe,"glb",{scene:true,strict:true})));
    const lookup=new Map(samples.nodes.map(v=>[v.name,v]));
    const anim={name:clip,samplers:[],channels:[]};
    const input=track(frames.map((_,i)=>seconds*i/intervals),"SCALAR");
    for (const joint of Object.keys(frames[0])) {
      const node=ids[joint];
      for (const path of ["translation","rotation"]) {
        const values=frames.map((_,i)=>{
          const pose=lookup.get(joint+"_"+i);
          if(!pose || pose.matrix || node==null) throw Error("Missing TRS for "+joint+" "+i);
          return pose[path]??(path==="rotation"?[0,0,0,1]:[0,0,0]);
        });
        if(!doc.animations.length) doc.nodes[node][path]=values[0];
        if(path==="translation" && joint!=="Body" && values.every(v=>v.toString()===doc.nodes[node][path].toString())) continue;
        const output=track(values,path==="rotation"?"VEC4":"VEC3");
        const sampler=anim.samplers.push({input,output,interpolation:"LINEAR"})-1;
        anim.channels.push({sampler,target:{node,path}});
      }
    }
    doc.animations.push(anim);
    console.log(name,clip,anim.channels.length,"channels,",frames.length,"Sculta poses");
  }
  await writeFile(resolve(output,name+".glb"),encode(doc,chunks));
}

function step(mode) {
  return t=>{
    const phase=t*Math.PI*2, swing=Math.sin(phase), wind=Math.cos(phase);
    const walking=mode==="walk", breathing=mode==="idle";
    const stride=walking?swing:0, punch=mode==="strike"?Math.sin(Math.PI*t)**3:0;
    const hit=mode==="hurt"?Math.sin(Math.PI*Math.sqrt(t)):0;
    const arm=-26+stride*31-66*punch+15*hit+3*wind;
    const lift=walking?.063*stride*stride:breathing?.012*(1-wind):0;
    return {
      Body:[[0,0,lift],[walking?8:3+12*punch-18*hit,-2*swing,walking?9*wind:-24*punch]],
      Tail:[[-.3,.07,1.12],[0,-12*wind-14*Number(walking),112+13*swing]],
      LeftBoot:[[-.175,0,.535],[-stride*38,0,3]],
      RightBoot:[[.175,0,.535],[stride*38,0,-3]],
      LeftArm:[[-.34,0,1.01],[-9-stride*32+21*punch+4*wind,14+10*hit,0]],
      RightArm:[[.34,-.06,1.01],[arm,-19-13*hit,0]],
      Lamp:[[0,0,-.445],[-arm+stride*21+8*wind,17,0]]
    };
  };
}
// The courier carries the lantern at arm's length. A planted boot stays on
// the deck as the hips pass over it. Solve the knee for each Sculta sample.
function hangLantern(roll,lean,arm,lag) {
  // Bring world up into the gripping hand's local space, then align the
  // hanging handle with it. Yaw around world up has no effect on gravity.
  const rad=Math.PI/180;
  let x=0, y=0, z=1;
  const undoRoll=angle=>{
    const c=Math.cos(rad*angle), s=Math.sin(rad*angle);
    [x,z]=[c*x-s*z,s*x+c*z];
  };
  const undoPitch=angle=>{
    const c=Math.cos(rad*angle), s=Math.sin(rad*angle);
    [y,z]=[c*y+s*z,-s*y+c*z];
  };
  undoRoll(roll);
  undoPitch(lean);
  undoRoll(-19);
  undoPitch(arm);
  return [Math.atan2(Math.hypot(x,y),z)/rad+lag,0,Math.atan2(x,-y)/rad];
}

function courierPose(mode) {
  return t=>{
    const a=t*Math.PI*2, sway=Math.sin(a), wind=Math.cos(a);
    const walk=mode==="walk", stride=walk?sway:0;
    const reach=mode==="strike"?Math.sin(Math.PI*t)**3:0;
    const recoil=mode==="hurt"?Math.sin(Math.PI*Math.sqrt(t)):0;
    const height=.925-.064*stride**2-.064*reach-.093*recoil;
    const lean=(walk?6:1.5)+11*reach-15*recoil;
    const twist=walk?8*stride:-5-18*reach;
    const p={
      Body:[[0,0,height],[lean,walk?2.6*wind:0,twist]],
      Head:[[0,-.014,.663+(walk?0:.006*wind)],[-7-lean*.68-4*recoil,1.6*sway,4-.5*twist+3*wind]],
      Ponytail:[[0,.201,.393],[4*wind,-7*sway-16*Number(walk),134+9*wind]],
      Tail:[[-.177,.06,.59],[9*sway,11*wind+6*recoil,151+9*sway-13*Number(walk)]],
      Cloak:[[0,.133,.022],[16+6*sway+12*Number(walk),-9+6*wind,4*sway]]
    };
    for(const k of [-1,1]){
      const side=k<0?"Left":"Right";
      const footY=k*(walk?-.341*stride:.083+.033*reach);
      const footZ=.105+(walk?.132*Math.max(0,k*wind)**2:0);
      const dy=height-footZ;
      const angle=Math.atan2(footY,dy)*180/Math.PI;
      const bend=Math.acos(Math.min(1,Math.hypot(footY,dy)/.84))*180/Math.PI;
      p[side+"Thigh"]=[[k*.12,0,height],[angle-bend,0,k*5]];
      p[side+"Boot"]=[[0,0,-.42],[2*bend,0,0]];
      p[side+"Foot"]=[[0,0,-.42],[-angle-bend,0,0]];
      p[side+"Hem"]=[[k*.115,-.137,.022],[Math.min(-14,angle-bend-5)-lean,-k*6,k*25]];
      // Breathe through the shoulder, with a small opposing motion of the
      // free arm. The grip and lamp still compensate in the parent's space.
      const shoulder=(k>0?-21+13*stride-51*reach+8*recoil:6-25*stride+21*reach+11*recoil)
        + (mode==="idle"?k*1.9*sway:0);
      const elbow=k>0?-54+4*wind+32*reach:-15+3*wind-19*recoil;
      p[side+"Arm"]=[[k*.254,0,.499],[shoulder,-k*(k>0?19:15),0]];
      p[side+"Grip"]=[[0,0,-.294],[elbow,0,0]];
      if(k>0) p.Lamp=[[0,0,-.277],hangLantern(p.Body[1][1],lean,shoulder+elbow,3*sway+10*stride-13*reach)];
    }
    return p;
  };
}

await animate("courier", [
  ["Body","rider"],["Head","rider_head_body","Body"],["Ponytail","rider_mane_body","Head"],
  ["Tail","sash","Body"],["Cloak","rider_coat_body","Body"],
  ...["Left","Right"].flatMap(side=>[
    [side+"Arm","sleeve","Body"],[side+"Grip","rider_grip_body",side+"Arm"],
    [side+"Hem","rider_"+side.toLowerCase()+"_body","Body"],
    [side+"Thigh","rider_thigh_body"],[side+"Boot","rider_boot_body",side+"Thigh"],
    [side+"Foot","rider_foot_body",side+"Boot"]
  ]),["Lamp","handlamp","RightGrip"]
],["idle","walk","strike","hurt"].map((clip,i)=>[clip,[3.2,.56,.54,.36][i],courierPose(clip)]));
for(const [name,source,seconds,degrees] of [
  ["mill","gear",14,t=>360*t],["pendulum","balance",7,t=>7*Math.sin(2*Math.PI*t)],
  ["dial","needle",60,t=>360*t]
]) await animate(name,[["Rotor",source]],[
  ["turn",seconds,t=>({Rotor:[[0,0,0],[name==="mill"?90:0,degrees(t),0]]})]
]);

await animate("junk",[["Hull","junk_body"]],[["turn",4.1,t=>{
  const phase=t*2*Math.PI;
  return {Hull:[[0,0,.078*Math.sin(phase*2)],[3*Math.sin(phase),4.5*Math.cos(phase*2),0]]};
}]]);
await animate("press",[["Frame","press_frame"],["Seal","press_body"]],[["turn",4.6,t=>({
  Seal:[[0,0,-.73*Math.sin(t*Math.PI)**12],[0,0,0]]
})]]);
await animate("skiff",[["Hull","skiff_body"],["Port","port_body"],["Starboard","starboard_body"]],[
  ["glide",1.16,t=>{
    const angle=7+15*Math.sin(Math.PI*2*t);
    return {Port:[[-.49,0,-.073],[0,angle,0]],Starboard:[[.49,0,-.073],[0,-angle,0]]};
  }]
]);

// A shared armature for the other travelers. These rigs carry a glowing seal.
for(const id of ["marshal","jadeguard","apothecary","watchman","regent","scout",
  "tide_scout","anchor_elite","moss_doctor","cliff_runner","orchid_elite",
  "brass_clerk","founder_elite","star_reader","eclipse_elite"]){
  await animate(id,[
    ["Body",id+"_body"],["LeftBoot","boot","Body"],["RightBoot","boot","Body"],
    ["LeftArm","gauntlet","Body"],["RightArm","gauntlet","Body"],["Lamp","orb","RightArm"]
  ],["idle","walk","strike","hurt"].map((clip,i)=>[clip,[2.73,.59,.54,.36][i],t=>{
    const pose=step(clip)(t);
    delete pose.Tail;
    pose.Lamp[0]=[0,-.106,-.497];
    pose.RightArm[1][0]-=23;
    return pose;
  }]));
}

// The game positions the pivot at the live screen-space endpoints. All spin,
// rocking, depth excursion and mechanical feed angles live in the GLB.
function flip(t, start, finish, swing, faceDown=false) {
  const p=Math.min(1,Math.max(0,(t-start)/(finish-start)));
  const turn=p*p*(3-2*p), arc=Math.sin(Math.PI*t);
  const brake=Math.sin(3*Math.PI*t)*arc;
  return {Leaf:[[0,-arc*.7,0],[-18*arc+brake*8,swing*arc,180*(faceDown?1:1-turn)-brake*6]]};
}
await animate("folio",[["Leaf","folio_body"]],[
  ["deal",.71,t=>flip(t,.17,.65,12)],
  ["spread",.71,t=>flip(t,0,1,-8,true)],
  ["unseal",.45,t=>flip(t,.16,.84,-9)]
]);
await animate("feed",[["Cog","ratchet_body"]],[["feed",.27,t=>({
  Cog:[[0,0,0],[0,135*(1-(1-t)**3),0]]
})]]);

for (const id of ["boar","crawler","dock_crab","coal_beetle","cloud_hound"]) {
  const limbs=[],legs=["boar","cloud_hound"].includes(id)?2:4;
  for(const k of [-1,1]) for(let i=0;i<legs;i++){
    const bone=(k<0?"Left":"Right")+i;
    limbs.push([bone,legs===2?"boot":k<0?"limb_left":"limb_right","Body"]);
  }
  await animate(id,[["Body",id+"_body"],...limbs],["idle","walk","strike","hurt"].map((clip,idx)=>[clip,[1.8,.49,.54,.36][idx],t=>{
    const swing=Math.sin(t*Math.PI*2), peak=Math.sin(Math.PI*t)**3;
    const stride=clip==="walk"?swing:0, hit=clip==="hurt"?peak:0, charge=clip==="strike"?peak:0;
    const pose={Body:[[0,-charge*.15,.044*stride**2+.123*hit],[2*swing+11*charge-16*hit,3*stride,2*swing]]};
    for (const [bone] of limbs) {
      const k=bone.startsWith("Left")?-1:1, i=Number(bone.at(-1));
      const turn=k*(i%2?1:-1)*stride;
      pose[bone]=[[k*.269,(i-(legs-1)/2)*(legs===2?.788:.21),legs===2?.53:.632],
        [28*turn+12*hit,0,legs===2?0:k*(i-1.5)*26+turn*22]];
    }
    return pose;
  }]));
}
