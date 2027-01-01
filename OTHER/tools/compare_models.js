#!/usr/bin/env node
/*
 * compare_models.js — compares Java source meshes with ported GMod .mdl models
 * and finds the coordinate transform the port used for each model
 * (scale, rotation/axis permutation, offset).
 *
 * Usage:
 *   node OTHER/tools/compare_models.js [--assets=<java meshes dir>] [--out=<json path>]
 *
 * Default Java meshes dir is the temporary clone of Woowzcore-very-very-very-old.
 * No dependencies (Node.js >= 16). Reads OBJ, .mesh (JSON), binary FBX 7.x, MDL header + VVD.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ADDON_ROOT = path.resolve(__dirname, '..', '..');
const argv = process.argv.slice(2);
function arg(name, def) {
  const hit = argv.find(x => x.startsWith('--' + name + '='));
  return hit ? hit.slice(name.length + 3) : def;
}
const JAVA_ASSETS = arg('assets', 'C:/Users/Woowz11/AppData/Local/Temp/opencode/woowz/Woowzcore-very-very-very-old/src/main/resources/assets/meshes');
const OUT_FILE = arg('out', path.join(ADDON_ROOT, 'OTHER', 'AITRASH', 'context', 'model_transform_diff.json'));
const MODELS_DIR = path.join(ADDON_ROOT, 'models');

/* Java mesh -> ported MDL. Java names are files in assets/meshes. */
const MODELS = [
  { id: 'cube',      java: 'cube.mesh',   mdl: 'woowz11/other/woowzcore/cube.mdl',    note: 'user called it woowzcore_cube.obj (source is cube.mesh)' },
  { id: 'square',    java: 'square.mesh', mdl: 'woowz11/other/woowzcore/square.mdl',  note: 'user called it woowzcore_square.obj (source is square.mesh); symmetric plate: 2 axis maps give identical textured geometry', preferPipelineRotation: true },
  { id: 'car',       java: 'test.obj',    mdl: 'woowz11/other/woowzcore/car.mdl' },
  { id: 'teapot',    java: '131.obj',     mdl: 'woowz11/other/woowzcore/teapot.mdl' },
  { id: 'pear',      java: 'test3.obj',   mdl: 'woowz11/other/woowzcore/pear.mdl' },
  { id: 'platonic',  java: 'test2.obj',   mdl: 'woowz11/other/woowzcore/platonic.mdl' },
  { id: 'statue',    java: 'neyznaha.obj', mdl: 'woowz11/other/woowzcore_statue.mdl' },
  { id: 'blocky',    java: 'test4.obj',   mdl: 'woowz11/other/woowzcore/blocky.mdl' },
  { id: 'orb',       java: 'test5.fbx',   mdl: 'woowz11/other/woowzcore/orb.mdl',    note: 'source FBX is much denser than ported model (decimated in Blender); geometry close, scale ~1' },
  { id: 'skysphere', java: 'skysphere.fbx', mdl: 'woowz11/other/skysphere.mdl', note: 'sphere: geometry is rotation-symmetric, rotation cannot be derived from positions; user changed only scale/position -> same pipeline rotation as other FBX/OBJ models', preferPipelineRotation: true, symmetric: true },
  { id: 'compass',   java: 'arrow.obj',   mdl: 'woowz11/other/woowzcore_compass.mdl' },
  { id: 'sphere',    java: 'sphere.obj',  mdl: 'woowz11/other/sphere.mdl', extra: true, note: 'not in user list; ported sphere.mdl is a separate quad-sphere ($scale 4), while Java sphere.obj is an icosphere: different mesh/UV, only usable as a substitute' }
];
/* Rotation produced by the port pipeline (Blender import + SMD/VVD export) when only scale/position were edited. */
const PIPELINE_AXIS_MAP = 'mdlX=+srcZ, mdlY=+srcX, mdlZ=+srcY';
const NOT_PORTED = [
  { java: 'woowzcore_floor.obj', note: 'no source mesh in Java repo either; floor is a port addition' }
];

/* ============================ SOURCE MESH PARSERS ============================ */

function computeBounds(vertices) {
  const n = vertices.length / 3;
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < n; i++) {
    for (let k = 0; k < 3; k++) {
      const v = vertices[i * 3 + k];
      if (v < min[k]) min[k] = v;
      if (v > max[k]) max[k] = v;
    }
  }
  return { min, max, size: [max[0] - min[0], max[1] - min[1], max[2] - min[2]], center: [(min[0] + max[0]) / 2, (min[1] + max[1]) / 2, (min[2] + max[2]) / 2] };
}

function parseOBJ(file) {
  const text = fs.readFileSync(file, 'latin1');
  const v = [], vt = [], vn = [];
  const corners = [];
  for (const line of text.split(/\r?\n/)) {
    const t = line.trim();
    if (!t) continue;
    if (t.startsWith('v ')) {
      const p = t.split(/\s+/);
      v.push(+p[1], +p[2], +p[3]);
    } else if (t.startsWith('vt ')) {
      const p = t.split(/\s+/);
      vt.push(+p[1], +p[2]);
    } else if (t.startsWith('vn ')) {
      const p = t.split(/\s+/);
      vn.push(+p[1], +p[2], +p[3]);
    } else if (t.startsWith('f ')) {
      const p = t.split(/\s+/).slice(1);
      for (const c of p) {
        const parts = c.split('/');
        const vi = parseInt(parts[0], 10) - 1;
        if (vi < 0) continue;
        const ti = parts[1] ? parseInt(parts[1], 10) - 1 : -1;
        const ni = parts[2] ? parseInt(parts[2], 10) - 1 : -1;
        corners.push({
          p: [v[vi * 3], v[vi * 3 + 1], v[vi * 3 + 2]],
          // Java GetUVFromAIMesh: v -> 1 - v
          n: (ni >= 0 && vi >= 0) ? [vn[ni * 3], vn[ni * 3 + 1], vn[ni * 3 + 2]] : null,
          uv: (ti >= 0) ? [vt[ti * 2], 1 - vt[ti * 2 + 1]] : null
        });
      }
    }
  }
  return { vertices: Float64Array.from(v), corners, format: 'obj' };
}

