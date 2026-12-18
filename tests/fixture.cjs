const {spawn}=require('node:child_process')
const assert=require('node:assert/strict')
const http=require('node:http')
const server=http.createServer(async(req,res)=>{
  let raw=''
  for await (const chunk of req) raw+=chunk
  const body=JSON.parse(raw)
  assert.equal(body.model,'my-model')
  assert.equal(req.method,'POST')
  const responses=req.url==='/v1/responses'
  assert.match(responses?body.input:body.messages[0].content,/RULE/)
  const path=req.url.split('/')[1]
  assert.notEqual(path,'forbidden')
  if(path==='unauthorized')return res.writeHead(401).end()
  if(path==='redirect')return res.writeHead(302,{Location:'/forbidden'}).end()
  if(path==='slow'||path==='cancel')return setTimeout(()=>res.end(),1500)
  if(path==='plain'){
    assert.equal(body.stream,false)
    return res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify({choices:[{message:{content:'正常'}}]}))
  }
  res.writeHead(200,{'Content-Type':'text/event-stream; charset=UTF-8'})
  const send=v=>res.write('data: '+JSON.stringify(v)+'\n\n')
  for(const content of ['你','好']){
    send(responses?{type:'response.output_text.delta',delta:content}:{choices:[{delta:{content}}]})
    await new Promise(r=>setTimeout(r,60))
  }
  if(path==='broken')return res.end()
  if(path==='truncated')send({choices:[{finish_reason:'length'}]})
  if(responses)send({type:'response.completed',response:{status:'completed'}})
  else res.write('data: [DONE]\n\n')
  res.end()
})
server.listen(0,'127.0.0.1',()=>{
  const proc=spawn('build/route-test',['http://127.0.0.1:'+server.address().port,...process.argv.slice(2)],{stdio:'inherit'})
  proc.on('exit',code=>{server.close();process.exitCode=code??1})
})
