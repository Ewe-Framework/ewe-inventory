local A=InventoryInteractions
local inv=exports['ewe-inventory']
local models,stashes,bindings={},{},{}
local provider,removeTrunk
local failed={}
for name,spec in pairs(Config.Models) do
    models[joaat(name)]=type(spec)=='string' and Config.Vehicles[spec] or spec
end

function A.profile(vehicle)
    return models[GetEntityModel(vehicle)] or Config.Vehicles[GetVehicleType(vehicle)]
end

function A.trunkBone(vehicle)
    local profile=A.profile(vehicle)
    if not profile or not profile.trunk then return end
    return profile.front and 'bonnet' or 'boot'
end

local function bonePosition(vehicle,name)
    local bone=GetEntityBoneIndexByName(vehicle,name)
    if bone~=-1 then
        local pos=GetWorldPositionOfEntityBone(vehicle,bone)
        if pos and (pos.x~=0 or pos.y~=0 or pos.z~=0) then return pos end
    end
end

-- GEM's door placement uses the latch, since the boot pivot sits by the rear glass.
-- https://github.com/Pride-of-The-South/gem_vehicles/blob/main/client/doors.lua
function A.trunkPosition(vehicle)
    local name=A.trunkBone(vehicle)
    if not name then return end
    local front=name=='bonnet'
    if not front then
        local handle=bonePosition(vehicle,'handle_boot')
        if handle then return handle end
    end

    local min,max=GetModelDimensions(GetEntityModel(vehicle))
    local edge=front and max.y or min.y
    local hinge=bonePosition(vehicle,name)
    if not hinge then
        return GetOffsetFromEntityInWorldCoords(vehicle,0.0,edge+(front and 0.04 or -0.05),front and 0.2 or 0.25)
    end

    -- Rotate the estimated lid in vehicle space so the point follows the lid on slopes too.
    local pivot=GetOffsetFromEntityGivenWorldCoords(vehicle,hinge.x,hinge.y,hinge.z)
    local direction=front and 1 or -1
    local span=direction*(edge-pivot.y)-(front and 0.12 or 0.06)
    local reach=math.max(0,math.min(span,front and 1.15 or 0.95))*(front and 0.72 or 0.85)
    local ratio=math.max(0,math.min(1,GetVehicleDoorAngleRatio(vehicle,front and 4 or 5)))
    local angle=ratio*(front and 0.95 or 1.15)
    local y=pivot.y+direction*(reach*math.cos(angle)+0.01)
    local z=pivot.z+reach*math.sin(angle)-(front and 0.10 or 0.04)*(1-ratio)
    return GetOffsetFromEntityInWorldCoords(vehicle,pivot.x,y,z)
end

function A.canOpenTrunk(vehicle,hit)
    if not DoesEntityExist(vehicle) or not NetworkGetEntityIsNetworked(vehicle)
        or GetVehicleDoorLockStatus(vehicle)>1 then return false end
    local pos=A.trunkPosition(vehicle)
    if not pos or (hit and #(hit-pos)>1.2) then return false end
    return #(GetEntityCoords(PlayerPedId())-pos)<=Config.TrunkDistance and A.available()
end

-- Use the fixed cargo opening once inside. The latch rises away from the player.
function A.nearOpenTrunk(net)
    if not NetworkDoesEntityExistWithNetworkId(net) then return false end
    local vehicle=NetToVeh(net)
    if vehicle==0 then return false end
    local bone=A.trunkBone(vehicle)
    if not bone then return false end
    local min,max=GetModelDimensions(GetEntityModel(vehicle))
    local edge=GetOffsetFromEntityInWorldCoords(vehicle,0.0,bone=='bonnet' and max.y or min.y,0.25)
    return #(GetEntityCoords(PlayerPedId())-edge)<=Config.TrunkDistance+0.25
end

function A.openTrunk(vehicle)
    if A.canOpenTrunk(vehicle) then inv:OpenVehicle(vehicle,'trunk') end
end

RegisterNetEvent('ewe-inventory:stashes',function(list)
    stashes=list
end)

local function cleanup(remove)
    local ok,err=pcall(remove)
    if not ok then print(('EWE inventory target cleanup failed: %s'):format(err)) end
end

local function clear(remove)
    if remove then
        if removeTrunk then cleanup(removeTrunk) end
        for _,binding in pairs(bindings) do cleanup(binding.remove) end
    end
    provider,removeTrunk,bindings=nil,nil,{}
end

local function selectProvider()
    for _,name in ipairs(Config.Interactions) do
        if A.adapters[name] and not failed[name] and GetResourceState(name)=='started' then return name end
    end
end

local function resolve(key,data,drop)
    if not data.net then return end
    if not NetworkDoesEntityExistWithNetworkId(data.net) then return end
    local entity=NetToEnt(data.net)
    if entity==0 or (drop and Entity(entity).state.eweDrop~=key) then return end
    return entity
end

local function bind(key,data,drop)
    local entity=resolve(key,data,drop)
    if data.net and not entity then return end
    local old=bindings[key]
    if old and old.entity==entity and old.label==data.label and old.distance==data.distance
        and old.pos==data.pos and old.net==data.net then return end
    if old then old.remove(); bindings[key]=nil end
    local function available()
        return A.available() and (not entity or resolve(key,data,drop)==entity)
    end
    local remove=A.adapters[provider].storage({
        id='ewe-inventory:storage:'..key,entity=entity,coords=data.pos,distance=data.distance or 2.5,
        label=drop and A.locale.near or A.locale.openStash:format(data.label),
        canInteract=available,
        open=function() if available() then inv:OpenInventory(key) end end,
    })
    bindings[key]={remove=remove,entity=entity,pos=data.pos,net=data.net,label=data.label,distance=data.distance}
end

-- Reconcile streamed entities alongside the existing drop placement pass.
local function sync(drops)
    local selected=selectProvider()
    if selected~=provider then
        if provider then clear(GetResourceState(provider)=='started') end
        if selected then
            provider=selected
            removeTrunk=A.adapters[selected].trunk()
        end
    end
    if not provider then return end
    for key,binding in pairs(bindings) do
        local data=drops[key] or stashes[key]
        if not data or (data.net and not resolve(key,data,drops[key])) then
            binding.remove()
            bindings[key]=nil
        end
    end
    for key,data in pairs(stashes) do bind(key,data,false) end
    for key,data in pairs(drops) do bind(key,data,true) end
end

-- A provider can report started even if its exports failed to load.
function A.sync(drops)
    local ok,err=pcall(sync,drops)
    if not ok and provider then
        print(('EWE inventory disabled %s until it restarts: %s'):format(provider,err))
        failed[provider]=true
        clear(true)
    end
end

AddEventHandler('onClientResourceStop',function(name)
    failed[name]=nil
    if name==provider then clear(false)
    elseif name==GetCurrentResourceName() and provider then clear(GetResourceState(provider)=='started') end
end)