function parseMesh(file) {
  const raw = fs.readFileSync(file, 'utf8')
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '')
    .replace(/1\/3/g, '0.3333333333')
    .replace(/2\/3/g, '0.6666666667')
    .replace(/,\s*([}\]])/g, '$1');
  const j = JSON.parse(raw);
  const src = j.Vertices || [];
  // MeshManager.Load: for .mesh JSON z (and normal z) is negated
  const vertices = new Float64Array(src.length);
  for (let i = 0; i < src.length; i++) vertices[i] = (i % 3 === 2) ? -src[i] : src[i];
  const normals = (Array.isArray(j.Normals) && j.Normals.length >= src.length) ? Float64Array.from(j.Normals.slice(0, src.length)) : null;
  if (normals) for (let i = 2; i < normals.length; i += 3) normals[i] = -normals[i];
  const uvs = (Array.isArray(j.UV) && j.UV.length >= (src.length / 3) * 2) ? Float32Array.from(j.UV.slice(0, (src.length / 3) * 2)) : null;
  let corners = null;
  if (normals || uvs) {
    corners = [];
    const n = vertices.length / 3;
    for (let i = 0; i < n; i++) {
      corners.push({
        p: [vertices[i * 3], vertices[i * 3 + 1], vertices[i * 3 + 2]],
        n: normals ? [normals[i * 3], normals[i * 3 + 1], normals[i * 3 + 2]] : null,
        uv: uvs ? [uvs[i * 2], uvs[i * 2 + 1]] : null
      });
    }
  }
  return { vertices, corners, format: 'mesh' };
}

