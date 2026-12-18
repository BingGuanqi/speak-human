"""Run inside an isolated CODEX_HOME. No prompts, credentials or user config."""
import json, os, pathlib, subprocess, tempfile, time, threading, queue
root = pathlib.Path(__file__).resolve().parents[1]
catalog = root/'build/plugins/codex'
cli = os.getenv('CODEX_BIN','codex')

def request(proc, ident, method, **params):
    proc.stdin.write(json.dumps(dict(jsonrpc='2.0',id=ident,method=method,params=params))+'\n')
    proc.stdin.flush()

def start(args, path):
    return subprocess.Popen(args,cwd=path,stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)

def finish(proc):
    proc.stdin.close()
    try: proc.wait(timeout=10)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
        raise
    assert proc.returncode == 0, proc.returncode

def call(proc, ident, method, **params):
    request(proc,ident,method,**params)
    answer=json.loads(proc.stdout.readline())
    assert answer['id']==ident
    return answer['result']

def status(proc):
    return call(proc,3,'tools/call',name='selection_status',arguments={})['content'][0]['text']

with tempfile.TemporaryDirectory(prefix='selection test ') as path:
    os.environ['CODEX_HOME']=path
    for args in [['marketplace','add',str(catalog)],['add','speak-human@speak-human-local']]:
        subprocess.check_call([cli,'plugin',*args],cwd=path)
    binary=next(pathlib.Path(path).glob('plugins/cache/*/speak-human/*/SpeakHumanSelection'))
    subprocess.check_call(['codesign','--verify','--strict',binary])
    p=start([cli,'app-server'],path)
    events=queue.Queue()
    def read():
        for line in p.stdout: events.put(json.loads(line))
    threading.Thread(target=read,daemon=True).start()
    try:
        request(p,1,'initialize',clientInfo=dict(name='test',version='1'),capabilities=dict(experimentalApi=True))
        deadline=time.monotonic()+25
        while True:
            event=events.get(timeout=max(0,deadline-time.monotonic()))
            if event.get('id')==1:
                assert 'result' in event
                request(p,2,'thread/start',cwd=path,ephemeral=True)
            params=event.get('params',{})
            if params.get('name')=='speak-human-selection' and params.get('status')=='ready':
                request(p,3,'mcpServerStatus/list')
            if event.get('id')==3:
                assert 'selection_status' in json.dumps(event['result'])
                print('PASS automatic MCP start and tool discovery')
                break
    finally: finish(p)
    time.sleep(1)
    a,b=[start([binary],path) for _ in range(2)]
    try:
        for child in [a,b]:
            assert 'tools' in call(child,1,'initialize')['capabilities']
            assert call(child,2,'tools/list')['tools'][0]['name']=='selection_status'
        sa,sb=status(a),status(b)
        print(sa,sb)
        assert 'owner=true' in sa and 'owner=false' in sb and 'codex=true' in sa
        finish(a)
        time.sleep(2.3)
        assert 'owner=true' in status(b)
        print('PASS single owner, handover and EOF shutdown')
    finally:
        for proc in [a,b]:
            if proc.poll() is None: finish(proc)
