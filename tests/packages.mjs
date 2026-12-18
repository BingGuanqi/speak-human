import assert from 'node:assert/strict'
import fs from 'node:fs'
import {execFileSync} from 'node:child_process'
import {resolve} from 'node:path'

const source = fs.readFileSync('skills/speak-human/SKILL.md','utf8')
const body = source.split(/^---\s*$/m).slice(2).join('---').trim()
const out = resolve('build/plugins')
const read = (tool,...args) => execFileSync(tool,args,{cwd:out,encoding:'utf8'})
for(const host of ['skill','codex','claude']){
  const path = host==='skill'?'speak-human/':'speak-human/skills/speak-human/'
  assert.equal(read('unzip','-p','speak-human-'+host+'.zip',path+'SKILL.md'),source)
}
for(const dir of ['.agents/plugins','.claude-plugin']){
  const catalog=JSON.parse(fs.readFileSync(dir+'/marketplace.json'))
  const src=catalog.plugins[0].source
  assert.equal(fs.readFileSync((src.path??src)+'/skills/speak-human/SKILL.md','utf8'),source)
}
const version=JSON.parse(fs.readFileSync('plugins/speak-human/.claude-plugin/plugin.json')).version
assert.equal(read('tar','-xOf','dsh-speak-human-'+version+'.tgz','package/instructions.md'),body)
const {apply}=await import(out+'/dsh/index.js')
let provider
apply({skills:{registerProvider(fn){provider=fn()}}})
assert.equal((await provider.list())[0].name,'speak-human')
assert.equal((await provider.get('speak-human')).content,body)
assert.equal((await import(out+'/openmirror/dist/rules.js')).rules,body)
await import(out+'/openmirror/dist/index.js')
console.log('PASS Skill, both marketplaces, DSH provider and Open Mirror rules')
const server=JSON.parse(read('unzip','-p','speak-human-codex.zip','speak-human/mcp.json')).mcpServers['speak-human-selection']
assert.equal(server.type,'stdio')
assert.equal(server.command,'./SpeakHumanSelection')
const native='speak-human/SpeakHumanSelection'
assert.deepEqual(execFileSync('unzip',['-p','speak-human-codex.zip',native],{cwd:out}),fs.readFileSync('plugins/'+native))
assert(fs.statSync('plugins/'+native).mode & 0o111)
assert(!read('unzip','-Z1','speak-human-claude.zip').includes('SpeakHumanSelection'))
console.log('PASS bundled Codex selection executable and Claude package isolation')