/* ---- binary FBX 7.x (32-bit offsets) with node transforms baked (Assimp PreTransformVertices) ---- */
function parseFBX(file) {
  const buf = fs.readFileSync(file);
  const ver = buf.readUInt32LE(23);
  const is64 = ver >= 7500;
  let pos = 27;
  function readProp(t) {
    switch (t) {
      case 'Y': { const v = buf.readInt16LE(pos); pos += 2; return { t, v }; }
      case 'C': { const v = buf.readUInt8(pos); pos += 1; return { t, v }; }
      case 'I': { const v = buf.readInt32LE(pos); pos += 4; return { t, v }; }
      case 'F': { const v = buf.readFloatLE(pos); pos += 4; return { t, v }; }
      case 'D': { const v = buf.readDoubleLE(pos); pos += 8; return { t, v }; }
      case 'L': { const v = buf.readBigInt64LE(pos); pos += 8; return { t, v }; }
      case 'S': case 'R': {
        const len = buf.readUInt32LE(pos); pos += 4;
        const v = buf.slice(pos, pos + len); pos += len;
        return { t, v: t === 'S' ? v.toString('latin1') : v };
      }
      case 'f': case 'i': case 'l': case 'd': case 'b': {
        const arrLen = buf.readUInt32LE(pos); pos += 4;
        const enc = buf.readUInt32LE(pos); pos += 4;
        const compLen = buf.readUInt32LE(pos); pos += 4;
        let raw = buf.slice(pos, pos + compLen); pos += compLen;
        if (enc === 1) raw = zlib.inflateSync(raw);
        let v;
        if (t === 'f') { v = new Float32Array(arrLen); for (let k = 0; k < arrLen; k++) v[k] = raw.readFloatLE(k * 4); }
        else if (t === 'd') { v = new Float64Array(arrLen); for (let k = 0; k < arrLen; k++) v[k] = raw.readDoubleLE(k * 8); }
        else if (t === 'i') { v = new Int32Array(arrLen); for (let k = 0; k < arrLen; k++) v[k] = raw.readInt32LE(k * 4); }
        else if (t === 'l') { v = new BigInt64Array(arrLen); for (let k = 0; k < arrLen; k++) v[k] = raw.readBigInt64LE(k * 8); }
        else v = raw;
        return { t, v, len: arrLen };
      }
      default: throw new Error('FBX: unknown property type ' + t + ' at ' + (pos - 1));
    }
  }
  function readNode() {
    let endOffset, numProps, propLen, nameLen;
    if (is64) {
      endOffset = Number(buf.readBigUInt64LE(pos)); pos += 8;
      numProps = Number(buf.readBigUInt64LE(pos)); pos += 8;
      propLen = Number(buf.readBigUInt64LE(pos)); pos += 8;
      nameLen = buf.readUInt8(pos); pos += 1;
    } else {
      endOffset = buf.readUInt32LE(pos); pos += 4;
      numProps = buf.readUInt32LE(pos); pos += 4;
      propLen = buf.readUInt32LE(pos); pos += 4;
      nameLen = buf.readUInt8(pos); pos += 1;
    }
    if (endOffset === 0) return null;
    const name = buf.slice(pos, pos + nameLen).toString('latin1');
    pos += nameLen;
    const props = [];
    const propStart = pos;
    for (let i = 0; i < numProps; i++) props.push(readProp(String.fromCharCode(buf[pos++])));
    pos = propStart + propLen;
    const children = [];
    while (pos < endOffset) {
      const c = readNode();
      if (!c) break;
      children.push(c);
    }
    pos = endOffset;
    return { name, props, children };
  }
  const top = [];
  while (pos < buf.length - 13) {
    const n = readNode();
    if (!n) break;
    top.push(n);
  }
  const objects = top.find(n => n.name === 'Objects');
  const connections = top.find(n => n.name === 'Connections');
  const models = new Map(); // id string -> model node
  if (objects) for (const c of objects.children) {
    if (c.name === 'Model') models.set(String(c.props[0].v), c);
  }
  const parentOf = new Map(); // model id -> parent id console
  const geomModel = new Map(); // geometry id -> model id
  if (connections) for (const c of connections.children) {
    if (c.name !== 'C' || c.props[0].v !== 'OO') continue;
    const child = String(c.props[1].v), parent = String(c.props[2].v);
    if (models.has(child)) parentOf.set(child, parent);
    else geomModel.set(child, parent);
  }
  function numProp(node, key, def) {
    const p70 = node.children.find(x => x.name === 'Properties70');
    if (!p70) return def;
    const hit = p70.children.find(x => x.props[0] && x.props[0].v === key);
    if (!hit) return def;
    return hit.props.slice(4).map(x => Number(x.v));
  }
  function localMatrix(model) {
    const t = numProp(model, 'Lcl Translation', [0, 0, 0]);
    const r = numProp(model, 'Lcl Rotation', [0, 0, 0]);
    const s = numProp(model, 'Lcl Scaling', [1, 1, 1]);
    const post = numProp(model, 'PostRotation', [0, 0, 0]);
    const pre = numProp(model, 'PreRotation', [0, 0, 0]);
    const rotOffset = numProp(model, 'RotationOffset', [0, 0, 0]);
    if (post.some(x => x) || pre.some(x => x) || rotOffset.some(x => x)) {
      console.error('  [warn] FBX model has PreRotation/PostRotation/RotationOffset; using main rotation only');
    }
    const [rx, ry, rz] = r.map(d => d * Math.PI / 180);
    // FBX default Euler XYZ: column vector, X then Y then Z => Rz * Ry * Rx
    const cx = Math.cos(rx), sx = Math.sin(rx), cy = Math.cos(ry), sy = Math.sin(ry), cz = Math.cos(rz), sz = Math.sin(rz);
    const Rx = [1, 0, 0, 0, cx, -sx, 0, sx, cx];
    const Ry = [cy, 0, sy, 0, 1, 0, -sy, 0, cy];
    const Rz = [cz, -sz, 0, sz, cz, 0, 0, 0, 1];
    const R = mul3(Rz, mul3(Ry, Rx));
    const M = [R[0] * s[0], R[1] * s[1], R[2] * s[2], t[0],
               R[3] * s[0], R[4] * s[1], R[5] * s[2], t[1],
               R[6] * s[0], R[7] * s[1], R[8] * s[2], t[2],
               0, 0, 0, 1];
    return M;
  }
  function mul3(a, b) {
    return [
      a[0] * b[0] + a[1] * b[3] + a[2] * b[6], a[0] * b[1] + a[1] * b[4] + a[2] * b[7], a[0] * b[2] + a[1] * b[5] + a[2] * b[8],
      a[3] * b[0] + a[4] * b[3] + a[5] * b[6], a[3] * b[1] + a[4] * b[4] + a[5] * b[7], a[3] * b[2] + a[4] * b[5] + a[5] * b[8],
      a[6] * b[0] + a[7] * b[3] + a[8] * b[6], a[6] * b[1] + a[7] * b[4] + a[8] * b[7], a[6] * b[2] + a[7] * b[5] + a[8] * b[8]
    ];
  }
  function worldMatrix(modelId) {
    let M = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
    let cur = modelId, guard = 0;
    const chain = [];
    while (cur && models.has(cur) && guard++ < 32) {
      chain.push(cur);
      cur = parentOf.get(cur);
    }
    for (let i = chain.length - 1; i >= 0; i--) {
      const L = localMatrix(models.get(chain[i]));
      M = mul4(M, L);
    }
    return { M, chain: chain.map(id => models.get(id).props[1].v) };
  }
  function mul4(a, b) {
    const o = new Array(16).fill(0);
    for (let r = 0; r < 4; r++) for (let c = 0; c < 4; c++) for (let k = 0; k < 4; k++) o[r * 4 + c] += a[r * 4 + k] * b[k * 4 + c];
    return o;
  }
  const all = [];
  let uvData = null;
  const modelsUsed = [];
  if (objects) for (const geo of objects.children) {
    if (geo.name !== 'Geometry') continue;
    const vNode = geo.children.find(x => x.name === 'Vertices');
    if (!vNode) continue;
    const raw = vNode.props[0].v;
    const gid = String(geo.props[0].v);
    const mid = geomModel.get(gid);
    let M = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
    if (mid && models.has(mid)) {
      const w = worldMatrix(mid);
      M = w.M; modelsUsed.push(w.chain.join(' > '));
    }
    for (let i = 0; i < raw.length; i += 3) {
      const x = raw[i], y = raw[i + 1], z = raw[i + 2];
      all.push(M[0] * x + M[1] * y + M[2] * z + M[3], M[4] * x + M[5] * y + M[6] * z + M[7], M[8] * x + M[9] * y + M[10] * z + M[11]);
    }
  }
  return { vertices: Float64Array.from(all), uvs: uvData, format: 'fbx', fbxVersion: ver, fbxModels: modelsUsed };
}

function loadSource(file) {
  const ext = path.extname(file).toLowerCase();
  if (ext === '.obj') return parseOBJ(file);
  if (ext === '.mesh') return parseMesh(file);
  if (ext === '.fbx') return parseFBX(file);
  throw new Error('unsupported source format ' + ext);
}

/* ============================ MDL / VVD ============================ */

function readVec3(b, off) { return [b.readFloatLE(off), b.readFloatLE(off + 4), b.readFloatLE(off + 8)]; }

