local I,C=Inventory,Config
local vehicles,models,drops={},{},{}
local boxes={}
local boxModel=joaat(C.DropModel)
local dropsChanged=false
local T=InventoryLocales[C.Language] or InventoryLocales['en-NZ']
for name,v in pairs(C.Models) do models[joaat(name)]=type(v)=='string' and C.Vehicles[v] or v end
local function point(src)
    local ped=GetPlayerPed(src)
    if ped~=0 and DoesEntityExist(ped) then return GetEntityCoords(ped) end
end
function I.near(src,target)
    local a,b=point(src),point(target)
    return a and b and src~=target and GetPlayerRoutingBucket(src)==GetPlayerRoutingBucket(target) and #(a-b)<=C.GiveDistance
end
local function dimensions(w,h)
    I.check(I.int(w,32) and I.int(h,32))
end
local function register(d,owner,stash)
    local id=I.key(d.Id)
    dimensions(d.Width,d.Height)
    I.check(not id:find(':') and (not I.spec[id] or I.spec[id].owner==owner))
    if stash then I.check(d.Coords or d.Entity or d.Access) end
    I.spec[id]={w=d.Width,h=d.Height,label=d.Label or id,coords=d.Coords,entity=d.Entity,
        distance=d.Distance or 2.0,bucket=d.Bucket or (d.Coords and 0),access=d.Access,owner=owner,stash=stash,
        accepts=d.Accepts,maxWeight=d.MaxWeight,persist=d.Persistent~=false}
    return id
end
exports('RegisterStash',function(d) return register(d,GetInvokingResource(),true) end)
exports('CreateInventory',function(d) return register(d,GetInvokingResource(),false) end)
local function vehicleKey(v,part)
    I.check(DoesEntityExist(v) and GetEntityType(v)==2,'DENIED')
    local spec=models[GetEntityModel(v)] or C.Vehicles[GetVehicleType(v)]
    local size=I.check(spec and (part=='trunk' or part=='glovebox') and spec[part],'DENIED')
    local info=vehicles[v] or {id=I.uid()}
    vehicles[v]=info
    local id=(info.permanent and 'vin:' or 'temp:')..info.id..':'..part
    I.spec[id]={w=size.Width,h=size.Height,label=T[part],persist=info.permanent,vehicle=v,
        front=spec.front,part=part,access=info.access,owner=info.owner,seats=spec.seats,accepts=spec[part..'Accepts']}
    return id
