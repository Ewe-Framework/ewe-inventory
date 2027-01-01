local I,C=Inventory,Config
local check=I.check
local online,admins,drawn,armour,limits={},{},{},{},{}
local function send(src,event,...)
    TriggerClientEvent('ewe-inventory:'..event,src,...)
end
local function canManage(src,target)
    return target and I.players[target] and I.core:CanManagePlayer(src,target,'ManageInventory')
end
local function personal(src)
    if admins[src] then return canManage(src,admins[src]) and I.players[admins[src]] end
    return I.players[src]
end
-- Track the physical vehicle separately from the inventory key. A vehicle can
-- be re-registered or removed while its inventory is being viewed.
local trunks,viewing={},{}
local function setTrunk(src,spec)
    local vehicle=spec and spec.part=='trunk' and spec.vehicle or nil
    local previous=viewing[src]
    if previous==vehicle then return end
    if previous then
        viewing[src]=nil
        local trunk=trunks[previous]
        trunk.count=trunk.count-1
        if trunk.count==0 then
            trunks[previous]=nil
            I.core:CloseVehicleDoor(previous,trunk.door)
        end
    end
    if not vehicle then return end
    local trunk=trunks[vehicle]
    if not trunk then
        trunk={door=spec.front and 4 or 5,count=0}
        if not I.core:OpenVehicleDoor(vehicle,trunk.door) then return end
        trunks[vehicle]=trunk
    end
    viewing[src]=vehicle
    trunk.count=trunk.count+1
end
local function clearView(src)
    I.views[src],admins[src]=nil,nil
    setTrunk(src,nil)
end
local function close(src)
    clearView(src)
    send(src,'close')