function parseMDL(mdlPath) {
  const b = fs.readFileSync(mdlPath);
  if (b.slice(0, 4).toString('latin1') !== 'IDST') throw new Error('not an MDL: ' + mdlPath);
  const header = {
    version: b.readInt32LE(4),
    checksum: b.readUInt32LE(8),
    name: b.slice(12, 76).toString('latin1').replace(/\0.*$/, '').trim(),
    length: b.readInt32LE(0x4C),
    eye: readVec3(b, 0x50),
    hullMin: readVec3(b, 0x68), hullMax: readVec3(b, 0x74),
    viewBbMin: readVec3(b, 0x80), viewBbMax: readVec3(b, 0x8C),
    flags: b.readInt32LE(0x98)
  };
  const vvdPath = mdlPath.replace(/\.mdl$/i, '.vvd');
  if (!fs.existsSync(vvdPath)) throw new Error('missing VVD for ' + mdlPath);
  const v = fs.readFileSync(vvdPath);
  if (v.slice(0, 4).toString('latin1') !== 'IDSV') throw new Error('bad VVD: ' + vvdPath);
  const numLODs = v.readInt32LE(0x0C);
  const lod0Verts = v.readInt32LE(0x10);
  const vertexDataStart = v.readInt32LE(0x38);
  const vertices = new Float64Array(lod0Verts * 3);
  const normals = new Float32Array(lod0Verts * 3);
  const uvs = new Float32Array(lod0Verts * 2);
  for (let i = 0; i < lod0Verts; i++) {
    const o = vertexDataStart + i * 48 + 16;
    vertices[i * 3] = v.readFloatLE(o);
    vertices[i * 3 + 1] = v.readFloatLE(o + 4);
    vertices[i * 3 + 2] = v.readFloatLE(o + 8);
    normals[i * 3] = v.readFloatLE(o + 12);
    normals[i * 3 + 1] = v.readFloatLE(o + 16);
    normals[i * 3 + 2] = v.readFloatLE(o + 20);
    uvs[i * 2] = v.readFloatLE(o + 24);
    uvs[i * 2 + 1] = v.readFloatLE(o + 28);
  }
  return { header, vertices, normals, uvs, vvd: { numLODs, lod0Verts, vertexDataStart } };
}

/* ============================ TRANSFORM FIT ============================ */

function makeRotations() {
  const perms = [[0, 1, 2], [1, 2, 0], [2, 0, 1], [0, 2, 1], [2, 1, 0], [1, 0, 2]];
  const detSign = { '0,1,2': 1, '1,2,0': 1, '2,0,1': 1, '0,2,1': -1, '2,1,0': -1, '1,0,2': -1 };
  const out = [];
  for (const perm of perms) for (let s = 0; s < 8; s++) {
    const signs = [(s & 1) ? -1 : 1, (s & 2) ? -1 : 1, (s & 4) ? -1 : 1];
    if (detSign[perm.join(',')] * signs[0] * signs[1] * signs[2] !== 1) continue;
    const rows = [[0, 0, 0], [0, 0, 0], [0, 0, 0]];
    for (let i = 0; i < 3; i++) rows[i][perm[i]] = signs[i];
    out.push({ rows, perm, signs });
  }
  return out;
}
const AXIS_NAME = ['x', 'y', 'z'];
function rotName(rot) {
  return [0, 1, 2].map(i => `mdl${AXIS_NAME[i].toUpperCase()}=${rot.signs[i] > 0 ? '+' : '-'}src${AXIS_NAME[rot.perm[i]].toUpperCase()}`).join(', ');
}
function applyRot(rot, x, y, z) {
  const R = rot.rows;
  return [R[0][0] * x + R[0][1] * y + R[0][2] * z, R[1][0] * x + R[1][1] * y + R[1][2] * z, R[2][0] * x + R[2][1] * y + R[2][2] * z];
}
function mappedBounds(rot, min, max) {
  const mn = [0, 0, 0], mx = [0, 0, 0];
  for (let i = 0; i < 3; i++) {
    const a = rot.signs[i] * min[rot.perm[i]], b = rot.signs[i] * max[rot.perm[i]];
    mn[i] = Math.min(a, b); mx[i] = Math.max(a, b);
  }
  return { min: mn, max: mx, size: [mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]] };
}

function fitBBox(rot, srcBounds, mdlBounds) {
  const m = mappedBounds(rot, srcBounds.min, srcBounds.max);
  const maxSrc = Math.max(...m.size, 1e-12);
  const maxMdl = Math.max(...mdlBounds.size, 1e-12);
  let sNum = 0, sDen = 0, valid = 0;
  const zeroAxes = [];
  for (let i = 0; i < 3; i++) {
    const a = m.size[i], b = mdlBounds.size[i];
    if (a <= 1e-6 * maxSrc) {
      // source is flat along this axis; MDL may add thickness
      if (b > 0.05 * maxMdl) return { valid: false, reason: `flat source axis mapped to thick MDL axis ${AXIS_NAME[i]}` };
      zeroAxes.push({ axis: i, thickness: b });
      continue;
    }
    if (b <= 1e-6 * maxMdl) return { valid: false, reason: `non-zero source axis mapped to flat MDL axis ${AXIS_NAME[i]}` };
    sNum += a * b; sDen += a * a; valid++;
  }
  if (!valid) return { valid: false, reason: 'no measurable axes' };
  const s = sNum / sDen;
  let maxRel = 0, sumSq = 0, nErr = 0;
  const rels = [null, null, null];
  for (let i = 0; i < 3; i++) {
    const a = m.size[i], b = mdlBounds.size[i];
    if (a <= 1e-6 * maxSrc) { rels[i] = { thickness: b, rel: b / maxMdl }; maxRel = Math.max(maxRel, b / Math.max(s * maxSrc, 1e-12)); continue; }
    const rel = Math.abs(s * a - b) / Math.max(b, 1e-12);
    rels[i] = { ratio: b / a, rel };
    maxRel = Math.max(maxRel, rel);
    sumSq += rel * rel; nErr++;
  }
  const srcCenter = srcBounds.center, mdlCenter = mdlBounds.center;
  const mappedCenter = applyRot(rot, srcCenter[0], srcCenter[1], srcCenter[2]).map(v => v * s);
  const offset = [mdlCenter[0] - mappedCenter[0], mdlCenter[1] - mappedCenter[1], mdlCenter[2] - mappedCenter[2]];
  return {
    valid: true, rot, scale: s, offset,
    axisRatios: rels, zeroSourceAxes: zeroAxes,
    score: maxRel, rms: Math.sqrt(sumSq / Math.max(nErr, 1))
  };
}

