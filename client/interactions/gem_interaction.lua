local A=InventoryInteractions
local gem=exports.gem_interaction

A.adapters.gem_interaction={
    trunk=function()
        local id=gem:AddVehicleBone({'boot','bonnet'},{
            id='ewe-inventory:trunk',label=A.locale.openTrunk,interactDist=Config.TrunkDistance,
            -- Break ties with GEM's built-in door action at the same latch.
            priority=0.01,
            canAttach=function(vehicle,name) return name==A.trunkBone(vehicle) end,
            getPos=A.trunkPosition,
            canInteract=function(ctx) return A.canOpenTrunk(ctx.entity) end,
            onSelect=function(ctx) A.openTrunk(ctx.entity) end,
        })
        return function() gem:Remove(id) end
    end,
    storage=function(entry)
        local options={
            id=entry.id,label=entry.label,coords=entry.coords,interactDist=entry.distance,
            viewDist=math.max(4.6,entry.distance+1),canInteract=entry.canInteract,onSelect=entry.open,
        }
        local id
        if entry.entity then id=gem:AddEntity(entry.entity,options)
        else id=gem:AddPoint(options) end
        return function() gem:Remove(id) end
    end,
}
