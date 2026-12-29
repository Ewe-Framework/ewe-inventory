Inventory={defs={},owners={},uses={},actions={},slots={}}
local I,C=Inventory,Config
for _,slot in ipairs(C.Equipment) do
    assert(not I.slots[slot.Slot], 'Duplicate equipment slot: '..slot.Slot)
    I.slots[slot.Slot]={Label=slot.Label}
end

function I.check(ok,code)
    if not ok then error(code or 'INVALID',0) end
    return ok
end
local check=I.check
function I.int(v,max)
    return type(v)=='number' and v%1==0 and v>=1 and v<=(max or 100000000)
end
function I.copy(t)
    if type(t)~='table' then return t end
    local r={}
    for k,v in pairs(t) do r[k]=I.copy(v) end
    return r
end
function I.define(name,d,owner)
    check(type(name)=='string' and name:match('^[%w_-]+$') and #name<=64)
    check(type(d.Label)=='string' and I.int(d.Width,32) and I.int(d.Height,32))
    if d.Weight then check(I.int(d.Weight)) end
    if d.Equipment then check(I.slots[d.Equipment]) end
    if d.Container then check(I.int(d.Container.Width,32) and I.int(d.Container.Height,32)) end
    if d.Weapon then check(d.Ammo and I.int(d.Clip,999) and (d.Equipment=='main' or d.Equipment=='secondary')) end
    if d.Stackable then check(I.int(d.MaxStack) and not (d.Equipment or d.Slots or d.Container or d.Serial)) end
    check(not I.owners[name] or I.owners[name]==owner)
    d.limit=d.Stackable and d.MaxStack or 1
    I.defs[name],I.owners[name]=d,owner
    return true
end
for _,group in ipairs({'Items','Weapons','Wearables'}) do
    for name,definition in pairs(C[group]) do
        assert(not I.defs[name], 'Duplicate inventory item: '..name)
        if definition.Stackable==nil then definition.Stackable=false end
        local ok,err=pcall(I.define,name,definition)
        assert(ok, ('Check Config.%s[%q]: %s'):format(group,name,tostring(err)))
    end
end

local function same(a,b)
    if type(a)~='table' or type(b)~='table' then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function I.new(name,n,meta)
    local d=check(I.defs[name],'UNKNOWN')
    local item={id=I.uid(),name=name,qty=n,meta=I.copy(d.Defaults or {}),w=d.Width,h=d.Height,weight=d.Weight}
    for k,v in pairs(meta or {}) do item.meta[k]=I.copy(v) end
    if d.Serial and not item.meta.serial then item.meta.serial=item.id end
    if d.Container or d.Slots then
        local g=d.Container or {}
        item.inside={id=item.id,w=g.Width or 0,h=g.Height or 0,items={},slots=d.Slots,accepts=g.Accepts,bag=d.Equipment=='backpack'}
    end
    return item
end
function I.validateWeight(g)
    local total=0
    for _,v in ipairs(g.items) do
        local d=I.defs[v.name]
        total=total+(d and d.Weight or v.weight or 0)*v.qty
        if v.inside then total=total+I.validateWeight(v.inside) end
    end
    local max=g.player and C.MaxWeight or g.maxWeight
    check(not max or total<=max,'FULL')
    return total
end
function I.find(root,id)
    for i,v in ipairs(root.items) do
        if v.id==id then return v,root,i end
        if v.inside then
            local a,b,c=I.find(v.inside,id)
            if a then return a,b,c end
        end
    end
end
function I.node(root,id)
    if not id or id==root.id or (root.player and id=='pockets') then return root end
    local v=check(I.find(root,id),'MISSING')
    check(I.defs[v.name],'UNKNOWN')
    return check(v.inside)
end
function I.equipped(root,slot)
    for _,v in ipairs(root.items) do if v.slot==slot then return v end end
end
local function accepts(list,name)
    if not list then return true end
    for _,key in ipairs(list) do if key==name then return true end end
end
local function size(item,r)
    if r then return item.h,item.w end
    return item.w,item.h
end
local function overlap(g,v,x,y,r)
    local w,h=size(v,r)
    if x+w-1>g.w or y+h-1>g.h then return false end
    for _,o in ipairs(g.items) do
        if not o.slot then
            local a,b=size(o,o.r)
            if x<o.x+a and x+w>o.x and y<o.y+b and y+h>o.y then return o end
        end
    end
end
local function place(g,v,x,y,r,slot)
    v.x,v.y,v.r,v.slot=x,y,r,slot
    g.items[#g.items+1]=v
end
local function compatible(a,b)
    return a.name==b.name and same(a.meta,b.meta) and I.defs[a.name].limit>1
end
local function merge(a,b)
    local n=math.min(b.qty,I.defs[a.name].limit-a.qty)
    a.qty,b.qty=a.qty+n,b.qty-n
end
local function put(g,v,p,swap)
    local d=check(I.defs[v.name],'UNKNOWN')
    local hit
    if p.slot then
        local slot=check(g.slots and g.slots[p.slot])
        if g.player then
            check(d.Equipment==p.slot)
            check(not v.meta.expires or v.meta.expires>os.time(),'EXPIRED')
            check(not v.meta.durability or v.meta.durability>0,'BROKEN')
        else check(accepts(slot.Accepts,v.name)) end
        hit=I.equipped(g,p.slot)
    else
        check(accepts(g.accepts,v.name))
        if p.x==nil then
            for _,o in ipairs(g.items) do
                if not o.slot and compatible(o,v) then merge(o,v) end
                if v.qty==0 then return end
            end
            for _,r in ipairs({false,true}) do
                if not r or (d.Rotatable~=false and v.w~=v.h) then
                    for y=1,g.h do for x=1,g.w do
                        if overlap(g,v,x,y,r)==nil then return place(g,v,x,y,r) end
                    end end
                end
            end
            error('FULL',0)
        end
        check(I.int(p.x,g.w) and I.int(p.y,g.h) and (not p.r or d.Rotatable~=false))
        hit=overlap(g,v,p.x,p.y,p.r)
        check(hit~=false)
    end
    if hit then
        if compatible(hit,v) then
            check(hit.qty+v.qty<=d.limit,'FULL')
            return merge(hit,v)
        end
        check(swap and hit~=swap.parent and not (hit.inside and I.find(hit.inside,swap.g.id)),'FULL')
        local _,_,index=I.find(g,hit.id)
        table.remove(g.items,index)
        put(swap.g,hit,swap.pos)
        if not p.slot then check(overlap(g,v,p.x,p.y,p.r)==nil,'FULL') end
    end
    if p.slot then place(g,v,nil,nil,false,p.slot) else place(g,v,p.x,p.y,p.r==true) end
end
local function depth(g,inBag,n)
    check(n<=5)
    for _,v in ipairs(g.items) do
        if v.inside then
            check(not (inBag and v.inside.bag))
            depth(v.inside,inBag or v.inside.bag,n+1)
        end
    end
end
function I.move(a,b,id,p)
    local v,g,i=I.find(a,id)
    check(v,'MISSING')
    local n=p.qty or v.qty
    check(I.int(n,v.qty))
    local dest=I.node(b,p.container)
    check(not v.inside or (dest~=v.inside and not I.find(v.inside,dest.id)))
    local swap
    if n==v.qty then
        table.remove(g.items,i)
        if p.swap then swap={g=g,pos={x=v.x,y=v.y,r=v.r,slot=v.slot},parent=I.find(a,g.id)} end
    else
        v.qty=v.qty-n
        v=I.new(v.name,n,v.meta)
    end
    put(dest,v,p,swap)
    depth(b,false,0)
    if a~=b then depth(a,false,0) end
    return v
end
function I.add(root,name,n,meta,container)
    local g=I.node(root,container)
    local d=check(I.defs[name],'UNKNOWN')
    check(I.int(n) and n<=d.limit*1024)
    while n>0 do
        local count=math.min(n,d.limit)
        put(g,I.new(name,count,meta),{})
        n=n-count
    end
    depth(root,false,0)
    I.validateWeight(root)
end
function I.matches(v,name,meta)
    if name and v.name~=name then return false end
    for k,x in pairs(meta or {}) do if not same(v.meta[k],x) then return false end end
    return true
end
function I.remove(g,name,n,meta,id,pockets)
    check(I.int(n) and (name or id))
    for i=#g.items,1,-1 do
        local v=g.items[i]
        if (not pockets or not v.slot) and (not id or v.id==id) and I.matches(v,name,meta) then
            local take=math.min(n,v.qty)
            v.qty,n=v.qty-take,n-take
            if v.qty==0 then table.remove(g.items,i) end
            if n==0 then return end
        end
    end
    error('MISSING',0)
end