/* ---------- spatial hash for nearest-vertex checks ---------- */
function buildGrid(vertices) {
  const n = vertices.length / 3;
  const b = computeBounds(vertices);
  const diag = Math.hypot(b.size[0], b.size[1], b.size[2]) || 1;
  const cell = diag / 40;
  const map = new Map();
  const inv = 1 / cell;
  const key = (x, y, z) => x * 73856093 ^ y * 19349663 ^ z * 83492791;
  for (let i = 0; i < n; i++) {
    const x = Math.floor(vertices[i * 3] * inv), y = Math.floor(vertices[i * 3 + 1] * inv), z = Math.floor(vertices[i * 3 + 2] * inv);
    const k = key(x, y, z);
    let arr = map.get(k);
    if (!arr) { arr = []; map.set(k, arr); }
    arr.push(i);
  }
  return { vertices, cell, inv, map, key, diag, bounds: b };
}
function nearestDist2(grid, qx, qy, qz, maxRings) {
  const inv = grid.inv, cx = Math.floor(qx * inv), cy = Math.floor(qy * inv), cz = Math.floor(qz * inv);
  let best = Infinity;
  const V = grid.vertices;
  for (let r = 0; r <= maxRings; r++) {
    if (r > 0 && best <= (r - 1) * (r - 1) * grid.cell * grid.cell) break;
    for (let dx = -r; dx <= r; dx++) for (let dy = -r; dy <= r; dy++) for (let dz = -r; dz <= r; dz++) {
      if (Math.max(Math.abs(dx), Math.abs(dy), Math.abs(dz)) !== r) continue;
      const arr = grid.map.get(grid.key(cx + dx, cy + dy, cz + dz));
      if (!arr) continue;
      for (let k = 0; k < arr.length; k++) {
        const i = arr[k] * 3;
        const ex = V[i] - qx, ey = V[i + 1] - qy, ez = V[i + 2] - qz;
        const d2 = ex * ex + ey * ey + ez * ez;
        if (d2 < best) best = d2;
      }
    }
  }
  return best;
}

function shapeCheck(fit, srcVertices, mdlGrid, sampleLimit) {
  const n = srcVertices.length / 3;
  const stride = Math.max(1, Math.floor(n / (sampleLimit || 1200)));
  const diag = mdlGrid.diag || 1;
  const dists = [];
  let outside = 0;
  for (let i = 0; i < n; i += stride) {
    const p = applyRot(fit.rot, srcVertices[i * 3], srcVertices[i * 3 + 1], srcVertices[i * 3 + 2]);
    const qx = fit.scale * p[0] + fit.offset[0], qy = fit.scale * p[1] + fit.offset[1], qz = fit.scale * p[2] + fit.offset[2];
    const d2 = nearestDist2(mdlGrid, qx, qy, qz, 4);
    if (!Number.isFinite(d2)) outside++;
    else dists.push(Math.sqrt(d2));
  }
  dists.sort((a, b) => a - b);
  const pick = p => dists.length ? dists[Math.min(dists.length - 1, Math.floor(p * (dists.length - 1)))] : NaN;
  const mean = dists.reduce((a, b) => a + b, 0) / Math.max(dists.length, 1);
  const p50 = pick(0.5), p95 = pick(0.95), max = dists.length ? dists[dists.length - 1] : NaN;
  const rel = x => x / diag;
  return {
    samples: dists.length + outside, outsideGrid: outside,
    mean: +mean.toFixed(4), p50: +p50.toFixed(4), p95: +p95.toFixed(4), max: +max.toFixed(4),
    meanPctDiag: +(rel(mean) * 100).toFixed(3), p95PctDiag: +(rel(p95) * 100).toFixed(3), maxPctDiag: +(rel(max) * 100).toFixed(3),
    diagonal: +diag.toFixed(4)
  };
}