end
AddEventHandler('entityRemoved',function(vehicle)
    if not trunks[vehicle] then return end
    trunks[vehicle]=nil
    for src,current in pairs(viewing) do
        if current==vehicle then
            viewing[src]=nil
            close(src)
        end
    end
end)
local function public(g)
    local out={id=g.id,w=g.w,h=g.h,items={},rev=g.rev,player=g.player,slots=g.slots,accepts=g.accepts}
    for _,v in ipairs(g.items) do
        local d=I.defs[v.name]
        local o={id=v.id,name=v.name,qty=v.qty,x=v.x,y=v.y,w=v.w,h=v.h,r=v.r,slot=v.slot,
            label=d and d.Label or v.name,missing=not d,meta={},actions={}}
        if d then
            o.description,o.image,o.equip,o.rotate=d.Description,d.Image,d.Equipment,d.Rotatable~=false
            o.stack,o.usable=d.limit,I.uses[v.name]~=nil or d.Consume or d.Ammo~=nil
            for _,k in ipairs({'durability','armour','ammunition','expires','serial'}) do o.meta[k]=v.meta[k] end
            for _,k in ipairs(d.Public or {}) do o.meta[k]=v.meta[k] end
            for k in pairs(I.actions[v.name] or {}) do o.actions[#o.actions+1]=k end
            if v.inside then o.inside=public(v.inside) end
        end
        out.items[#out.items+1]=o
    end
    return out
end
local function refresh(src)
    local key=I.views[src]
    if not key then return end
    local id=personal(src)
    if not id or not I.cache[id] or (key~=id and (not I.allowed(src,key) or not I.cache[key])) then return close(src) end
    local ext
    if key~=id then
        ext=public(I.cache[key])
        ext.label=I.spec[key].label
    end
    setTrunk(src,I.spec[key])
    local net=viewing[src] and NetworkGetNetworkIdFromEntity(viewing[src])
    send(src,'view',public(I.cache[id]),ext,admins[src] and GetPlayerName(admins[src]),net)
end
local function equipment(src,r,reset)
    local list={}
    for _,v in ipairs(r.items) do
        local d=I.defs[v.name]
        if v.slot and d then
            local part={id=v.id,look=d.Appearance,weapon=d.Weapon,back=d.Back,ammo=v.meta.ammunition,
                magazine=v.magazine or 0,tint=v.meta.tint,components={}}
            if v.inside then
                for _,mod in ipairs(v.inside.items) do
                    local component=d.Components and d.Components[mod.name]
                    if component then part.components[#part.components+1]=component end
                end
            end
            list[v.slot]=part
        end
    end
    local hand=drawn[src]
    if hand and (not list[hand.slot] or list[hand.slot].id~=hand.id) then drawn[src]=nil hand=nil end
    local vest=I.equipped(r,'armour')
    local value=vest and vest.meta.armour or 0
    local old=armour[src]
    local apply=reset or not old or old.id~=(vest and vest.id) or old.value~=value
    if apply then
        armour[src]={id=vest and vest.id,value=value,untilTime=GetGameTimer()+1500}
    end
    local back=list.main
    local visible=back and (not hand or hand.slot~='main') and {weapon=back.weapon,back=back.back,bag=list.backpack~=nil} or false
    Player(src).state:set('eweHolster',visible,true)
    send(src,'equipment',list,hand and hand.slot,apply and value or nil)
end
function I.sample(r)
    local src=online[r.id]
    if not src then return end
    local v,old=I.equipped(r,'armour'),armour[src]
    if not v or not old or old.id~=v.id or GetGameTimer()<old.untilTime then return end
    local ped=GetPlayerPed(src)
    if ped~=0 and DoesEntityExist(ped) then
        v.meta.armour=math.min(v.meta.armour,math.max(0,GetPedArmour(ped)))
    end
end
function I.changed(x,y,action)
    I.updateDrop(x)
    if y~=x then I.updateDrop(y) end
    for src,id in pairs(I.players) do
        if action~='layout' and (id==x or id==y) then equipment(src,I.cache[id]) end
    end
    for src,id in pairs(I.views) do
        local own=personal(src)
        if own==x or own==y or id==x or id==y then refresh(src) end
    end
end
local function open(src,key,target)
    local id=I.players[target or src]
    check(id and I.players[src],'NOT_READY')
    if key then check(I.allowed(src,key),'DENIED') end
    local ok,err=I.run(id,key,nil,nil,function() end)
    check(ok,err)
    check(id==I.players[target or src] and I.players[src],'STALE')
    admins[src],I.views[src]=target,key or id
    refresh(src)
end
exports('OpenInventory',function(src,key)
    local ok,err=pcall(open,src,key)
    if not ok then return I.failure(err) end
    return true
end)
local function guard(event,fn,delay)
    RegisterNetEvent('ewe-inventory:'..event,function(...)
        local src=source
        if not I.players[src] then return end
        limits[src]=limits[src] or {}
        local now=GetGameTimer()
        if now<(limits[src][event] or 0) then return end
        limits[src][event]=now+(delay or 80)
        local ok,err=pcall(fn,src,...)
        if not ok then
            local _,code=I.failure(err)
            send(src,'error',code)
            refresh(src)
        end
    end)
end
guard('open',function(src,d)
    check(type(d)=='table')
    open(src,I.external(src,d))
end,250)
guard('admin',function(src,target,account)
    check(I.int(target) and account and I.core:GetAccountId(target)==account and canManage(src,target),'DENIED')
    open(src,nil,target)
end)
guard('close',clearView,0)
local function usable(v)
    local d=check(I.defs[v.name],'UNKNOWN')
    check(not v.meta.expires or v.meta.expires>os.time(),'EXPIRED')
    check(not v.meta.durability or v.meta.durability>0,'BROKEN')
    return d
end
local function reload(r,v,remaining)
    local d=usable(v)
    check(d.Ammo and v.slot and I.equipped(r,v.slot)==v)
    -- Account for shots since the last periodic report in the same transaction.
    if remaining~=nil then
        check(remaining==0 or I.int(remaining,d.Clip))
        v.meta.ammunition=math.min(v.meta.ammunition,remaining)
    end
    local need=d.Clip-v.meta.ammunition
    local initial=need
    check(need>0,'MAGAZINE_FULL')
    for i=#r.items,1,-1 do
        local ammo=r.items[i]
        if ammo.name==d.Ammo and not ammo.slot then
            usable(ammo)
            local n=math.min(need,ammo.qty)
            v.meta.ammunition=v.meta.ammunition+n
            ammo.qty,need=ammo.qty-n,need-n
            if ammo.qty==0 then table.remove(r.items,i) end
            if need==0 then break end
        end
    end
    check(need<initial,'EMPTY')
    -- Old shot reports must never overwrite a newly loaded magazine.
    v.magazine=(v.magazine or 0)+1
end
guard('action',function(src,d)
    check(type(d)=='table')
    local own,key=check(personal(src),'DENIED'),check(I.views[src],'DENIED')
    local isAdmin=admins[src]
    local op=d.op
    check(type(op)=='string' and #op<=12)
    local a=d.external and key or own
    local b=d.toExternal and key or own
    if op=='give' then
        check(a==own and not isAdmin and I.int(d.target) and I.near(src,d.target),'DENIED')
        b=check(I.players[d.target],'DENIED')
    elseif op=='drop' then
        check(a==own and not isAdmin)
        b=I.drop(src)
    elseif op~='move' then b=a end
    local callback
    check(op=='move' or op=='add' or op=='remove' or op=='drop' or op=='use' or op=='give')
    local ok,err=I.run(a,b,op,own,function(l,r)
        check(I.views[src]==key and personal(src)==own and admins[src]==isAdmin,'STALE')
        check(key==own or I.allowed(src,key),'DENIED')
        check(l.rev==d.rev and (op~='move' or r.rev==d.toRev),'STALE')
        if op=='add' then
            check(isAdmin and I.int(d.qty,1000000),'DENIED')
            return I.add(l,d.name,d.qty)
        end
        local v,g=I.find(l,d.id)
        check(v,'MISSING')
        if op=='remove' then
            check(isAdmin,'DENIED')
            return I.remove(g,nil,d.qty,nil,v.id)
        end
        if op=='give' or op=='drop' then
            if op=='give' then check(I.players[d.target]==b and I.near(src,d.target),'DENIED') end
            I.move(l,r,v.id,{qty=d.qty})
        elseif op=='move' then
            local layout=l==r and not v.slot and not d.slot and not d.qty and d.x and I.node(r,d.container)==g
            I.move(l,r,v.id,{container=d.container,x=d.x,y=d.y,slot=d.slot,r=d.r==true,qty=d.qty,swap=true})
            if layout then return 'layout' end
        elseif op=='use' then
            check(a==own and not isAdmin,'DENIED')
            local def=usable(v)
            local handler=I.uses[v.name]
            if d.action then handler=check((I.actions[v.name] or {})[d.action],'NO_USE') end
            if handler then
                callback=function() handler.fn(src,I.copy(v),g.id) end
            elseif def.Consume then
                I.remove(g,nil,1,nil,v.id)
                callback=function() TriggerEvent('ewe-inventory:consumed',src,v.name) end
            elseif def.Ammo then reload(l,v)
            else error('NO_USE',0) end
        else error('INVALID',0) end
    end,{item=d.id,name=d.name,qty=d.qty,staff=isAdmin and I.players[src]})
    if not ok and op=='drop' then I.forget(b) end
    check(ok,err)
    if callback and I.players[src]==own then close(src) callback() end
end)
guard('weapon',function(src,slot)
    local id=I.players[src]
    local r=I.cache[id]
    check(slot=='main' or slot=='secondary')
    local v=check(I.equipped(r,slot),'MISSING')
    check(usable(v).Weapon)
    if drawn[src] and drawn[src].id==v.id then drawn[src]=nil
    else drawn[src]={id=v.id,slot=slot} end
    equipment(src,r)
end,300)
guard('ammo',function(src,id,n,magazine)
    check(n==0 or I.int(n,999))
    local hand=drawn[src]
    if not hand or hand.id~=id then return end
    local ok,err=I.run(src,nil,'sync',src,function(r)
        local v=check(I.equipped(r,hand.slot),'MISSING')
        check(v.id==id and magazine==(v.magazine or 0) and n<=v.meta.ammunition,'STALE')
        v.meta.ammunition=n
    end)
    if err~='STALE' then check(ok,err) end
end,40)
guard('reload',function(src,id,remaining,magazine)
    local hand=drawn[src]
    check(hand and hand.id==id and remaining~=nil,'STALE')
    local ok,err=I.run(src,nil,'reload',src,function(r)
        local v=check(I.equipped(r,hand.slot),'MISSING')
        check(drawn[src]==hand and v.id==id and magazine==(v.magazine or 0),'STALE')
        reload(r,v,remaining)
    end)
    check(ok,err)
end,500)
local function join(src,char)
    local key='char:'..char
    local c=I.core:GetCharacter(src)
    if not c or c.id~=char then return end
    I.spec[key]={player=true,persist=true,w=C.Pockets.Width,h=C.Pockets.Height}
    local ok,err=I.run(key,nil,nil,nil,function() end)
    if not ok then print('Inventory load failed: '..err) return end
    c=I.core:GetCharacter(src)
    if not c or c.id~=char then return end
    I.players[src],online[key],drawn[src]=key,src,nil
    equipment(src,I.cache[key],true)
    I.sendDrops(src)
    TriggerEvent('ewe-inventory:loaded',src,char)
end
AddEventHandler('ewe:jobs:changed',function(_,char)
    for src,key in pairs(I.views) do
        if (not char or I.players[src]=='char:'..char) and key~=personal(src) and not I.allowed(src,key) then
            close(src)
        end
    end
end)
AddEventHandler('ewe:player:ready',function(src,char) if I.active then join(src,char) end end)
AddEventHandler('ewe:player:leaving',function(src)
    local key=I.players[src]
    if not key then return end
    for other,target in pairs(admins) do if target==src then close(other) end end
    clearView(src)
    I.players[src],limits[src],drawn[src]=nil,nil,nil
    local r=I.cache[key]
    local vest=I.equipped(r,'armour')
    local last=vest and vest.meta.armour
    local sample=I.copy(r)
    I.sample(sample)
    online[key],armour[src]=nil,nil
    I.flush(key)
    if vest and I.equipped(sample,'armour').meta.armour~=last then
        I.run(key,nil,'sync',key,function(root)
            local item=I.equipped(root,'armour')
            if item and item.id==vest.id then item.meta.armour=I.equipped(sample,'armour').meta.armour end
        end)
    end
end)
AddEventHandler('onResourceStop',function(owner)
    if owner==GetCurrentResourceName() then
        if GetResourceState('ewe-core')=='started' then
            for vehicle,trunk in pairs(trunks) do I.core:CloseVehicleDoor(vehicle,trunk.door) end
        end
        for src in pairs(I.players) do Player(src).state:set('eweHolster',false,true) end
    end
end)
CreateThread(function()
    while true do
        Wait(1500)
        for src,id in pairs(I.players) do
            local key=I.views[src]
            if key and (not personal(src) or (key~=personal(src) and not I.allowed(src,key))) then close(src) end
            local v=I.equipped(I.cache[id],'armour')
            local old=armour[src]
            if v and old and GetGameTimer()>old.untilTime and GetPlayerPed(src)~=0 and GetPedArmour(GetPlayerPed(src))<v.meta.armour then
                I.run(id,nil,'sync',id,function() end)
            end
        end
    end
end)
function I.start()
    local fields={}
    for _,slot in ipairs(C.Equipment) do if slot.Field then fields[slot.Field]=true end end
    assert(I.core:RegisterInventoryProvider(fields),'Another inventory provider is active')
    I.active=true
    TriggerEvent('ewe-inventory:ready')
    for _,id in ipairs(GetPlayers()) do
        local src=tonumber(id)
        local c=I.core:GetCharacter(src)
        if c then join(src,c.id) end
    end
    print('EWE inventory ready')
end
