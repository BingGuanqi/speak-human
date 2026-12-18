import {spawn,spawnSync} from 'node:child_process'
import assert from 'node:assert/strict'
import {once} from 'node:events'
const folder = './build/Speak Human.app/Contents/MacOS/'
function frame(text){
  const body = Buffer.from(JSON.stringify({text}))
  const length = Buffer.alloc(4)
  length.writeUInt32LE(body.length)
  return Buffer.concat([length,body])
}
function check(input, ok){
  const r=spawnSync(folder+'Bridge',['--self-test'],{input,timeout:12000})
  assert.equal(r.status,0,r.stderr?.toString())
  assert.equal(r.stdout.readUInt32LE(),r.stdout.length-4)
  assert.equal(JSON.parse(r.stdout.subarray(4)).ok,ok)
}
for(const bad of [Buffer.alloc(0),Buffer.from([255,255,255,255]),frame('x').subarray(0,6),frame('   '),frame(9),frame('x'.repeat(24001))])check(bad,false)
const app=spawn(folder+'SpeakHuman',['--self-test'],{stdio:['ignore','pipe','inherit']})
const done=once(app,'exit')
try{
  const [msg]=await once(app.stdout,'data')
  assert.match(msg.toString(),/WKWebView ready/)
  check(frame('选区测试'),true)
  assert.equal((await done)[0],0)
  console.log('PASS native WebKit + framed bridge, 6 malformed messages rejected')
} finally { if(app.exitCode===null)app.kill() }