/* ---------- attribute (normal + UV) orientation check, resolves symmetric models ---------- */
function normalize3(x, y, z) {
  const l = Math.hypot(x, y, z);
  return l > 1e-12 ? [x / l, y / l, z / l] : [0, 0, 0];
}
function attrCheck(fit, src, mdl) {
  if (!src.corners || !src.corners.length) return null;
  const hasNormals = src.corners.some(c => c.n && (c.n[0] || c.n[1] || c.n[2]));
  const hasUVs = src.corners.some(c => c.uv);
  if (!hasNormals && !hasUVs) return null;
  if (!hasNormals && !mdl.uvs) return null;
  const mdlN = mdl.vertices.length / 3;
  const b = computeBounds(mdl.vertices);
  const diag = Math.hypot(b.size[0], b.size[1], b.size[2]) || 1;
  const cell = diag / 80 || 1; const inv = 1 / cell;
  const key = (x, y, z) => x * 73856093 ^ y * 19349663 ^ z * 83492791;
  const map = new Map();
  for (let i = 0; i < mdlN; i++) {
    const x = Math.floor(mdl.vertices[i * 3] * inv), y = Math.floor(mdl.vertices[i * 3 + 1] * inv), z = Math.floor(mdl.vertices[i * 3 + 2] * inv);
    const k = key(x, y, z);
    let arr = map.get(k); if (!arr) { arr = []; map.set(k, arr); }
    arr.push(i);
  }
  const tol = Math.max(diag * 0.004, 1e-4), tol2 = tol * tol;
  // direct difference (no wrap): 0 and 1 are different corners; wrap would erase texture orientation
  const uvDist = (a, b) => Math.abs(a - b);
  const nCorners = src.corners.length;
  const stride = Math.max(1, Math.floor(nCorners / 3000));
  const uvModes = [
    { name: 'same', f: (u, v) => [u, v] },
    { name: 'vflip', f: (u, v) => [u, 1 - v] }
  ];
  const perMode = uvModes.map(() => ({ sum: 0, n: 0, bad: 0 }));
  let sampled = 0, posMatched = 0, normalMatched = 0, normalSum = 0, uvChecked = 0;
  // normals in VVD may be stored unit-length
  const mn = mdl.normals;
  for (let ci = 0; ci < nCorners; ci += stride) {
    const c = src.corners[ci];
    sampled++;
    const p = applyRot(fit.rot, c.p[0], c.p[1], c.p[2]);
    const qx = fit.scale * p[0] + fit.offset[0], qy = fit.scale * p[1] + fit.offset[1], qz = fit.scale * p[2] + fit.offset[2];
    const cx = Math.floor(qx * inv), cy = Math.floor(qy * inv), cz = Math.floor(qz * inv);
    let nq = null;
    if (hasNormals && c.n) {
      const rn = applyRot(fit.rot, c.n[0], c.n[1], c.n[2]);
      nq = normalize3(rn[0], rn[1], rn[2]);
    }
    let bestIdx = -1, bestDot = -2, bestU = 0, bestV = 0;
    let bestUVDist = Infinity;
    const found = [];
    for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) for (let dz = -1; dz <= 1; dz++) {
      const arr = map.get(key(cx + dx, cy + dy, cz + dz));
      if (!arr) continue;
      for (const mi of arr) {
        const ex = mdl.vertices[mi * 3] - qx, ey = mdl.vertices[mi * 3 + 1] - qy, ez = mdl.vertices[mi * 3 + 2] - qz;
        if (ex * ex + ey * ey + ez * ez > tol2) continue;
        found.push(mi);
      }
    }
    if (!found.length) continue;
    posMatched++;
    if (nq) {
      for (const mi of found) {
        const nm = normalize3(mn[mi * 3], mn[mi * 3 + 1], mn[mi * 3 + 2]);
        const d = nq[0] * nm[0] + nq[1] * nm[1] + nq[2] * nm[2];
        if (d > bestDot) { bestDot = d; }
      }
      normalSum += bestDot;
      if (bestDot >= 0.9) normalMatched++;
    }
    if (hasUVs && c.uv && mdl.uvs) {
      for (let modeIdx = 0; modeIdx < uvModes.length; modeIdx++) {
        const [eu, ev] = uvModes[modeIdx].f(c.uv[0], c.uv[1]);
        let best = Infinity;
        for (const mi of found) {
          let okNormal = true;
          if (nq) {
            const nm = normalize3(mn[mi * 3], mn[mi * 3 + 1], mn[mi * 3 + 2]);
            okNormal = (nq[0] * nm[0] + nq[1] * nm[1] + nq[2] * nm[2]) >= 0.9;
          }
          if (!okNormal) continue;
          const d = uvDist(eu, mdl.uvs[mi * 2]) + uvDist(ev, mdl.uvs[mi * 2 + 1]);
          if (d < best) best = d;
        }
        if (best < Infinity) {
          perMode[modeIdx].sum += best; perMode[modeIdx].n++;
          if (best > 0.05) perMode[modeIdx].bad++;
        }
      }
      uvChecked++;
    }
  }
  const modes = {};
  let bestMode = null, bestErr = Infinity;
  uvModes.forEach((m, i) => {
    const pm = perMode[i];
    const meanErr = pm.n ? pm.sum / pm.n : null;
    modes[m.name] = { meanErr: meanErr == null ? null : +meanErr.toFixed(4), checked: pm.n, mismatchFrac: pm.n ? +(pm.bad / pm.n).toFixed(3) : null };
    if (meanErr != null && meanErr < bestErr) { bestErr = meanErr; bestMode = m.name; }
  });
  return {
    sampled, posMatched,
    normalMatchFrac: hasNormals ? +(normalMatched / Math.max(sampled, 1)).toFixed(3) : null,
    normalMeanDot: hasNormals ? +(normalSum / Math.max(sampled, 1)).toFixed(3) : null,
    uvModes: hasUVs ? modes : null,
    bestMode: hasUVs ? bestMode : null,
    bestMeanErr: hasUVs && bestMode ? modes[bestMode].meanErr : null,
    uvChecked
  };
}

/* ============================ MAIN ============================ */
function fmt(x, n = 4) { return Number(x).toFixed(n).replace(/\.?0+$/, '') || '0'; }
const V = x => [x[0], x[1], x[2]].map(v => +Number(v).toFixed(4));

