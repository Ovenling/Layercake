#!/usr/bin/env python3
"""Exercise chains through the real LuaLS, including string enum suggestions."""
import argparse
import json
from pathlib import Path
import tempfile
import time
from test_addon import Server
from test_keyboard_api import position

def run(executable,artifacts=None):
 text=Path(__file__).with_name('chains.lua').read_text(); observed={}
 with tempfile.TemporaryDirectory(prefix='layercake-chains-luals-') as directory:
  root=Path(directory);source=root/'probe.lua';source.write_text(text);uri=source.as_uri()
  server=Server(executable,root)
  try:
   server.notify('textDocument/didOpen',{'textDocument':{'uri':uri,'languageId':'lua','version':1,'text':text}})
   hover=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':dict(position(text,'effect'),character=text.splitlines()[position(text,'effect')['line']].index('chains')+1)})
   deadline=time.monotonic()+20
   while 'Workspace loading' in json.dumps(hover) and time.monotonic()<deadline:
    server.pump()
    hover=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':dict(position(text,'effect'),character=text.splitlines()[position(text,'effect')['line']].index('chains')+1)})
   observed['hover']=hover;assert 'Layercake.ChainsOptions' in json.dumps(hover),hover
   for marker,expected in [('completion',{'animation','at','duration','chain_count','link_size','thickness','rust_color','roughness','seed','disappear_direction'}),('mode_completion',{'appear','disappear','static'}),('direction_completion',{'forwards','backwards'})]:
    point=position(text,marker);line=text.splitlines()[point['line']]
    point['character']=line.index('}') if marker=='completion' else line.index("''")+1
    result=server.request('textDocument/completion',{'textDocument':{'uri':uri},'position':point,'context':{'triggerKind':1}})
    observed[marker]=result;items=result.get('items',[]) if isinstance(result,dict) else result or []
    labels={i['label'].split('=')[0].strip().rstrip('?').strip('"\'') for i in items}
    assert expected<=labels,(expected,labels)
   deadline=time.monotonic()+20
   while uri not in server.diagnostics and time.monotonic()<deadline:server.pump()
   diagnostics=server.diagnostics[uri];observed['diagnostics']=diagnostics
   errors={'assign-type-mismatch','param-type-mismatch','undefined-field','inject-field','missing-fields','syntax-check'}
   for marker in ('bad_animation','bad_duration','bad_count','bad_color','bad_direction'):
    row=position(text,marker)['line'];assert any(d['range']['start']['line']==row and d.get('code') in errors for d in diagnostics),(marker,diagnostics)
   for marker in ('effect','reactive','direction'):
    row=position(text,marker)['line'];assert not any(d['range']['start']['line']==row and d.get('code') in errors for d in diagnostics),(marker,diagnostics)
   print('PASS chains LuaLS options, animation enum suggestions, reactive modes and invalid value diagnostics')
  finally:
   server.close()
   if artifacts:
    artifacts.mkdir(parents=True,exist_ok=True);(artifacts/'observations.json').write_text(json.dumps(observed,indent=2)+'\n')

if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--server',default='lua-language-server');parser.add_argument('--artifacts',type=Path)
 args=parser.parse_args();run(args.server,args.artifacts)
