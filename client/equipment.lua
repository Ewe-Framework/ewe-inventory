local C=Config
local gear,look,ped,hand,reported,armour
local props={}
local protectedPed
local function protectHeadwear(target)
    if protectedPed and protectedPed~=target and DoesEntityExist(protectedPed) then
        SetPedCanLosePropsOnDamage(protectedPed,true,0)
    end
    protectedPed=target
    if target then SetPedCanLosePropsOnDamage(target,false,0) end
end
local function restoreProp(target,key,index)
    local style=look[key]
    if not style or style<0 then return end
    local texture=look[key..'Texture'] or 0
    if GetPedPropIndex(target,index)==style and GetPedPropTextureIndex(target,index)==texture then return end
    if style<GetNumberOfPedPropDrawableVariations(target,index)
        and texture<GetNumberOfPedPropTextureVariations(target,index,style) then
        SetPedPropIndex(target,index,style,texture,true)
    end
end
local function dress()
    local c=exports['ewe-core']:GetCharacter()
    if not c or not gear then return end
    local nextLook={}
    for k,v in pairs(c.appearance) do nextLook[k]=v end
    local sex=nextLook.model=='female' and 'Female' or 'Male'
    for _,slot in ipairs(C.Equipment) do
        local v=gear[slot.Slot]
        local part=v and v.look and v.look[sex]
        if part and slot.Field then
            nextLook[slot.Field]=part.Drawable
            nextLook[slot.Field..'Texture']=part.Texture or 0
        end
    end
    exports['ewe-core']:ApplyAppearance(PlayerPedId(),nextLook,look or c.appearance)
    look=nextLook
    protectHeadwear(PlayerPedId())
end
AddEventHandler('ewe:appearance:applied',function(a) look=a dress() end)
AddEventHandler('ewe:player:healed',dress)
AddEventHandler('ewe:player:ready',function(c)
    look=c.appearance
    dress()
end)
local function animation(draw)
    CreateThread(function()
        local dict='reaction@intimidation@1h'
        RequestAnimDict(dict)
        for i=1,50 do
            if HasAnimDictLoaded(dict) then
                TaskPlayAnim(PlayerPedId(),dict,draw and 'intro' or 'outro',4.0,-4.0,650,48,0.0,false,false,false)
                RemoveAnimDict(dict)
                return
            end
            Wait(10)
        end
    end)
end
local function unarm()
    if hand then RemoveWeaponFromPed(PlayerPedId(),hand.hash) end
    hand,reported=nil,nil
end
local function report()
    if not hand or not HasPedGotWeapon(PlayerPedId(),hand.hash,false) then return end
    local count=GetAmmoInPedWeapon(PlayerPedId(),hand.hash)
    if count<reported then
        reported=count
        TriggerServerEvent('ewe-inventory:ammo',hand.id,count)
    end
end
RegisterNetEvent('ewe-inventory:equipment',function(list,slot,protection)
    if source~=65535 then return end
    gear,ped=list,PlayerPedId()
    dress()
    if protection~=nil then armour=protection SetPedArmour(ped,armour) end
    local weapon=slot and list[slot]
    if hand and (not weapon or hand.id~=weapon.id) then
        unarm()
        if not weapon then animation(false) end
    end
    if not weapon then return end
    local hash=joaat(weapon.weapon)
    if not hand then
        animation(true)
        GiveWeaponToPed(ped,hash,0,false,true)
        SetCurrentPedWeapon(ped,hash,true)
        hand={id=weapon.id,hash=hash,components={}}
    end
    for _,v in ipairs(hand.components) do RemoveWeaponComponentFromPed(ped,hash,joaat(v)) end
    hand.components=weapon.components
    for _,v in ipairs(hand.components) do GiveWeaponComponentToPed(ped,hash,joaat(v)) end
    SetPedWeaponTintIndex(ped,hash,weapon.tint or 0)
    if not reported or weapon.ammo~=hand.serverAmmo then
        if not reported or weapon.ammo>hand.serverAmmo or weapon.ammo<reported then
            SetPedAmmo(ped,hash,weapon.ammo)
            SetAmmoInClip(ped,hash,weapon.ammo)
            reported=weapon.ammo
        end
        hand.serverAmmo=weapon.ammo
    end
end)
for i,slot in ipairs({'main','secondary'}) do
    local cmd='ewe_weapon_'..slot
    RegisterCommand(cmd,function()
        if not gear or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
        report()
        TriggerServerEvent('ewe-inventory:weapon',slot)
    end,false)
    RegisterKeyMapping(cmd,'EWE • '..slot..' weapon','keyboard',i==1 and C.Main or C.Secondary)