const rotations = makeRotations();
const report = {
  generatedAt: new Date().toISOString(),
  tool: 'OTHER/tools/compare_models.js',
  javaAssetsDir: JAVA_ASSETS,
  addonRoot: ADDON_ROOT,
  notes: [
    'Source coordinates are Java mesh-space coordinates as returned by Assimp (Java mesh files: OBJ verbatim; .mesh JSON with z negated like MeshManager.Load; FBX with node transform baked like aiProcess_PreTransformVertices).',
    'MDL coordinates are VVD LOD0 vertex positions from the compiled ported model (includes blender export, $scale and $autocenter).',
    'Fit model: mdl_point = scale * R * src_point + offset, R is a proper signed axis permutation (det +1).',
    'Java renders a prop as: world_java = P + Rj * (Sj .* 0.5 * src_point). Rj = Rx(deg) * Ry(deg) * Rz(deg), Sj is per-axis Transform.Scale.',
    'GMod world mapping used by the port: gmod = 64 * C * java, C(x,y,z) = (x, -z, y).',
    'Spawn correction in GMod for a Java prop placed at (P, Rj, Sj): pos_g = 64*C(P) - scale_g * Rg * offset; Rg = C * Rj * R^T; scale_g = 32 * Sj_uniform / scale (SetModelScale).'
  ],
  models: [],
  notPorted: NOT_PORTED
};

