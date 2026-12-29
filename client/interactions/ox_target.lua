local A=InventoryInteractions
local target=exports.ox_target

A.adapters.ox_target={
    trunk=function()
        local name='ewe-inventory:trunk'
        target:addGlobalVehicle({{
            name=name,label=A.locale.openTrunk,icon='fa-solid fa-box-open',distance=Config.TrunkDistance,
            canInteract=function(vehicle,_,hit) return A.canOpenTrunk(vehicle,hit) end,
            onSelect=function(data) A.openTrunk(data.entity) end,
        }})
        return function() target:removeGlobalVehicle(name) end
    end,
    storage=function(entry)
        local options={{
            name=entry.id,label=entry.label,icon='fa-solid fa-box',distance=entry.distance,
            canInteract=entry.canInteract,onSelect=entry.open,
        }}
        if entry.entity then
            target:addLocalEntity(entry.entity,options)
            return function() target:removeLocalEntity(entry.entity,entry.id) end
        end
        local zone=target:addSphereZone({
            coords=entry.coords,radius=math.min(0.7,entry.distance),options=options,
        })
        return function() target:removeZone(zone,true) end
    end,
}