end
CreateThread(function()
    local nextSample=0
    while true do
        if gear then
            DisableControlAction(0,37,true)
            for n=157,165 do DisableControlAction(0,n,true) end
            if hand then
                DisableControlAction(0,45,true)
                if IsDisabledControlJustPressed(0,45) and not IsNuiFocused() then
                    report()
                    TriggerServerEvent('ewe-inventory:reload')
                end
                if GetGameTimer()>nextSample then report() nextSample=GetGameTimer()+150 end
            end
            Wait(0)
        else Wait(300) end
    end
end)
local function clear(id)
    local p=props[id]
    if p and DoesEntityExist(p.obj) then DeleteEntity(p.obj) end
    props[id]=nil
end
-- Each streaming client creates a local visual replica. No networked weapon pickups.
CreateThread(function()
    while true do
        Wait(450)
        if ped and ped~=PlayerPedId() then
            ped,look=PlayerPedId(),nil
            dress()
            if armour then SetPedArmour(ped,armour) end
        end
        -- Vehicle entry and scripted outfit changes can also clear props.
        if protectedPed and look and protectedPed==PlayerPedId() then
            restoreProp(protectedPed,'hat',0)
            restoreProp(protectedPed,'glasses',1)
        end
        local keep={}
        for _,player in ipairs(GetActivePlayers()) do
            local id=GetPlayerServerId(player)
            local v=Player(id).state.eweHolster
            local target=GetPlayerPed(player)
            if type(v)=='table' and type(v.weapon)=='string' and DoesEntityExist(target) and not IsPedInAnyVehicle(target,false) then
                local model=GetWeapontypeModel(joaat(v.weapon))
                local prev=props[id]
                if prev and (prev.ped~=target or prev.model~=model or prev.bag~=v.bag or not DoesEntityExist(prev.obj)) then clear(id) end
                if not props[id] and IsModelValid(model) then
                    RequestModel(model)
                    if HasModelLoaded(model) then
                        local p=GetEntityCoords(target)
                        local obj=CreateObjectNoOffset(model,p.x,p.y,p.z,false,false,false)
                        local b={0.13,-0.18,0.01,0.0,155.0,0.0}
                        if type(v.back)=='table' then
                            for i=1,6 do
                                local n=v.back[i]
                                if type(n)=='number' and math.abs(n)<=(i<=3 and 1 or 360) then b[i]=n end
                            end
                        end
                        SetEntityCollision(obj,false,false)
                        AttachEntityToEntity(obj,target,GetPedBoneIndex(target,24818),b[1],b[2]-(v.bag and 0.13 or 0),b[3],b[4],b[5],b[6],false,false,false,false,2,true)
                        props[id]={obj=obj,ped=target,model=model,bag=v.bag}
                        SetModelAsNoLongerNeeded(model)
                    end
                end
                keep[id]=true
            end
        end
        for id in pairs(props) do if not keep[id] then clear(id) end end
    end
end)
AddEventHandler('onResourceStop',function(name)
    if name~=GetCurrentResourceName() then return end
    report()
    unarm()
    for id in pairs(props) do clear(id) end
    gear={}
    dress()
    protectHeadwear(nil)
end)