for (const entry of MODELS) {
  const srcPath = path.join(JAVA_ASSETS, entry.java);
  const mdlPath = path.join(MODELS_DIR, entry.mdl);
  const rec = { id: entry.id, javaMesh: entry.java, mdl: 'models/' + entry.mdl.replace(/\\/g, '/'), note: entry.note || null };
  try {
    if (!fs.existsSync(srcPath)) throw new Error('missing Java mesh ' + srcPath);
    if (!fs.existsSync(mdlPath)) throw new Error('missing MDL ' + mdlPath);
    const src = loadSource(srcPath);
    const mdl = parseMDL(mdlPath);
    const srcBounds = computeBounds(src.vertices);
    const mdlBounds = computeBounds(mdl.vertices);
    rec.source = {
      file: entry.java, format: src.format,
      vertices: src.vertices.length / 3,
      bounds: { min: V(srcBounds.min), max: V(srcBounds.max), size: V(srcBounds.size), center: V(srcBounds.center) },
      fbxModels: src.fbxModels || undefined
    };
    rec.mdlInfo = {
      headerName: mdl.header.name,
      mdlVersion: mdl.header.version,
      hullMin: V(mdl.header.hullMin), hullMax: V(mdl.header.hullMax),
      viewBbMin: V(mdl.header.viewBbMin), viewBbMax: V(mdl.header.viewBbMax),
      vvdVertices: mdl.vvd.lod0Verts,
      bounds: { min: V(mdlBounds.min), max: V(mdlBounds.max), size: V(mdlBounds.size), center: V(mdlBounds.center) }
    };

    // 1) bbox candidates
    const cands = [];
    for (const rot of rotations) {
      const fit = fitBBox(rot, srcBounds, mdlBounds);
      if (fit.valid) cands.push(fit);
    }
    if (!cands.length) throw new Error('no valid axis permutation fits both bounding boxes');
    cands.sort((a, b) => a.score - b.score || a.rms - b.rms);
    const bestScore = cands[0].score;
    const tol = Math.max(0.0015, bestScore * 1.5 + 1e-4);
    const short = cands.filter(c => c.score <= bestScore + tol);

    // 2) shape check + attribute (normal/UV) check on shortlist
    const mdlGrid = buildGrid(mdl.vertices);
    for (const c of short) {
      c.shape = shapeCheck(c, src.vertices, mdlGrid, entry.id === 'car' || entry.id === 'orb' ? 600 : 1200);
      c.attr = attrCheck(c, src, mdl);
    }
    const shapeRank = c => c.shape.p95PctDiag + c.shape.meanPctDiag * 0.5;
    const attrRank = c => {
      if (!c.attr) return 0;
      let p = 0;
      if (c.attr.normalMatchFrac != null) p += (1 - c.attr.normalMatchFrac) * 20;
      if (c.attr.bestMeanErr != null) p += c.attr.bestMeanErr * 10;
      return p;
    };
    const totalRank = c => shapeRank(c) + attrRank(c);
    short.sort((a, b) => totalRank(a) - totalRank(b) || shapeRank(a) - shapeRank(b));
    // candidates that pass geometry check
    const passShape = short.filter(c => c.shape.p95PctDiag <= Math.max(1.0, short[0].shape.p95PctDiag * 2 + 0.05));
    let chosen = passShape[0];
    let resolvedBy = 'shape';
    if (passShape.length > 1 && entry.preferPipelineRotation) {
      const pipeline = passShape.find(c => rotName(c.rot) === PIPELINE_AXIS_MAP);
      if (pipeline) { chosen = pipeline; resolvedBy = entry.symmetric ? 'assumed-pipeline-rotation (symmetric geometry)' : 'pipeline-rotation (symmetric plate)'; }
    }
    const pureShapeWinner = passShape.slice().sort((a, b) => shapeRank(a) - shapeRank(b))[0];
    if (resolvedBy === 'shape' && chosen !== pureShapeWinner && chosen.attr) resolvedBy = 'normal+uv';
    else if (resolvedBy === 'shape' && chosen.attr && (chosen.attr.bestMeanErr != null || chosen.attr.normalMatchFrac != null) && passShape.length > 1) resolvedBy = 'shape+normal+uv';
    const stillAmbiguous = passShape.filter(c => {
      const closeShape = shapeRank(c) <= shapeRank(chosen) + 0.15;
      const closeAttr = Math.abs(attrRank(c) - attrRank(chosen)) < 0.05;
      const sameUVMode = !c.attr || !chosen.attr || c.attr.bestMeanErr == null || chosen.attr.bestMeanErr == null || Math.abs(c.attr.bestMeanErr - chosen.attr.bestMeanErr) < 0.01;
      return closeShape && closeAttr && sameUVMode;
    });
    const shapeStatus = chosen.shape.p95PctDiag <= 0.25 ? 'exact' : (chosen.shape.p95PctDiag <= 2 ? 'close' : 'different');
    if (argv.includes('--debug')) {
      console.log(`  [debug ${entry.id}] ${short.length} bbox candidates:`);
      for (const c of short) {
        const a = c.attr;
        console.log(`    ${rotName(c.rot).padEnd(42)} bbox=${(c.score * 100).toFixed(2)}%  shape p95=${c.shape.p95PctDiag}%  norm=${a && a.normalMatchFrac != null ? a.normalMatchFrac + '@' + a.normalMeanDot : '-'}  uv=${a && a.bestMeanErr != null ? a.bestMode + ':' + a.bestMeanErr + ' bad=' + a.uvModes[a.bestMode].mismatchFrac : '-'}  rank=${totalRank(c).toFixed(2)}`);
      }
    }

    // scale ratio stats
    const ratios = chosen.axisRatios.map(r => r.ratio || null);
    const validRatios = ratios.filter(x => x != null);
    const nonUniformSpreadPct = validRatios.length > 1 ? ((Math.max(...validRatios) - Math.min(...validRatios)) / Math.max(...validRatios)) * 100 : 0;

    rec.fit = {
      model: 'mdl = scale * R * src + offset',
      scale: +chosen.scale.toFixed(8),
      rotationMatrix: chosen.rot.rows,
      axisMap: rotName(chosen.rot),
      offset: V(chosen.offset),
      offsetNote: 'point added to every scaled+rotated source vertex to get MDL local coordinates (MDL is $autocenter-ed, normally offset = -scale*R*srcCenter)',
      sourceCenterMappedIntoMdl: V(applyRot(chosen.rot, ...srcBounds.center).map(v => v * chosen.scale)),
      bboxResidual: {
        maxRelPct: +(chosen.score * 100).toFixed(3),
        rmsRelPct: +(chosen.rms * 100).toFixed(3),
        axisRatios: Object.fromEntries(['x', 'y', 'z'].map((ax, i) => [ax, chosen.axisRatios[i].ratio != null ? +chosen.axisRatios[i].ratio.toFixed(6) : { thicknessAdded: +chosen.axisRatios[i].thickness.toFixed(6) }])),
        nonUniformSpreadPct: +nonUniformSpreadPct.toFixed(3)
      },
      shapeCheck: chosen.shape,
      shapeStatus,
      attributeCheck: chosen.attr,
      resolvedBy,
      assumedRotation: entry.preferPipelineRotation ? PIPELINE_AXIS_MAP : undefined,
      symmetricGeometry: entry.symmetric || undefined,
      bboxCandidates: short.length,
      shapePassingCandidates: passShape.length,
      ambiguous: stillAmbiguous.length > 1,
      ambiguityNote: stillAmbiguous.length > 1
        ? (entry.preferPipelineRotation
          ? `${stillAmbiguous.length} axis mappings fit geometrically (symmetric geometry). Rotation assumed equal to the port pipeline (${PIPELINE_AXIS_MAP}); user changed only scale/position. All candidates: ${stillAmbiguous.map(c => rotName(c.rot)).join(' | ')}`
          : `${stillAmbiguous.length} axis mappings fit (symmetric/ambiguous geometry): ${stillAmbiguous.map(c => rotName(c.rot)).join(' | ')}`)
        : null
    };
    if (entry.id === 'orb') {
      rec.fit.scaleNote = 'scale 0.997 due to mesh decimation (178060 control points in FBX vs 5468 VVD verts); true authored scale is 1';
    }
    if (entry.id === 'sphere') {
      rec.fit.portNote = 'not in the user list; Java sphere.obj (icosphere, 162 verts) and ported sphere.mdl (quad-sphere, 602 positions, $scale 4) are different meshes, UV/normal checks are expected to fail; fit scale 128 = 32 * $scale 4';
    }

    // scale correction summary
    rec.spawnCorrection = {
      gmodScaleForJavaScale1: +(32 / chosen.scale).toFixed(6),
      formula: 'gmod scale = 32 * javaScale / fit.scale; gmod angles = C * Rj * R^T; gmod pos = 64*C(P) - gmodScale * Rg * offset',
      gmodEntityOriginOffset: 'MDL origin sits at offset/scale in Java source coordinates',
      addonJavaToGmod: 'C(x,y,z) = (x, -z, y), 64 GMod units per Java world unit'
    };
    report.models.push(rec);

    const r = rec;
    const a = chosen.attr;
    console.log(`${r.id.padEnd(10)} src(${fmt(srcBounds.size[0])} ${fmt(srcBounds.size[1])} ${fmt(srcBounds.size[2])}) -> mdl(${fmt(mdlBounds.size[0])} ${fmt(mdlBounds.size[1])} ${fmt(mdlBounds.size[2])})  scale=${fmt(chosen.scale)}  ${chosen.rot.rows.map(row => '[' + row.map(x => x > 0 ? '+1' : x < 0 ? '-1' : ' 0').join(',') + ']').join('')}  off=(${chosen.offset.map(x => fmt(x)).join(', ')})  p95=${chosen.shape.p95PctDiag}%  attr=${a ? (a.normalMatchFrac != null ? 'n' + a.normalMatchFrac : '') + (a.bestMeanErr != null ? ' uv:' + a.bestMode + ':' + a.bestMeanErr : '') : '-'}  ${shapeStatus}${stillAmbiguous.length > 1 ? '  AMBIGx' + stillAmbiguous.length : ''}`);
  } catch (e) {
    rec.error = String(e && e.message || e);
    report.models.push(rec);
    console.log(`${entry.id.padEnd(10)} ERROR: ${rec.error}`);
  }
}

fs.mkdirSync(path.dirname(OUT_FILE), { recursive: true });
fs.writeFileSync(OUT_FILE, JSON.stringify(report, null, 2), 'utf8');
console.log('\nwritten:', OUT_FILE);
