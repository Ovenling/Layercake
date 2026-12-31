
local M={}
local nodes=setmetatable({}, {__mode='k'})
local nextId=0
local function descendant(node,root)
 while node do if node==root then return true end;local meta=nodes[node];node=meta and meta.parent end
 return false
end
local function bump(node,topology)
 local meta=nodes[node];if not meta then return end
 local owner=meta.owner;owner.revision=owner.revision+1
 local revision=owner.revision
 while meta do
  meta.revision=revision
  if topology then meta.topology_revision=revision end
  meta=meta.parent and nodes[meta.parent]
 end
 return revision
end
function M.fallback(node)
 local meta=nodes[node]
 while meta do meta.eligible=false;meta=meta.parent and nodes[meta.parent] end
 bump(node,true)
end
local function detach(value,node,depth,seen)
 if type(value)=='userdata' then M.fallback(node);return value end
 if type(value)~='table' then return value end
 depth=(depth or 0)+1;assert(depth<=64,'incremental property exceeds 64 levels')
 seen=seen or {};assert(not seen[value],'cyclic incremental property');seen[value]=true
 local copy={};for key,item in pairs(value) do copy[key]=detach(item,node,depth,seen) end
 seen[value]=nil;return copy
end
local function equal(a,b,depth)
 if a==b then return true end
 if type(a)~='table' or type(b)~='table' then return false end
 depth=(depth or 0)+1;if depth>64 then return false end
 for key,item in pairs(a) do if not equal(item,b[key],depth) then return false end end
 for key in pairs(b) do if a[key]==nil then return false end end
 return true
end
function M.write(node,key,value)
 local meta=nodes[node];if not meta then node.props[key]=value;return value end
 local kind=type(value)
 if kind=='table' or kind=='userdata' then value=detach(value,node) end
 -- New topology is materialized in full; initial properties need no dirty keys.
 if meta.initializing then node.props[key]=value;return value end
 local previous=node.props[key]
 local same=previous==value
 if not same and kind=='table' and type(previous)=='table' then same=equal(previous,value) end
 if not same then
  local revision=bump(node,false)
  local entry=meta.pending
  if not entry then entry={keys={}};meta.pending=entry end
  entry.keys[key]=revision;meta.owner.dirty[node]=entry
  node.props[key]=value
 end
 return value
end
function M.finish(node) local meta=nodes[node];if meta then meta.initializing=false end end
function M.topology(node) bump(node,true) end
function M.show(node,hidden)
 if node._layercake_hidden~=hidden then node._layercake_hidden=hidden;bump(node,true) end
end
function M.changes(root,since,borrow)
 local result={};local built=0;local meta=nodes[root];if not meta then return result,built end
 for node,entry in pairs(meta.owner.dirty) do
  if not meta.parent or descendant(node,root) then
   -- Only the synchronous native collector borrows these per-node buffers. It
   -- consumes every key before acknowledgement or another frame can reuse them.
   -- Ordinary Lua descriptor calls still receive independently owned copies.
   local change=borrow and entry.change
   local keys=change and change.properties or {}
   for i=#keys,1,-1 do keys[i]=nil end
   for key,revision in pairs(entry.keys) do if revision>since then keys[#keys+1]=key end end
   if #keys>0 then
    if #keys>1 then table.sort(keys) end
    if not change then
     change={node=node,identity=nodes[node].identity,properties=keys};built=built+1
     if borrow then entry.change=change end
    end
    result[#result+1]=change
   end
  end
 end
 -- The native collector orders its borrowed descriptors in Rust. Public Lua
 -- descriptors keep the same identity order and independently owned buffers.
 if not borrow then table.sort(result,function(a,b)return a.identity<b.identity end) end
 return result,built
end
function M.describe(node,since,borrow)
 local meta=nodes[node];if not meta then return nil end
 local result={identity=meta.identity,revision=meta.revision,topology_revision=meta.topology_revision,eligible=meta.eligible}
 if since and since>=0 then
  result.changes,result.change_descriptors_built=M.changes(node,since,borrow)
 end
 return result
end
function M.acknowledge(root,revision)
 local meta=nodes[root];if not meta then return end
 for node,entry in pairs(meta.owner.dirty) do
  if not meta.parent or descendant(node,root) then
   for key,changed in pairs(entry.keys) do if changed<=revision then entry.keys[key]=nil end end
   if not next(entry.keys) then meta.owner.dirty[node]=nil end
  end
 end
end
function M.attach(owner,node,parent)
 if not owner or not owner.incremental then return end
 owner.revision=owner.revision or 0;owner.dirty=owner.dirty or {}
 nextId=nextId+1
 nodes[node]={owner=owner,parent=parent,identity=nextId,revision=0,topology_revision=0,eligible=true,initializing=true}
 node._layercake_identity=nextId
 -- Native helpers updating managed nodes must use the same journal as :set.
 node._layercake_write=M.write
 node._layercake_delta=function(since,borrow)return M.describe(node,since,borrow) end
 node._layercake_ack=function(revision)M.acknowledge(node,revision) end
 if parent then bump(parent,true) end
end
return M
