// NODE_PATH should include playwright-core. Run node tools/town.cjs with Chrome installed.
const fs=require('fs'),path=require('path'),{chromium}=require('playwright-core')
const pack=require('./town-png.cjs')
const root=path.join(__dirname,'..'),out=path.join(root,'assets/town')
fs.mkdirSync(out,{recursive:true})
async function exportArt(){
  const browser=await chromium.launch({channel:'chrome',args:['--enable-unsafe-swiftshader','--disable-background-networking']})
  try{
    const p=await browser.newPage({viewport:{width:1120,height:630}})
    p.on('pageerror',e=>console.error(e))
    const html=fs.readFileSync(path.join(root,'preview/town.html'),'utf8')
      .replace('antialias:false, alpha:false','antialias:false, alpha:false, preserveDrawingBuffer:true')
      .replaceAll('requestAnimationFrame(frame);','window.renderField=frame;')
      .replace(/document.fonts.load\('200 213px Geist'\).*/, 'Object.assign(window,{field,film,ctx,homePlate,$});window.drawAt=t=>{start=0;introFrame(t*1000);renderField(100+t*1000)}')
      .replace('if(freeze===null)requestAnimationFrame(introFrame)','')
      .replace('  masthead(t);','  window.drawHeading=masthead;')
      .replace('500 25px Geist','500 29px Geist')
      .replace("block(771,314,58,2","block(767,314,66,2")
      // Sparse ink flecks compress better than continuous per-pixel grain on mobile.
      .replace('float tooth=h(floor(px*.83));','float tooth=.5+.45*step(.992,h(floor(px*.83)));')
      .replace('+.009*w.x;',';')
    await p.route('http://localhost/town',r=>r.fulfill({contentType:'text/html',body:html}))
    await p.goto('http://localhost/town')
    await p.evaluate(async()=>{
      await document.fonts.load('200 213px Geist')
      await document.fonts.ready
      if(!field.ok||$('field').width!==896)throw Error([field.ok,$('field').width,innerWidth,innerHeight].join(','))
    })
    const save=(file,url)=>fs.writeFileSync(path.join(out,file+'.png'),Buffer.from(url.split(',')[1],'base64'))
    const folder=path.join(out,'60')
    fs.mkdirSync(folder,{recursive:true})
    let batch=[],bytes=0
    for(let i=0;i<240;i++){
      const url=await p.evaluate(i=>{
        const sheet=document.createElement('canvas')
        sheet.width=896;sheet.height=1008
        const pen=sheet.getContext('2d')
        for(let j=0;j<2;j++){
          drawAt(Math.min(7.91,(2*i+j)/60))
          pen.drawImage($('field'),0,504*j)
        }
        window.reference=sheet
        return sheet.toDataURL()
      },i)
      const png=pack(Buffer.from(url.split(',')[1],'base64'))
      const equal=await p.evaluate(async data=>{
        const check=new Image()
        check.src='data:image/png;base64,'+data
        await check.decode()
        const a=reference.getContext('2d')
        const before=a.getImageData(0,0,896,1008).data
        a.drawImage(check,0,0)
        const after=a.getImageData(0,0,896,1008).data
        for(let k=0;k<before.length;k++)if(before[k]!==after[k])return false
        return true
      },png.toString('base64'))
      if(!equal)throw Error('Pixel mismatch in sheet '+i)
      batch.push(Buffer.from(String(png.length).padStart(8,'0')),png)
      if(batch.length===16){
        const data=Buffer.concat(batch)
        fs.writeFileSync(path.join(folder,Math.floor(i/8)+'.bin'),data)
        bytes+=data.length
        batch=[]
      }
    }
    console.log('480 frames checked. Animation bytes:',bytes)
    if(!process.argv.includes('--static'))return
    save('heading',await p.evaluate(()=>{
      film.width=1024;film.height=640
      ctx.setTransform(2,0,0,2,-1088,0)
      drawHeading(0)
      return film.toDataURL()
    }))
    save('home',await p.evaluate(()=>{
      film.width=1024;film.height=576;homePlate()
      const a=ctx.getImageData(0,0,1024,576).data
      const inside=(x,y)=>x>=0&&y>=0&&x<1024&&y<576&&a[4*(y*1024+x)+3]>127
      ctx.resetTransform();ctx.clearRect(0,0,1024,576)
      for(let y=2;y<576;y+=4)for(let x=2;x<1024;x+=4){
        const noise=((x*37+y*113+x*y*7)%997)/997
        if(inside(x,y)){ctx.fillStyle='#000';ctx.fillRect(x-2,y-2,4,4);continue}
        let dist=4
        for(const r of [24,12,4]){
          if(inside(x+r,y)||inside(x-r,y)||inside(x,y+r)||inside(x,y-r))dist=r/8
        }
        if(dist===4||noise>1/dist)continue
        ctx.fillStyle='rgba(255,255,255,'+Math.min(.96,.84/dist)+')'
        ctx.beginPath();ctx.arc(x,y,dist<1?1.4:1,0,Math.PI*2);ctx.fill()
      }
      return film.toDataURL()
    }))
  }finally{await browser.close()}
}
exportArt().catch(e=>{console.error(e);process.exitCode=1})
