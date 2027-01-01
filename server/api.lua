local I=Inventory
local function actor() return GetInvokingResource() or 'server' end
exports('ItemExists',function(name) return I.defs[name]~=nil end)
exports('IsReady',function(src) return I.active==true and (not src or I.players[src]~=nil) end)
exports('RegisterItem',function(name,d) return I.define(name,d,actor()) end)
exports('RegisterItems',function(items)
    for name,d in pairs(items) do I.define(name,d,actor()) end
    return true
end)
exports('RegisterUsableItem',function(name,fn)
    I.uses[name]={owner=actor(),fn=fn}
end)
exports('RegisterItemAction',function(name,label,fn)
    I.actions[name]=I.actions[name] or {}
    I.actions[name][label]={owner=actor(),fn=fn}
end)
AddEventHandler('onResourceStop',function(owner)
    for k,v in pairs(I.owners) do if v==owner then I.defs[k],I.owners[k]=nil,nil end end
    for k,v in pairs(I.uses) do if v.owner==owner then I.uses[k]=nil end end
    for _,actions in pairs(I.actions) do
        for k,v in pairs(actions) do if v.owner==owner then actions[k]=nil end end
    end
end)
exports('GetInventory',function(id) return I.read(id,function(r) return r end) end)
exports('GetContainer',function(id,item) return I.read(id,function(r) return I.node(r,item) end) end)
exports('GetEquippedItem',function(id,slot) return I.read(id,function(r) return I.equipped(r,slot) end) end)
exports('GetItemById',function(id,item) return I.read(id,function(r) return I.find(r,item) end) end)
exports('GetMetadata',function(id,item) return I.read(id,function(r) return I.check(I.find(r,item),'MISSING').meta end) end)
exports('SetMetadata',function(id,item,patch)
    return I.run(id,nil,'metadata',actor(),function(r)
        local v=I.check(I.find(r,item),'MISSING')
        for k,x in pairs(patch) do v.meta[k]=x end
    end,{item=item})
end)
-- Search scopes select items for reads only. A move or removal still needs a specific inventory.
local function visit(grid,scope,match)
    for _,item in ipairs(grid.items) do
        local included=(scope~='pockets' or not item.slot) and (scope~='equipment' or item.slot)
        if included and match(item) then return true end
        if scope=='all' and item.inside and visit(item.inside,scope,match) then return true end
    end
end

local function visitScope(root,scope,match)
    if scope=='all' then return visit(root,scope,match) end
    if scope=='pockets' or scope=='equipment' then
        I.check(root.player,'INVALID')
        return visit(root,scope,match)
    end
    if scope=='backpack' or scope=='carried' then
        I.check(root.player,'INVALID')
        if scope=='carried' and visit(root,nil,match) then return true end
        local bag=I.equipped(root,'backpack')
        if bag and bag.inside then return visit(bag.inside,nil,match) end
        return
    end
    return visit(I.node(root,scope),nil,match)
end

local function search(id,name,meta,scope,mode,n)
    return I.read(id,function(root)
        local list=mode=='find' and {} or nil
        local count=0
        visitScope(root,scope,function(item)
            if not I.matches(item,name,meta) then return false end
            if list then list[#list+1]=item end
            count=count+item.qty
            return mode=='has' and count>=n
        end)
        if mode=='has' then return count>=n end
        return list or count
    end)
end
exports('FindItems',function(id,name,meta,scope) return search(id,name,meta,scope,'find') end)
exports('HasItem',function(id,name,n,meta,scope) return search(id,name,meta,scope,'has',n or 1) end)
exports('GetItemCount',function(id,name,meta,scope) return search(id,name,meta,scope,'count') end)
exports('CanCarryItem',function(id,name,n,meta,container)
    return I.run(id,nil,nil,nil,function(r) I.add(r,name,n or 1,meta,container) end)
end)
exports('AddItem',function(id,name,n,meta,container)
    return I.run(id,nil,'add',actor(),function(r) I.add(r,name,n or 1,meta,container) end,{name=name,qty=n or 1})
end)
exports('RemoveItem',function(id,name,n,meta,container)
    return I.run(id,nil,'remove',actor(),function(r) I.remove(I.node(r,container),name,n or 1,meta,nil,container=='pockets') end,{name=name,qty=n or 1})
end)
local function move(a,b,item,p)
    return I.run(a,b,'move',actor(),function(l,r) I.move(l,r,item,p or {}) end,{item=item,qty=p and p.qty})
end
exports('MoveItem',move)
exports('EquipItem',function(id,item,slot) return move(id,id,item,{slot=slot,swap=true}) end)
exports('UnequipItem',function(id,slot)
    return I.run(id,nil,'unequip',actor(),function(r) I.move(r,r,I.check(I.equipped(r,slot),'MISSING').id,{}) end)
end)
exports('ClearInventory',function(id,container)
    return I.run(id,nil,'clear',actor(),function(r)
        local g=I.node(r,container)
        for i=#g.items,1,-1 do
            if container~='pockets' or not g.items[i].slot then table.remove(g.items,i) end
        end
    end)
end)
exports('SaveInventory',function(id) return I.run(id,nil,'sync',actor(),function() end) end)

-- Only the trusted core may provide SQL to this transaction.
exports('CommitCash',function(src,char,item,delta,queries,tx)
    if GetInvokingResource()~='ewe-core' or not I.active or not I.int(math.abs(delta)) then return false,'DENIED' end
    local key='char:'..char
    if I.players[src]~=key then return false,'STALE' end
    return I.run(key,nil,delta>0 and 'add' or 'remove','ewe-core',function(root)
        I.check(I.players[src]==key,'STALE')
        if delta>0 then I.add(root,item,delta) else I.remove(root,item,-delta,nil,nil,true) end
    end,{transaction=tx,name=item,qty=math.abs(delta)},queries)
end)
