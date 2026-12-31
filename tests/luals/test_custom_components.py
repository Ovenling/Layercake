#!/usr/bin/env python3
"""Exercise custom component props and refs through a real LuaLS connection."""
import argparse
import json
from pathlib import Path
import tempfile
import shutil
import time
from test_addon import Server, position

def run(executable, artifacts=None):
    base=Path(__file__).parent
    text=(base/'custom_components.lua').read_text()
    with tempfile.TemporaryDirectory(prefix='layercake-custom-luals-') as directory:
        workspace=Path(directory)
        source=workspace/'probe.lua';source.write_text(text)
        (workspace/'custom_card_module.lua').write_text((base/'custom_card_module.lua').read_text())
        server=Server(executable,workspace,True)
        uri=source.as_uri()
        try:
            server.notify('textDocument/didOpen',{'textDocument':{'uri':uri,'languageId':'lua','version':1,'text':text}})
            deadline=time.monotonic()+15
            while uri not in server.diagnostics and time.monotonic()<deadline: server.pump()
            for name in ['title','label','imported_title','nested_title','deferred_title','imported_nested_title','outer_title','wrapped_title','extra_title','original_title','nested_extra','nested_explicit_extra','extra_import_title','mounted_title','mounted_content']:
                hover=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':position(text,name)})
                assert 'Layercake.Text' in json.dumps(hover),(name,hover)
                print('PASS custom ref hover',name,flush=True)
            for marker,want in [('completion_local=',{'title','width','mode','x'}),('completion_import=',{'title','x'}),('completion_defaults=',{'label','x'})]:
                row=next(i for i,line in enumerate(text.splitlines()) if marker in line)
                line=text.splitlines()[row];point={'line':row,'character':line.index('}')}
                completion=server.request('textDocument/completion',{'textDocument':{'uri':uri},'position':point,'context':{'triggerKind':1}})
                items=completion.get('items',[]) if isinstance(completion,dict) else completion or []
                labels={item['label'].split('=')[0].strip().rstrip('?') for item in items}
                assert want<=labels,(want,labels)
                print('PASS custom prop completion',marker,flush=True)
            diagnostics=server.diagnostics.get(uri,[])
            for marker in ['wrong_title','wrong_mode','wrong_import','wrong_callable','wrong_import_callable','wrong_defaults_callable']:
                row=next(i for i,line in enumerate(text.splitlines()) if marker in line)
                assert any(d['range']['start']['line']==row and d.get('code') in ['assign-type-mismatch','param-type-mismatch'] for d in diagnostics),(marker,diagnostics)
            assert not any(d.get('code')=='syntax-check' for d in diagnostics),diagnostics
            for marker in ['local card=','local imported=','local group=','local deferred=']:
                row=next(i for i,line in enumerate(text.splitlines()) if marker in line)
                assert not any(d['range']['start']['line']==row and d.get('code') in ['param-type-mismatch','missing-fields'] for d in diagnostics),(marker,diagnostics)
            for name in ('mounted_title', 'mounted_content'):
                row=position(text,name)['line']
                assert not any(d['range']['start']['line']==row for d in diagnostics),(name,diagnostics)
            print('PASS custom prop diagnostics at original positions',flush=True)
        finally:
            if artifacts:
                artifacts.mkdir(parents=True,exist_ok=True)
                (artifacts/'diagnostics.json').write_text(json.dumps(server.diagnostics,indent=2))
                for name in ['Card','Imported','card','imported','deferred']:
                    row=next(i for i,line in enumerate(text.splitlines()) if 'local '+name+'=' in line)
                    line=text.splitlines()[row]
                    hover=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':{'line':row,'character':line.index(name)+1}})
                    (artifacts/(name+'-hover.json')).write_text(json.dumps(hover,indent=2))
            server.close()
            if artifacts: shutil.copytree(workspace,artifacts,dirs_exist_ok=True)
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--server',default='lua-language-server')
    parser.add_argument('--artifacts',type=Path)
    args=parser.parse_args();run(args.server,args.artifacts)
