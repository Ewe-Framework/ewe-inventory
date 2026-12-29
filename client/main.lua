local C=Config
local slots={}
for i,slot in ipairs(C.Equipment) do slots[i]={slot.Slot,slot.Label} end
local T=InventoryLocales[C.Language] or InventoryLocales['en-NZ']
local ui=exports['ewe-ui']
local active,drops=false,{}
InventoryInteractions={adapters={},locale=T}
function InventoryInteractions.available()
    return not active and not IsPedInAnyVehicle(PlayerPedId(),false) and exports['ewe-core']:IsReady()
end
local pending,trunkNet
local function close()
    if not active then return end
    active,trunkNet=false,nil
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
    if part=='trunk' and not active and not InventoryInteractions.canOpenTrunk(vehicle) then return end
    if DoesEntityExist(vehicle) and NetworkGetEntityIsNetworked(vehicle) then open({net=VehToNet(vehicle),part=part}) end
end)
RegisterNetEvent('ewe-inventory:view',function(personal,external,admin,vehicleNet)
    if not active and IsNuiFocused() then return TriggerServerEvent('ewe-inventory:close') end
    active,trunkNet=true,vehicleNet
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
        local profile=InventoryInteractions.profile(vehicle)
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
CreateThread(function()
    while true do
        for key,drop in pairs(drops) do groundBox(key,drop) end
        if trunkNet and not InventoryInteractions.nearOpenTrunk(trunkNet) then close() end
        InventoryInteractions.sync(drops)
        Wait(350)
    end
end)

CreateThread(function()
    while true do
        if active then DisableControlAction(0,200,true) end
        Wait(active and 0 or 400)
    end
end)
AddEventHandler('onClientResourceStop',function(name)
    if name==GetCurrentResourceName() or name=='ewe-ui' then close() end
end)
