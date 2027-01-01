// Lossless repacking for the 60 Hz export. Keep exact RGB, including edge coverage.
const z=require('node:zlib')
function chunk(name,data){
  const out=Buffer.alloc(data.length+12)
  out.writeUInt32BE(data.length)
  out.write(name,4)
  data.copy(out,8)
  out.writeUInt32BE(z.crc32(out.subarray(4,-4)),out.length-4)
  return out
}
function pack(png){
  const header=Buffer.from(png.subarray(16,29))
  const w=header.readUInt32BE(),h=header.readUInt32BE(4),stride=4*w
  if(header[8]!==8||header[9]!==6||header[12])throw Error('Expected RGBA8')
  const parts=[]
  for(let i=8;i<png.length;){
    const len=png.readUInt32BE(i)
    if(png.toString('ascii',i+4,i+8)==='IDAT')parts.push(png.subarray(i+8,i+8+len))
    i+=12+len
  }
  const src=z.inflateSync(Buffer.concat(parts))
  let gray=true
  for(let y=0,k=0;y<h;y++){
    const type=src[k++]
    for(let x=0;x<stride;x++,k++){
      const a=x<4?0:src[k-4],b=y?src[k-stride-1]:0,c=x<4||!y?0:src[k-stride-5]
      if(type===1)src[k]+=a
      if(type===2)src[k]+=b
      if(type===3)src[k]+=(a+b)>>1
      if(type===4){
        const pa=Math.abs(b-c),pb=Math.abs(a-c),pc=Math.abs(a+b-2*c)
        src[k]+=pa<=pb&&pa<=pc?a:pb<=pc?b:c
      }
      if(x%4===3){
        if(src[k]!==255)throw Error('Expected opaque frame')
        if(src[k-3]!==src[k-2]||src[k-3]!==src[k-1])gray=false
      }
    }
  }
  header[9]=gray?0:2
  const raw=Buffer.alloc((w*(gray?1:3)+1)*h)
  for(let y=0,k=0,j=0;y<h;y++){
    k++;j++
    for(let x=0;x<w;x++,k+=4){
      raw[j++]=src[k]
      if(!gray){raw[j++]=src[k+1];raw[j++]=src[k+2]}
    }
  }
  const compressed=z.deflateSync(raw,{level:6})
  return Buffer.concat([png.subarray(0,8),chunk('IHDR',header),chunk('IDAT',compressed),chunk('IEND',Buffer.alloc(0))])
}
module.exports=pack
