// Bake the bottom of the 404 window. One transparent texture instead of
// thousands of additional GUI instances. Run with node tools/vignette.cjs.
const fs = require('node:fs')
const path = require('node:path')
const z = require('node:zlib')
const W = 1024, H = 144
function hash(x,y) {
  let i = Math.imul(x,374761393) + Math.imul(y,668265263) + 404
  i = Math.imul(i ^ (i >>> 13),1274126177)
  return ((i ^ (i >>> 16)) >>> 0) / 4294967296
}
function smooth(t) {
  t = Math.max(0,Math.min(1,t))
  return t*t*(3-2*t)
}
function noise(x,y) {
  const i=Math.floor(x), j=Math.floor(y), a=smooth(x-i), b=smooth(y-j)
  return (hash(i,j)*(1-a)+hash(i+1,j)*a)*(1-b)
       + (hash(i,j+1)*(1-a)+hash(i+1,j+1)*a)*b
}
const rows=Buffer.alloc((W*4+1)*H)
for(let y=0;y<H;y++) for(let x=0;x<W;x++) {
  const u=x/W, v=y/H, c=x>>2, r=y>>2
  const cloud=.53*noise(c/14,r/9)+.32*noise(c/6,r/4)+.15*noise(c/3,r/2)
  const fog=smooth((v-.12+(cloud-.5)*.46)/.85)
  const pitch=hash(c,404), grain=hash(c,r)
  const dx=(x%4)-1.5, dy=(y%4)-1.5
  const dot=smooth(1.85-Math.hypot(dx,dy*.89))
  const thread=Math.abs(dx)<1 ? .48*pitch : .016
  const value=(.13+.87*smooth((cloud-.23)*1.95))*(.44+.56*grain)
  const luma=Math.round(4+value*(dot*86+thread*52+9*hash(x,y)))
  const index=y*(4*W+1)+1+x*4
  rows[index]=rows[index+1]=rows[index+2]=luma
  rows[index+3]=Math.round(255*smooth(v*2.2)*(.24+.76*fog)*(.94+.06*Math.cos(u*6.28)))
}
function chunk(name,data) {
  const out=Buffer.alloc(data.length+12)
  out.writeUInt32BE(data.length)
  out.write(name,4)
  data.copy(out,8)
  out.writeUInt32BE(z.crc32(out.subarray(4,-4)),out.length-4)
  return out
}
const header=Buffer.alloc(13)
header.writeUInt32BE(W)
header.writeUInt32BE(H,4)
header[8]=8
header[9]=6
fs.writeFileSync(path.join(__dirname,'../assets/vignette-v1.png'),Buffer.concat([
  Buffer.from('89504e470d0a1a0a','hex'), chunk('IHDR',header),
  chunk('IDAT',z.deflateSync(rows,{level:9})), chunk('IEND',Buffer.alloc(0))
]))
