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
    if not hand then return end
    local player=PlayerPedId()
    SetCurrentPedWeapon(player,joaat('WEAPON_UNARMED'),true)
    RemoveWeaponFromPed(player,hand.hash)
    SetWeaponsNoAutoswap(false)
    SetWeaponsNoAutoreload(false)
    hand,reported=nil,nil
end
-- Spare rounds are inventory items. GTA's total must equal the one loaded clip.
local function loadClip(player,hash,count)
    SetPedAmmo(player,hash,count)
    local ok,clip=GetAmmoInClip(player,hash)
    if not ok or clip~=count then SetAmmoInClip(player,hash,count) end
    if GetAmmoInPedWeapon(player,hash)~=count then SetPedAmmo(player,hash,count) end
    reported=count
end
local function rounds()
    local player=PlayerPedId()
    if not hand or not HasPedGotWeapon(player,hand.hash,false) then return end
    local ok,clip=GetAmmoInClip(player,hand.hash)
    local total=GetAmmoInPedWeapon(player,hand.hash)
    if not ok and total~=0 then return end
    local count=math.min(reported,ok and clip or 0)
    if total>count then SetPedAmmo(player,hand.hash,count) end
    return count
end
local function report()
    if hand and hand.reload then return end
    local count=rounds()
    if count and count<reported then
        reported=count
        TriggerServerEvent('ewe-inventory:ammo',hand.id,count,hand.magazine)
    end
end
local function startReload(player,count)
    local current=rounds()
    if not current or current>=count or IsEntityDead(player) then
        return loadClip(player,hand.hash,count)
    end
    -- Only the rounds just paid for enter GTA's reserve during the animation.
    hand.reload={player=player,count=count,start=GetGameTimer()}
    AddAmmoToPed(player,hand.hash,count-current)
    TaskReloadWeapon(player,true)
end
local function updateReload(player,now)
    local reload=hand.reload
    if player~=reload.player or not HasPedGotWeapon(player,hand.hash,false) then
        hand.reload=nil
        return
    end
    local elapsed=now-reload.start
    if elapsed<5000 and not IsEntityDead(player) then
        if IsPedReloading(player) then
            reload.started=true
            return
        end
        -- Allow the task to start on a later frame, including after a draw.
        if not reload.started and elapsed<800 then
            if elapsed>=300 and not reload.retried then
                reload.retried=true
                MakePedReload(player)
            end
            return
        end
    end
    -- A blocked or interrupted task must not lose the committed magazine.
    hand.reload=nil
    loadClip(player,hand.hash,reload.count)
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
        SetWeaponsNoAutoswap(true)
        SetWeaponsNoAutoreload(true)
        GiveWeaponToPed(ped,hash,0,false,true)
        SetCurrentPedWeapon(ped,hash,true)
        hand={id=weapon.id,hash=hash,components={}}
    end
    for _,v in ipairs(hand.components) do RemoveWeaponComponentFromPed(ped,hash,joaat(v)) end
    hand.components=weapon.components
    for _,v in ipairs(hand.components) do GiveWeaponComponentToPed(ped,hash,joaat(v)) end
    SetPedWeaponTintIndex(ped,hash,weapon.tint or 0)
    if hand.magazine~=weapon.magazine then
        local drawn=hand.magazine~=nil
        hand.magazine=weapon.magazine
        hand.reloadUntil,hand.reload=nil,nil
        if GetSelectedPedWeapon(ped)~=hash then SetCurrentPedWeapon(ped,hash,true) end
        if drawn then startReload(ped,weapon.ammo)
        else loadClip(ped,hash,weapon.ammo) end
    elseif weapon.ammo~=hand.serverAmmo and (weapon.ammo>hand.serverAmmo or weapon.ammo<reported) then
        hand.reload=nil
        loadClip(ped,hash,weapon.ammo)
    end
    hand.serverAmmo=weapon.ammo
end)
RegisterNetEvent('ewe-inventory:error',function()
    if source==65535 and hand then hand.reloadUntil=nil end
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
-- Keep GTA's weapon selector separate from EWE's command bindings and ammo loop.
-- Only block weapon inputs, leaving NUI scrolling and camera controls available.
CreateThread(function()
    while true do
        if gear then
            for n=14,17 do DisableControlAction(0,n,true) end
            DisableControlAction(0,37,true)
            for n=157,165 do DisableControlAction(0,n,true) end
            DisableControlAction(0,261,true)
            DisableControlAction(0,262,true)
            HideHudComponentThisFrame(19) -- Weapon wheel
            HideHudComponentThisFrame(20) -- Weapon stats
            HudWeaponWheelIgnoreSelection()
        end
        Wait(0)
    end
end)
CreateThread(function()
    local nextSample,nextReload=0,0
    while true do
        if gear then
            if hand then
                local player=PlayerPedId()
                local now=GetGameTimer()
                -- R also maps to light melee and the alternate melee control.
                DisableControlAction(0,45,true)
                DisableControlAction(0,140,true)
                DisableControlAction(0,263,true)
                if not IsEntityDead(player) and not IsPedInAnyVehicle(player,false)
                    and GetSelectedPedWeapon(player)~=hand.hash and IsPedArmed(player,4) then
                    DisablePlayerFiring(PlayerId(),true)
                    SetCurrentPedWeapon(player,hand.hash,true)
                end
                if hand.reloadUntil and now>=hand.reloadUntil then hand.reloadUntil=nil end
                if not hand.reload and not hand.reloadUntil and now>=nextReload and IsDisabledControlJustPressed(0,45)
                    and not IsNuiFocused() and not IsEntityDead(player) then
                    local count=rounds()
                    if count then
                        nextReload=now+500
                        hand.reloadUntil=now+1500
                        TriggerServerEvent('ewe-inventory:reload',hand.id,count,hand.magazine)
                    end
                end
                if hand.reload or hand.reloadUntil then
                    DisablePlayerFiring(PlayerId(),true)
                    if hand.reload then updateReload(player,now) end
                elseif now>nextSample then
                    report()
                    nextSample=now+150
                end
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
