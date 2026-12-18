const {chromium}=require('playwright')
const {spawn}=require('node:child_process')
const {once}=require('node:events')
const fs=require('node:fs'),os=require('node:os'),path=require('node:path')
const assert=require('node:assert/strict')
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'speak-chrome-'))
const dir=path.resolve('extension')
const exe=path.resolve('build/Speak Human.app/Contents/MacOS')
const name='app.speakhuman.bridge'
const id=require('crypto').createHash('sha256').update(Buffer.from(require('../extension/manifest.json').key,'base64')).digest('hex').slice(0,32).replace(/./g,c=>String.fromCharCode(97+parseInt(c,16)))
;(async()=>{
  let context,app
  try {
    const folder=path.join(profile,'NativeMessagingHosts')
    fs.mkdirSync(folder)
    const runner=path.join(profile,'test-host')
    fs.writeFileSync(runner,'#!/bin/bash\nexec "$SH_TEST_BRIDGE" --self-test\n',{mode:0o700})
    fs.writeFileSync(path.join(folder,name+'.json'),JSON.stringify({name,description:'local test',type:'stdio',path:runner,allowed_origins:['chrome-extension://'+id+'/']}))
    context=await chromium.launchPersistentContext(profile,{channel:'chromium',executablePath:process.env.CHROME_BIN,headless:true,env:{...process.env,SH_TEST_BRIDGE:exe+'/Bridge'},args:['--disable-extensions-except='+dir,'--load-extension='+dir]})
    const worker=context.serviceWorkers()[0]||await context.waitForEvent('serviceworker',{timeout:12000})
    assert.equal(worker.url(),'chrome-extension://'+id+'/background.js')
    console.log('PASS loaded MV3 service worker',id)
    const tabId=await worker.evaluate(async()=> (await chrome.tabs.query({active:true}))[0].id)
    for(const text of ['','  ','x'.repeat(24001)]){
      const badge=await worker.evaluate(async({tabId,text})=>{await preview(tabId,text);return chrome.action.getBadgeText({tabId})},{tabId,text})
      assert.equal(badge,'!')
    }
    app=spawn(exe+'/SpeakHuman',['--self-test'],{stdio:['ignore','pipe','inherit']})
    const done=once(app,'exit')
    await once(app.stdout,'data')
    const title=await worker.evaluate(async tabId=>{
      await preview(tabId,'选区测试')
      return chrome.action.getTitle({tabId})
    },tabId)
    assert.match(title,/已发送/)
    assert.equal((await done)[0],0)
    console.log('PASS Chrome → Native Messaging → app → WebKit')
  }finally{
    if(app && app.exitCode===null)app.kill()
    if(context)await context.close()
    fs.rmSync(profile,{recursive:true,force:true})
  }
})().catch(e=>{ console.error(e);process.exitCode=1 })
