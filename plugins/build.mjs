import fs from 'node:fs'
import {execFileSync} from 'node:child_process'
import {resolve,dirname} from 'node:path'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('../',import.meta.url)))
const version='0.3.0', name='speak-human'
const out=resolve('build/plugins')
const write=(file,value)=>{
  const path=resolve(out,file)
  fs.mkdirSync(dirname(path),{recursive:true})
  fs.writeFileSync(path,typeof value==='string'?value:JSON.stringify(value,null,2)+'\n')
}
const run=(cmd,args,cwd=out)=>execFileSync(cmd,args,{cwd,stdio:'inherit',env:{...process.env,COPYFILE_DISABLE:'1'}})
const rules=fs.readFileSync('skills/speak-human/SKILL.md','utf8').split(/^---\s*$/m).slice(2).join('---').trim()
if(!rules.includes('Speak Human')) throw Error('Missing skill body')
const description='把技术消息讲成人话，区分证据、决策和待办。'
const metadata={name,version,description,author:{name:'Speak Human'}}
const ui={displayName:'Speak Human · 说人话',shortDescription:description,category:'Productivity',defaultPrompt:'用说人话解释上面的技术回复，我需要做什么？'}
const marketplace={name:'speak-human-local',interface:{displayName:'Speak Human'},plugins:[
  {name,source:{source:'local',path:'./plugins/speak-human'},policy:{installation:'AVAILABLE',authentication:'ON_INSTALL'},category:'Productivity'}
]}
// Only rebuild generated subdirectories. Keep the source stable for marketplace users.
for(const dir of ['codex','claude','dsh','openmirror']) fs.rmSync(resolve(out,dir),{recursive:true,force:true})
for(const file of ['speak-human-codex.zip','speak-human-claude.zip','speak-human.ommplugin']) fs.rmSync(resolve(out,file),{force:true})
write('codex/.agents/plugins/marketplace.json',marketplace)
const root='codex/plugins/speak-human'
const codexMetadata={...metadata,version:'0.4.0',description:'在 macOS 的 Codex 中划词点击「说人话」。包含随会话启动的本地辅助进程。'}
const binary='SpeakHumanSelection'
const nativePath='plugins/speak-human/'+binary
if(process.argv.includes('--sync-native')) fs.copyFileSync('build/native/'+binary,nativePath)
fs.mkdirSync(resolve(out,root),{recursive:true})
fs.copyFileSync(nativePath,resolve(out,root,binary))
fs.chmodSync(resolve(out,root,binary),0o755)
write(root+'/mcp.json',{$schema:'https://agent-plugins.org/schemas/1.0.0/mcp.schema.json',mcpServers:{
  'speak-human-selection':{type:'stdio',command:'./'+binary}
}})
write(root+'/plugin.json',{$schema:'https://agent-plugins.org/schemas/1.0.0/plugin.schema.json',...codexMetadata,extensions:{'com.openai':{interface:ui}}})
write(root+'/.codex-plugin/plugin.json',{...codexMetadata,interface:ui,skills:'./skills/'})
write('claude/speak-human/.claude-plugin/plugin.json',metadata)
write('claude/.claude-plugin/marketplace.json',{name:marketplace.name,owner:metadata.author,plugins:[{name,source:'./speak-human',description}]})
for(const dir of [root,'claude/speak-human']){
  fs.cpSync('skills/speak-human',resolve(out,dir,'skills/speak-human'),{recursive:true})
}
const yamlFile=resolve(out,root,'skills/speak-human/agents/openai.yaml')
fs.writeFileSync(yamlFile,fs.readFileSync(yamlFile,'utf8').replace('$speak-human ','$speak-human:speak-human '))
fs.copyFileSync('plugins/install.command',out+'/安装插件.command')
fs.chmodSync(out+'/安装插件.command',0o755)
run('zip',['-qr',out+'/speak-human-codex.zip',name],out+'/codex/plugins')
run('zip',['-qr',out+'/speak-human-claude.zip',name],out+'/claude')
const dsh='dsh-speak-human'
write('dsh/package.json',{name:dsh,version,description,type:'module',main:'index.js',exports:{'.':'./index.js','./package.json':'./package.json','./cordis.patch.yml':'./cordis.patch.yml'},dsh:{bundle:{patch:'./cordis.patch.yml'}},meta:{title:ui.displayName,description}})
write('dsh/cordis.patch.yml','- insert:\n    - id: '+dsh+'\n      name: '+dsh+'\n')
write('dsh/instructions.md',rules)
fs.copyFileSync('plugins/dsh/index.js',out+'/dsh/index.js')
run('npm',['pack','--ignore-scripts','--offline','--silent','--pack-destination',out],out+'/dsh')
const om='user.speak-human'
write('openmirror/package.json',{name:om,version,description,type:'module',main:'./dist/index.js',exports:{'.':'./dist/index.js','./client':'./dist/client.js'},dsh:{bundle:{patch:'./cordis.patch.yml'},client:{platform:'web'}},openMirror:{title:ui.displayName,permissions:['kernel.agent-instructions']}})
write('openmirror/cordis.patch.yml','- insert:\n    - id: '+om+'\n      name: ./dist/index.js\n')
write('openmirror/dist/rules.js','export const rules = '+JSON.stringify(rules)+'\n')
for(const f of ['index.js','client.js']) fs.copyFileSync('plugins/openmirror/'+f,out+'/openmirror/dist/'+f)
// GitHub marketplace clients copy the plugin directory without its parent.
const catalog = {...marketplace,name:'bingguanqi-speak-human'}
const files = new Map([
  ['.agents/plugins/marketplace.json',catalog],
  ['.claude-plugin/marketplace.json',{name:catalog.name,owner:metadata.author,plugins:[{name,source:'./plugins/speak-human',description}]}]
])
for (const file of ['plugin.json','mcp.json','.codex-plugin/plugin.json','skills/speak-human/SKILL.md','skills/speak-human/agents/openai.yaml']) {
  files.set('plugins/speak-human/'+file,fs.readFileSync(resolve(out,root,file),'utf8'))
}
files.set('plugins/speak-human/.claude-plugin/plugin.json',metadata)
for (const [file,data] of files) {
  const content=typeof data==='string'?data:JSON.stringify(data,null,2)+'\n'
  if(process.argv.includes('--sync')){
    fs.mkdirSync(dirname(file),{recursive:true})
    fs.writeFileSync(file,content)
  }
  if(fs.readFileSync(file,'utf8')!==content) throw Error('Run node plugins/build.mjs --sync to update '+file)
}
fs.rmSync(out+'/speak-human-skill.zip',{force:true})
run('zip',['-q',out+'/speak-human-skill.zip','speak-human/SKILL.md','speak-human/agents/openai.yaml'],resolve('skills'))
if(process.argv.includes('--portable')) process.exit(0)
run('openmirror',['plugin','validate','--json','openmirror'])
run('openmirror',['plugin','pack','openmirror','--out',out+'/speak-human.ommplugin'])
const packages=['speak-human-skill.zip','speak-human-codex.zip','speak-human-claude.zip',dsh+'-'+version+'.tgz','speak-human.ommplugin']
const kit='speak-human-plugins.zip'
fs.rmSync(out+'/'+kit,{force:true})
run('zip',['-qr',kit,'codex','claude',packages[3],packages[4],'安装插件.command'])
const {createHash}=await import('node:crypto')
write('SHA256SUMS',[...packages,kit].map(file=>createHash('sha256').update(fs.readFileSync(resolve(out,file))).digest('hex')+'  '+file+'\n').join(''))
