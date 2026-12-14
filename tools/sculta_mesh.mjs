// Sculta builds every solid, triangulates, computes normals and exports Y-up glTF.
// Batch equal finishes so a street of several hundred details costs a few draws.
import { mkdir, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import { pathToFileURL, fileURLToPath } from "node:url";
const engine = process.env.SCULTA_DIR
  ? pathToFileURL(resolve(process.env.SCULTA_DIR, "lib/index.mjs"))
  : new URL("../.local-tools/sculta/lib/index.mjs", import.meta.url);
const { exportMesh } = await import(engine);
const output = fileURLToPath(new URL("../game/assets/sculta/", import.meta.url));
const recipes = fileURLToPath(new URL("../test-results/sculta/", import.meta.url));
await mkdir(output, { recursive: true });
await mkdir(recipes, { recursive: true });
export { exportMesh, output, recipes };

function batch(name, source) {
  const len = source.readUInt32LE(12);
  const raw = JSON.parse(source.toString("utf8",20,20+len));
  const bin = source.subarray(28+len);
  const read = i => {
    const a = raw.accessors[i], view = raw.bufferViews[a.bufferView];
    const type = {5123:Uint16Array,5125:Uint32Array,5126:Float32Array}[a.componentType];
    if (!type || view.byteStride || !["SCALAR","VEC3"].includes(a.type)) throw Error("Unexpected accessor");
    return new type(bin.buffer, bin.byteOffset+(view.byteOffset||0)+(a.byteOffset||0), a.count*(a.type==="VEC3"?3:1));
  };
  const groups = new Map();
  for (const node of raw.nodes) {
    if (node.matrix || node.mesh==null) throw Error("Expected flat TRS nodes from Sculta");
    if (!node.extras?.sculta?.watertight) throw Error("Open solid "+node.name);
    const offset = node.translation || [0,0,0];
    const scale = node.scale || [1,1,1];
    if (scale.some(v=>v<=0)) throw Error("Unsupported reflection");
    const [qx,qy,qz,qw] = node.rotation || [0,0,0,1];
    function rotate(x,y,z) {
      const a=2*(qy*z-qz*y), b=2*(qz*x-qx*z), c=2*(qx*y-qy*x);
      return [x+qw*a+qy*c-qz*b, y+qw*b+qz*a-qx*c, z+qw*c+qx*b-qy*a];
    }
    for (const p of raw.meshes[node.mesh].primitives) {
      const m = raw.materials[p.material];
      const finish = m.name.split("_")[0];
      if (!groups.has(finish)) groups.set(finish,{pos:[],normal:[],colors:[],ids:[]});
      const group = groups.get(finish);
      const n = group.pos.length/3, pos = read(p.attributes.POSITION);
      const rgb = m.pbrMetallicRoughness.baseColorFactor.slice(0,3);
      const ns = read(p.attributes.NORMAL);
      for (let i=0;i<ns.length;i+=3) {
        const pt=rotate(pos[i]*scale[0],pos[i+1]*scale[1],pos[i+2]*scale[2]);
        group.pos.push(pt[0]+offset[0],pt[1]+offset[1],pt[2]+offset[2]);
        const x=ns[i]/scale[0],y=ns[i+1]/scale[1],z=ns[i+2]/scale[2];
        const d=Math.hypot(x,y,z);
        group.normal.push(...rotate(x/d,y/d,z/d));
      }
      for (let i=0;i<pos.length/3;i++) group.colors.push(...rgb);
      for (const id of read(p.indices)) group.ids.push(n+id);
    }
  }
  const primitives = [], chunks = [];
  const doc = {asset:raw.asset, scene:0, scenes:[{nodes:[0]}], nodes:[{name,mesh:0}],
    meshes:[{name,primitives}], buffers:[{byteLength:0}], bufferViews:[], accessors:[], materials:[]};
  function store(values,index=false,limits=false) {
    const data = index ? new Uint32Array(values) : new Float32Array(values);
    const chunk = Buffer.from(data.buffer);
    const a={bufferView:chunks.length,componentType:index?5125:5126,
      count:index?data.length:data.length/3, type:index?"SCALAR":"VEC3"};
    if (limits) {
      a.min=[Infinity,Infinity,Infinity]; a.max=[-Infinity,-Infinity,-Infinity];
      data.forEach((v,i)=> {const j=i%3; a.min[j]=Math.min(a.min[j],v); a.max[j]=Math.max(a.max[j],v)});
    }
    doc.bufferViews.push({buffer:0,byteLength:chunk.length,byteOffset:doc.buffers[0].byteLength,target:index?34963:34962});
    doc.buffers[0].byteLength+=chunk.length;
    chunks.push(chunk);
    return doc.accessors.push(a)-1;
  }
  for (const [finish,g] of groups) {
    const material = {name:finish,pbrMetallicRoughness:{metallicFactor:finish==="metal"?0.44:0.03,roughnessFactor:finish==="metal"?0.38:0.8}};
    if (finish==="light") material.emissiveFactor=[0.82,0.34,0.065];
    primitives.push({attributes:{POSITION:store(g.pos,false,true),NORMAL:store(g.normal),COLOR_0:store(g.colors)},
      indices:store(g.ids,true),material:doc.materials.push(material)-1});
  }
  return encode(doc,chunks);
}

export function encode(doc,chunks) {
  const json=Buffer.from(JSON.stringify(doc));
  const text=Buffer.alloc((json.length+3)&~3,32); json.copy(text);
  const words = (...arr) => Buffer.from(new Uint32Array(arr).buffer);
  const n=doc.buffers[0].byteLength;
  return Buffer.concat([words(0x46546c67,2,28+text.length+n,text.length,0x4e4f534a),text,words(n,0x004e4942),...chunks]);
}

export async function emit(name, lines) {
  if (process.argv.length>2 && !process.argv.slice(2).includes(name)) return;
  const recipe=lines.join("\n")+"\n";
  await writeFile(resolve(recipes,name+".sculta"),recipe);
  try {
    const bytes=Buffer.from(await exportMesh(recipe,"glb",{strict:true,scene:true}));
    const mesh=batch(name,bytes);
    const joint = /(_body$|^limb_|^(press_frame|rider|sash|boot|sleeve|handlamp|gauntlet|orb|gear|balance|needle)$)/.test(name);
    await writeFile(resolve(joint ? recipes : output,name+".glb"),mesh);
    console.log(name, lines.length, "solids", mesh.length,"bytes");
  } catch(e) {
    console.error(name, e.message.slice(0,380));
    process.exitCode=1;
  }
}
