#!/usr/bin/env python3
"""Verify instrument and composited-outline completions using the real LuaLS."""
import argparse
import json
import shutil
from pathlib import Path
import tempfile
import time
from test_addon import Server
from test_keyboard_api import position

FIELDS={
 'speed_gauge':({'value','min','max','start_angle','sweep_angle','major_ticks','ranges','width'},
                {'value','start_angle','sweep_angle','unit','decimals'}),
 'hourglass':({'duration','at','progress','sand_color','width'}, {'progress','duration','sand_color'}),
 'dashed_outline':({'children','color','dash_color','stroke_width','dash_width','dash_length','gap_length','speed','dash_offset','width'},
                   {'color','dash_color','stroke_width','dash_width','speed','dash_offset'})}

def run(executable,artifacts=None):
 text=Path(__file__).with_name('instrument_props.lua').read_text()
 observed={}
 with tempfile.TemporaryDirectory(prefix='layercake-instrument-luals-') as directory:
  workspace=Path(directory);source=workspace/'probe.lua';source.write_text(text);uri=source.as_uri()
  server=Server(executable,workspace)
  try:
   server.notify('textDocument/didOpen',{'textDocument':{'uri':uri,'languageId':'lua','version':1,'text':text}})
   initial=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':position(text,'speed_gauge')})
   observed['initial_hover']=initial
   deadline=time.monotonic()+20
   while uri not in server.diagnostics and time.monotonic()<deadline:server.pump()
   assert uri in server.diagnostics,'LuaLS did not publish diagnostics'
   diagnostics=server.diagnostics[uri];observed['diagnostics']=diagnostics
   errors={'assign-type-mismatch','param-type-mismatch','undefined-field','missing-fields','syntax-check'}
   for name,(options,state) in FIELDS.items():
    point=position(text,name)
    hover=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':point})
    kind=''.join(word.capitalize() for word in name.split('_'))
    assert 'Layercake.'+kind in json.dumps(hover),(name,hover)
    assert not any(d['range']['start']['line']==point['line'] and d.get('code') in errors for d in diagnostics),(name,diagnostics)
    for prefix,expected in [('completion_',options),('state_',state)]:
     point=position(text,prefix+name);point['character']=text.splitlines()[point['line']].index('}')
     result=server.request('textDocument/completion',{'textDocument':{'uri':uri},'position':point,'context':{'triggerKind':1}})
     observed[prefix+name]=result
     items=result.get('items',[]) if isinstance(result,dict) else result or []
     labels={i['label'].split('=')[0].strip().rstrip('?') for i in items}
     assert expected<=labels,(prefix+name,expected,labels)
     if prefix=='state_':assert not {'width','height','children','major_ticks'}&labels,(name,labels)
    print('PASS LuaLS constructor, options and state:',name,flush=True)
   # Child attachment validity remains a runtime rule in the existing ref-map
   # plugin. Check the new option, nested-record and state schemas here.
   for marker in ('bad_value','bad_sweep','bad_range','bad_duration','bad_progress','bad_dash','bad_state','bad_outline_state','bad_dash_width','bad_dash_color'):
    row=position(text,marker)['line']
    assert any(d['range']['start']['line']==row and d.get('code') in errors for d in diagnostics),(marker,diagnostics)
   hover=server.request('textDocument/hover',{'textDocument':{'uri':uri},'position':position(text,'inferred_word')})
   assert 'Layercake.Text' in json.dumps(hover),hover
   assert not any(d.get('code')=='syntax-check' for d in diagnostics),diagnostics
   print('PASS LuaLS invalid values, records, state patches and nested child refs',flush=True)
  finally:
   server.close()
   if artifacts:
    artifacts.mkdir(parents=True,exist_ok=True)
    (artifacts/'observations.json').write_text(json.dumps(observed,indent=2)+'\n')
    for path in (workspace/'stderr.log',workspace/'logs/service.log'):
     if path.exists():shutil.copy2(path,artifacts/path.name)

if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--server',default='lua-language-server')
 parser.add_argument('--artifacts',type=Path);args=parser.parse_args();run(args.server,args.artifacts)
