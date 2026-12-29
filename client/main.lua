local C=Config
local slots={}
for i,slot in ipairs(C.Equipment) do slots[i]={slot.Slot,slot.Label} end
local T=InventoryLocales[C.Language] or InventoryLocales['en-NZ']
local ui=exports['ewe-ui']
local active,drops=false,{}
local pending
local function close()
    if not active then return end
    active=false
    if pending then
        pending=nil
        if GetResourceState('ewe-ui')=='started' then ui:CloseUI() end
    end
    SetNuiFocus(false,false)
    SendNUIMessage({type='close'})
    TriggerServerEvent('ewe-inventory:close')
end
local function open(data)
    if active then return close() end
    if IsNuiFocused() or not exports['ewe-core']:IsReady() then return end
    TriggerServerEvent('ewe-inventory:open',data or {})
end
exports('OpenInventory',function(key) open({key=key}) end)
exports('OpenVehicle',function(vehicle,part)
    if DoesEntityExist(vehicle) and NetworkGetEntityIsNetworked(vehicle) then open({net=VehToNet(vehicle),part=part}) end
end)
RegisterNetEvent('ewe-inventory:view',function(personal,external,admin)
    if not active and IsNuiFocused() then return TriggerServerEvent('ewe-inventory:close') end
    active=true
    if not pending then SetNuiFocus(true,true) end
    local c=exports['ewe-core']:GetCharacter()
    SendNUIMessage({type='view',personal=personal,external=external,admin=admin,
        name=c and (c.identity.first..' '..c.identity.last),accent=ui:GetPrimaryColour(),
        slots=slots,t=T,key=C.Key})
end)
RegisterNetEvent('ewe-inventory:close',close)
RegisterNetEvent('ewe-inventory:error',function(code)
    ui:Notify({title=T.title,message=T[code] or T.INVALID,type='error'})
end)
RegisterNUICallback('close',function(_,cb) close() cb(true) end)
-- Hand off focus before opening a shared UI. A server close invalidates the
-- pending response, even if another inventory opens before the export returns.
RegisterNUICallback('shared',function(request,cb)
    if not active or pending or type(request.data)~='table' then return cb({value=false}) end
    local data=request.data
    if request.kind=='context' then
        data.labels={close=T.close}
    else
        data.confirm=data.confirm or T.confirm
        if data.cancel==nil then data.cancel=T.cancel end
    end
    pending=request
    SetNuiFocus(false,false)
    local ok,value=pcall(function()
        if request.kind=='context' then return ui:ContextMenu(data) end
        if request.kind=='input' then return ui:InputDialog(data) end
        if request.kind=='alert' then return ui:AlertDialog(data) end
        return false
    end)
    if pending~=request or not active then return cb({value=false}) end
    pending=nil
    SetNuiFocus(true,true)
    if not ok then
        print('Inventory UI failed: '..tostring(value))
        value=false
    end
    cb({value=value or false})
end)
RegisterNUICallback('error',function(d,cb)
    if active then ui:Notify({title=T.title,message=T[d.code] or T.INVALID,type='error'}) end
    cb(true)
end)
RegisterNUICallback('action',function(data,cb)
    if active then TriggerServerEvent('ewe-inventory:action',data) end
    cb(true)
end)
RegisterCommand('inventory',function()
    local vehicle=GetVehiclePedIsIn(PlayerPedId(),false)
    if vehicle~=0 and NetworkGetEntityIsNetworked(vehicle) and GetVehicleClass(vehicle)~=8 and GetVehicleClass(vehicle)~=13 then
        local profile=C.Vehicles[GetVehicleType(vehicle)]
        for name,model in pairs(C.Models) do
            if joaat(name)==GetEntityModel(vehicle) then profile=type(model)=='string' and C.Vehicles[model] or model end
        end
        if not profile or not profile.glovebox then return open() end
        return open({net=VehToNet(vehicle),part='glovebox'})
    end
    open()
end,false)
RegisterKeyMapping('inventory','EWE • Inventory','keyboard',C.Key)
local boxModel=joaat(C.DropModel)
RegisterNetEvent('ewe-inventory:drops',function(list)
    for key,drop in pairs(list) do
        local old=drops[key]
        if old and old.net==drop.net then drop.placed=old.placed end
    end
    drops=list
end)

-- Only the current network owner adjusts the server's object to the local terrain.
local function groundBox(key,drop)
    if not drop.net or not NetworkDoesEntityExistWithNetworkId(drop.net) then
        drop.placed=nil
        return
    end
    local obj=NetToObj(drop.net)
    if obj==0 or GetEntityModel(obj)~=boxModel or Entity(obj).state.eweDrop~=key then return end
    if not NetworkHasControlOfEntity(obj) then
        drop.placed=nil
    elseif drop.placed~=obj and HasCollisionLoadedAroundEntity(obj) then
        FreezeEntityPosition(obj,false)
        local placed=PlaceObjectOnGroundProperly(obj)
        FreezeEntityPosition(obj,true)
        if placed then drop.placed=obj end
    end
end
local nearest
RegisterCommand('ewe_storage',function()
    if nearest and not active then open(nearest) end
end,false)
RegisterKeyMapping('ewe_storage','EWE • Nearby storage','keyboard',C.Interact)
CreateThread(function()
    while true do
        local ped=PlayerPedId()
        local p=GetEntityCoords(ped)
        nearest=nil
        local canOpen=not active and not IsPedInAnyVehicle(ped,false) and not IsNuiFocused()
        local best=2.3
        for key,drop in pairs(drops) do
            groundBox(key,drop)
            local dist=#(p-drop.pos)
            if canOpen and dist<best then nearest,best={key=key},dist end
        end
        if canOpen then
            if not nearest then
                local v=GetClosestVehicle(p.x,p.y,p.z,5.0,0,71)
                if v~=0 and NetworkGetEntityIsNetworked(v) then
                    local model=GetEntityModel(v)
                    local front=false
                    for name,spec in pairs(C.Models) do
                        if joaat(name)==model and type(spec)=='table' then front=spec.front end
                    end
                    local lo,hi=GetModelDimensions(model)
                    local endPos=GetOffsetFromEntityInWorldCoords(v,0.0,front and hi.y or lo.y,0.0)
                    if #(endPos-p)<2.2 then nearest={net=VehToNet(v),part='trunk'} end
                end
            end
        end
        Wait(350)
    end
end)
CreateThread(function()
    while true do
        local sleep=400
        if active then
            sleep=0
            DisableControlAction(0,200,true)
        elseif nearest and not IsNuiFocused() then
            sleep=0
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName('['..C.Interact..'] '..T.near)
            EndTextCommandDisplayHelp(0,false,false,1)
        end
        Wait(sleep)
    end
end)
AddEventHandler('onClientResourceStop',function(name)
    if name==GetCurrentResourceName() or name=='ewe-ui' then close() end
end)