end
exports('GetVehicleInventory',vehicleKey)
exports('RegisterVehicle',function(v,vin,access)
    I.check(DoesEntityExist(v) and GetEntityType(v)==2 and type(vin)=='string' and #vin<100 and vin:match('^[%w_-]+$'))
    for other,info in pairs(vehicles) do
        I.check(other==v or not info.permanent or info.id~=vin,'BUSY')
    end
    local prev=vehicles[v]
    if prev and not prev.permanent then
        for _,part in ipairs({'trunk','glovebox'}) do
            local key='temp:'..prev.id..':'..part
            I.check(not I.cache[key] or #I.cache[key].items==0,'BUSY')
            I.check(I.forget(key),'BUSY')
        end
    elseif prev then I.check(prev.id==vin,'BUSY') end
    vehicles[v]={id=vin,permanent=true,access=access,owner=GetInvokingResource()}
    return true
end)
AddEventHandler('entityRemoved',function(v)
    local drop=boxes[v]
    if drop then
        boxes[v],drop.box,drop.net=nil,nil,nil
        return
    end
    for _,s in pairs(I.spec) do if s.entity==v then s.disabled=true end end
    local info=vehicles[v]
    if not info then return end
    vehicles[v]=nil
    for _,part in ipairs({'trunk','glovebox'}) do
        local key=(info.permanent and 'vin:' or 'temp:')..info.id..':'..part
        if I.spec[key] then
            I.spec[key].vehicle=nil
            if not info.permanent then CreateThread(function() while not I.forget(key) do Wait(50) end end) end
        end
    end
end)
function I.allowed(src,key)
    local s=I.spec[key]
    local pos=point(src)
    if not s or not pos or s.disabled then return false end
    local bucket=GetPlayerRoutingBucket(src)
    if s.bucket and s.bucket~=bucket then return false end
    if s.part then
        local v=s.vehicle
        if not v or not DoesEntityExist(v) or GetEntityRoutingBucket(v)~=bucket then return false end
        local ped=GetPlayerPed(src)
        if s.part=='glovebox' then
            if GetVehiclePedIsIn(ped,false)~=v then return false end
            if s.seats then
                local ok=false
                for _,seat in ipairs(s.seats) do if GetPedInVehicleSeat(v,seat)==ped then ok=true end end
                if not ok then return false end
            end
        else
            if GetVehicleDoorLockStatus(v)>1 or GetVehiclePedIsIn(ped,false)~=0 then return false end
            local diff=pos-GetEntityCoords(v)
            local h=math.rad(GetEntityHeading(v))
            local along=(diff.y*math.cos(h)-diff.x*math.sin(h))*(s.front and 1 or -1)
            if #diff>5.0 or along<0.25 or math.abs(diff.x*math.cos(h)+diff.y*math.sin(h))>2.4 then return false end
        end
    elseif s.stash then
        if s.entity and (not DoesEntityExist(s.entity) or GetEntityRoutingBucket(s.entity)~=bucket) then return false end
        local p=s.entity and GetEntityCoords(s.entity) or s.coords
        if p and #(pos-vector3(p.x,p.y,p.z))>s.distance then return false end
    else return false end
    if s.access then
        local ok,result=pcall(s.access,src,key)
        return ok and result==true
    end
    return true
end
function I.external(src,d)
    if d.net then
        I.check(I.int(d.net,65535))
        return vehicleKey(NetworkGetEntityFromNetworkId(d.net),d.part)
    end
    return d.key
end
function I.drop(src)
    local key='drop:'..I.uid()
    local pos=I.check(point(src),'DENIED')
    local heading=math.rad(GetEntityHeading(GetPlayerPed(src)))
    pos=pos+vector3(-math.sin(heading)*0.75,math.cos(heading)*0.75,0.0)
    I.spec[key]={id=key,drop=true,stash=true,coords=pos,distance=2.5,label=T.ground,w=8,h=6,bucket=GetPlayerRoutingBucket(src)}
    return key
end
local function removeBox(drop)
    local box=drop.box
    if not box or boxes[box]~=drop then return end
    boxes[box],drop.box,drop.net=nil,nil,nil
    if DoesEntityExist(box) then DeleteEntity(box) end
end

local function spawnBox(drop,s)
    if drop.box then return end
    local p=s.coords
    local box=CreateObjectNoOffset(boxModel,p.x,p.y,p.z-0.7,true,true,false)
    if not box or box==0 then return end
    drop.box,boxes[box]=box,drop
    local function configure()
        local deadline=GetGameTimer()+3000
        while boxes[box]==drop and not DoesEntityExist(box) and GetGameTimer()<deadline do Wait(50) end
        if boxes[box]~=drop then return end
        if not DoesEntityExist(box) then return removeBox(drop) end
        SetEntityRoutingBucket(box,s.bucket)
        SetEntityOrphanMode(box,2)
        FreezeEntityPosition(box,true)
        Entity(box).state:set('eweDrop',s.id,true)
        drop.net=NetworkGetNetworkIdFromEntity(box)
        dropsChanged=true
    end
    if DoesEntityExist(box) then configure() else CreateThread(configure) end
end

local function removeDrop(key,drop)
    if not I.forget(key) then return end
    drops[key]=nil
    removeBox(drop)
    dropsChanged=true
end

-- Only a committed transfer can create a visible drop.
function I.updateDrop(key)
    local s=I.spec[key]
    if not s or not s.drop then return end
    local drop=drops[key]
    if #I.cache[key].items==0 then
        if drop then removeDrop(key,drop) end
    elseif not drop then
        drop={expires=os.time()+C.DropMinutes*60}
        drops[key]=drop
        spawnBox(drop,s)
    end
end

function I.sendDrops(src)
    local list={}
    local p=point(src)
    if not p then return end
    local bucket=GetPlayerRoutingBucket(src)
    for key,drop in pairs(drops) do
        local s=I.spec[key]
        if s.bucket==bucket and #(p-s.coords)<60 then list[key]={pos=s.coords,net=drop.net} end
    end
    TriggerClientEvent('ewe-inventory:drops',src,list)
end
CreateThread(function()
    local nextScan=0
    while true do
        Wait(250)
        local now=GetGameTimer()
        local scan=next(drops) and now>=nextScan
        if scan then
            nextScan=now+2500
            for key,drop in pairs(drops) do
                if os.time()>=drop.expires then removeDrop(key,drop)
                elseif not drop.box then spawnBox(drop,I.spec[key]) end
            end
        end
        if scan or dropsChanged then
            dropsChanged=false
            for src in pairs(I.players) do I.sendDrops(src) end
        end
    end
end)
AddEventHandler('onResourceStop',function(owner)
    if owner==GetCurrentResourceName() then
        for _,drop in pairs(drops) do removeBox(drop) end
        return
    end
    for _,s in pairs(I.spec) do if s.owner==owner then s.disabled=true end end
    for v,info in pairs(vehicles) do
        if info.owner==owner then info.access=function() return false end end
    end
end)
