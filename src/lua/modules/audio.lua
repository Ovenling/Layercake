
return function(M)
  local A=M._sfx
  local states=setmetatable({}, {__mode='k'})
  local Sfx={}
  Sfx.__index=Sfx
  local function check(ok,message)
    if not ok then error('scene.sfx: '..message,3) end
  end
  local function array(value,label)
    check(type(value)=='table',label..' must be a dense array')
    local count=0
    for key in pairs(value) do
      check(type(key)=='number' and key%1==0 and key>=1 and key<=#value,label..' must be a dense array')
      count=count+1
    end
    check(count==#value,label..' must be a dense array')
    return value
  end
  function A._scene(owner,origin)
    local result=setmetatable({},Sfx)
    states[result]={owner=owner,origin=origin}
    return result
  end
  local function schedule(self,name,args,...)
    local state=states[self]
    check(state~=nil,'expected scene.sfx')
    check(state.owner.videoSetup,'declare sounds during setup, not frame callbacks')
    check(select('#',...)==0 and type(args)=='table','expected one table containing times and options')
    local count=0
    for key in pairs(args) do
      if type(key)=='number' then
        check(key%1==0 and key>=1 and key<=#args,'sound times must be a dense array')
        count=count+1
      else
        check(key=='volume' or key=='pan' or (key=='variant' and
          (name=='key_press' or name=='error' or name=='warning' or name=='unlock' or name=='success' or name=='suspense')),
          'unknown sound option '..tostring(key))
      end
    end
    check(count==#args,'sound times must be a dense array')
    local cues=state.owner.sfxCues
    check(#cues+#args<=100000,'too many sound cues (maximum 100000)')
    local pending={}
    for _,at in ipairs(args) do
      check(type(at)=='number' and at==at and at>=0 and at<math.huge,'sound time must be finite non-negative seconds')
      pending[#pending+1]={sound=name,at=state.origin+at,volume=args.volume,pan=args.pan,variant=args.variant}
    end
    -- Empty calls still validate their options; a rejected call appends nothing.
    if #pending==0 then
      A._source {cues={{sound=name,at=0,volume=args.volume,pan=args.pan,variant=args.variant}}}
    end
    local source=A._source {cues=pending}
    for _,cue in ipairs(source.cues) do cues[#cues+1]=cue end
    return self
  end
  for _,name in ipairs({'whoosh','click','pop','impact','key_press',
    'notification','success','error','warning','toggle','snap','tick',
    'typewriter','shutter','page_turn','stamp','lock','unlock','coin','sparkle',
    'suspense','rewind','tape_stop','modem'}) do
    Sfx[name]=function(self,args,...) return schedule(self,name,args,...) end
  end
  function A._tracks(authored,cues)
    local tracks={}
    if authored~=nil then
      check(type(authored)=='table' and states[authored]==nil,'audio expects a file track or an array of file tracks')
      local input
      if authored.src~=nil or authored.sounds~=nil then input={authored}
      else input=array(authored,'audio tracks') end
      for _,track in ipairs(input) do
        check(type(track)=='table' and states[track]==nil and track.sounds==nil,
          'declare built-in sounds through scene.sfx; audio is for file tracks')
        local copy={}
        for key,value in pairs(track) do copy[key]=value end
        tracks[#tracks+1]=copy
      end
    end
    if cues and #cues>0 then tracks[#tracks+1]={sounds=A._source {cues=cues}} end
    return tracks
  end
end
