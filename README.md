# EWE Inventory

This optional inventory provider uses ewe-core, ewe-ui, OneSync and oxmysql. Start the updated core and UI before ewe-inventory. The codex profile already ensures the [ewe] folder. Use a scheduled full profile restart for the first deployment because core, character selection, admin and UI scripts also changed. Check for `EWE inventory ready` in the console. There is no web build step.

On startup, sql/schema.sql creates ewe_inventories and ewe_inventory_logs if absent. Each persistent root has a single JSON document containing placements, equipment and the complete tree of nested items. A transfer writes both roots and the optional audit entry in one transaction. The server locks affected roots and only replaces live state after commit. Pure rearrangements inside one grid are coalesced for two seconds. Disconnect flushes pending layouts and resource stop attempts a best-effort write. A hard crash can lose recent layout changes, shots not reported yet or armour damage since the last sample. Use one running inventory server per database. Do not edit live rows behind the cache. Back up the database before changing stored grid dimensions or item definitions.

## Play

Inventory uses ewe-ui for the right-click menu, input forms, confirmations and full item inspection. The grid, drag preview and hover tooltip render in the inventory window. Escape dismisses the shared UI first. If inventory contents change while a form is open, review the new contents and repeat the action.

- TAB opens pockets and equipment, plus the glovebox when seated in a supported vehicle. Use the configured interaction resource for ground boxes, stashes and vehicle storage at the correct end of the vehicle.
- Drag an item, press R to rotate and release to place. Shift-click transfers between visible roots or between pockets and the backpack. Ctrl-drag splits. Right-click for actions, including give by nearby server ID and drop. Double-click equipment to equip or remove. Open a phone or weapon to expose its attachment slots.
- 1 and 2 draw or holster weapons. With a firearm drawn, R tops up the magazine from matching ammunition in pockets. Spare rounds stay in pockets. Empty weapons stay selected until you reload, holster or switch weapons.
- The equipped vest determines armour. Removing it sets protection to zero and leaves the remaining points on the vest. Reconnecting still revives a dead player. Inventory does not record a death flag.
- With ManageInventory, select F10 â†’ Online players â†’ yourself or another loaded player â†’ Manage inventory. Owners have access by default. Set ManageInventory in ewe-core/config/roles.lua for a whole role or use an account override. Add items by definition name and quantity. Right-click to remove a quantity. Removing a container also removes its contents. Managing equal or higher ranks also requires Config.HierarchyPermissions.ManageInventory in ewe-core.
- No starter items or additional staff grants are enabled by default. Try small_backpack, cellphone, sim_card, apple, pistol, ammo_9mm, rifle and ammo_rifle. Equip the backpack before filling it. A rifle takes all eight pocket cells and can also be equipped directly from a larger store.

Hats and glasses stay on during combat. The inventory restores missing equipped props after vehicle or appearance changes. Unequip them through the inventory to remove them.

The server creates a shared box just in front of the player for each drop. The box is removed when emptied, when it expires or when the resource stops. Set `Config.DropModel` and `Config.DropMinutes` in config/main.lua to change the model and lifetime. Restarting the inventory clears active drops.

## Configuration

| File | Settings |
| --- | --- |
| [main.lua](config/main.lua) | Keys, pockets, starter items, weight limit, drops, trading distance and logging |
| [equipment.lua](config/equipment.lua) | Slot order, display labels and character appearance fields |
| [items.lua](config/items.lua) | General items, consumables, phones and SIM cards |
| [wearables.lua](config/wearables.lua) | Accessories, armour, backpacks and storage sizes |
| [weapons.lua](config/weapons.lua) | Weapons, holster offsets, attachments and ammunition |
| [vehicles.lua](config/vehicles.lua) | Glovebox and trunk sizes, model overrides and restrictions |

For starter items, uncomment the examples in `Config.Starter` in main.lua. New inventories receive these items once. Ensure they fit in the pocket grid. Register any custom starter definitions before characters load. Weight limits are disabled by default.

Wearable IDs and offsets are examples for freemode characters. Verify them on both models with your clothing packs. Existing base clothing remains underlying appearance. While a provider is active its equipment fields are hidden during creation. A vest is required for inventory-managed armour. No equipment is granted from saved cosmetic clothing or an old armour value.

Vehicle models map to named profiles or a table in Models. Otherwise the server uses vehicle type. Optional profile fields are front, seats (an array of accepted glovebox seat indices), gloveboxAccepts and trunkAccepts (item name arrays). Temporary vehicles have session storage. Temporary inventories, ground drops and unregistered vehicle contents expire on resource stop. The default drop lifetime is 30 minutes.

## Server integration

Resolve the provider through core in resources that support replacement. A replacement calls `exports['ewe-core']:RegisterInventoryProvider(fields)` with a map of appearance keys to true and implements the exports its consumers use. Core releases the provider on stop. Only one provider can be registered. Remove ewe-inventory from the startup group to use another implementation.

```lua
local function inventory()
    local name=exports['ewe-core']:GetInventoryProvider()
    return name and exports[name]
end

local function register()
    local inv=inventory()
    if not inv then return end
    inv:RegisterItem('toolbox',{
        Label='Toolbox',Width=2,Height=2,Weight=850,
        Container={Width=4,Height=2,Accepts={'paperclip'}},
        Image='https://cfx-nui-my-tools/web/toolbox.webp'
    })
    inv:RegisterItemAction('toolbox','Inspect tools',function(src,item,parentId)
        print(item.id, parentId)
    end)
end
AddEventHandler('ewe-inventory:ready',register)
AddEventHandler('onResourceStart',function(name)
    if name==GetCurrentResourceName() then register() end
end)
```

Register definitions on both resource startup and inventory ready. The owning resource can register again after restarting. Missing definitions leave saved items in place. Use stable item names and avoid redefining built-ins. An item may specify Label, Description, Image, Width, Height, Rotatable, Stackable, MaxStack, Weight, Defaults, Serial, Public, Equipment, Appearance, Container and Slots. Public is a list of metadata keys displayed to viewers. Standard visible fields are durability, armour, ammunition, expires (Unix seconds) and serial. Keep sensitive data in server storage. Different metadata prevents stack merging. Attachments and equipment are unique. Nested backpacks and circular transfers are rejected.

```lua
-- Example phone resource. The inventory already defines cellphone and sim_card.
local function openPhone(src)
    local inv=inventory()
    if not inv then return end
    local phones=inv:FindItems(src,'cellphone',nil,'pockets')
    local phone=phones and phones[1]
    if not phone then return end
    local sim=inv:GetContainer(src,phone.id)
    for _,v in ipairs(sim and sim.items or {}) do
        if v.slot=='sim' and v.name=='sim_card' then
            -- Resolve contacts server-side using v.id or v.meta.contactsId.
            TriggerClientEvent('my-phone:open',src,phone.id,v.meta.number)
            return
        end
    end
end
-- Call from the resource's own keybind request. Always use the event source.
-- Also register during the registration function above.
-- inv:RegisterUsableItem('cellphone',openPhone)
```

For a named attachment slot use `Slots={sim={Label='SIM card',Accepts={'sim_card'}}}`. Insert an existing card with `inv:MoveItem(src,src,card.id,{container=phone.id,slot='sim'})`. Container IDs equal their owning item IDs. Moving the item preserves its children and metadata.

### Storage and targets

Start your interaction resource in server.cfg. Inventory selects the first running provider in
`Config.Interactions` (config/main.lua). The default order is `ox_target`, then `gem_interaction`.
For ox_target, start its required ox_lib dependency first. For GEM, the interaction key and door
controls belong to GEM. Inventory adds a separate action to access storage.
The interaction follows `handle_boot` when present. Otherwise it estimates the moving
lid edge from the boot or bonnet hinge and opening angle. Models without either
bone use the centre of the corresponding end. Inventory takes priority when GEM's
built-in door action shares the same point.
Starting, stopping or restarting providers refreshes targets automatically.
With no provider, inventory keeps its exports and TAB functionality, with no nearby key prompt.

Registered coordinate and network entity stashes automatically get nearby interactions.
The server shares their IDs and labels with nearby players in the same routing bucket.
Access is checked on the server when opening and using storage. Set `Interaction=false`
for private locations or if your resource supplies its own target. Access-only stashes
without a physical location always need a custom interaction.

```lua
local inv=exports['ewe-inventory']
inv:RegisterStash({
    Id='evidence_01',Label='Evidence locker',Width=10,Height=12,
    Coords=vector3(452.1,-980.2,30.6),Distance=2.0,Bucket=0,
    Access=function(src,key)
        local c=exports['ewe-core']:GetCharacter(src)
        return c and c.job=='police'
    end
})
-- For a networked object use Entity=serverEntity instead of Coords.
-- For a personal locker use a unique Id per character and validate ownership in Access.
-- A client target can then call exports['ewe-inventory']:OpenInventory('evidence_01').
```

To support another provider, add a Lua file under `client/interactions/` and include its
resource name in `Config.Interactions`. The manifest loads these files automatically.
Define `InventoryInteractions.adapters[resourceName]` with two functions, each returning
a cleanup function. Follow the existing adapters for callback signatures.

- `trunk()` registers the vehicle action using `canOpenTrunk(vehicle)` and `openTrunk(vehicle)` on `InventoryInteractions`.
- `storage(entry)` registers a local entity handle or coordinate point. Use `entry.entity` first, then `entry.coords`. Pass through `id`, `label`, `distance`, `canInteract` and `open`. Release provider NUI focus before opening.

Access callbacks must return true and should perform quick permission checks without calling back into the locked inventory. Coordinate stashes default to bucket zero. Entity storage tracks its entity and routing bucket. Register it again when the object is recreated. Stash IDs use letters, digits, underscores and hyphens. Keep registration trusted and server-side. Use Persistent=false for temporary storage. CreateInventory takes the same definition without requiring a location and is for server-only storage.

```lua
-- Vehicle ownership resource, immediately after spawning a server vehicle
local inv=exports['ewe-inventory']
inv:RegisterVehicle(vehicle,vin) -- optional third argument Access(src,key)
local trunk=inv:GetVehicleInventory(vehicle,'trunk')
local ok,reason=inv:AddItem(trunk,'apple',2)
-- Client target with a local handle
-- exports['ewe-inventory']:OpenVehicle(vehicle,'trunk')
```

After the server approves trunk access, inventory uses the ewe-core door exports
to open the boot (door 5) or the bonnet (door 4 for `front = true`). The lid
closes when the last viewer closes storage, switches inventories, loses access
or disconnects. Both providers use `Config.TrunkDistance` in config/vehicles.lua
(1.5 metres). Walk-away checks allow an extra 25 cm at the fixed cargo opening
so lifting the lid does not close the inventory. Gloveboxes leave the doors alone. Target adapters only need to
request the inventory. They should leave lid control to the server.

Register a permanent VIN before allowing storage access. Only one live vehicle may use a VIN. A non-empty temporary store blocks conversion. A plate or network ID is never used as the persistent identity. Re-register live vehicles on inventory restart.

### Item search scopes

Pass a scope as the last argument to `HasItem`, `GetItemCount` or `FindItems`. Use `nil` for an unused metadata filter.

| Scope | Items searched |
| --- | --- |
| Omitted | Direct contents of the inventory, including equipment for characters |
| `pockets` | Pocket grid only |
| `equipment` | Equipped items, including the backpack itself |
| `backpack` | Direct contents of the equipped backpack |
| `carried` | Pockets, equipment and the direct contents of the equipped backpack |
| `all` | Every item inside the specified inventory, including nested containers and attachment slots |
| Container item ID | Direct contents of that particular item |

The four character scopes require a character inventory. Without an equipped bag, `backpack` returns no matches and `carried` still includes pockets and equipment. Use `all` on a trunk, glovebox or stash to include its nested items. It searches one inventory at a time.

```lua
local inv = exports['ewe-inventory']
local hasPhone = inv:HasItem(src, 'cellphone', 1, nil, 'pockets')
local apples = inv:GetItemCount(src, 'apple', nil, 'carried')
local sims = inv:FindItems(src, 'sim_card', {provider = 'EWE Mobile'}, 'all')
local trunk = inv:GetVehicleInventory(vehicle, 'trunk')
local hasLaptop = inv:HasItem(trunk, 'laptop', 1, nil, 'all')
```

Quantities add up across matching stacks. Successful searches with no matches return false, zero or an empty list respectively. A failed read returns nil and an error code. For changes such as removing an item from a backpack, pass its actual container ID.

### Export reference

Use colon syntax on the server export object. A root is a numeric online server ID, a registered storage key, a vehicle inventory key or an existing char:<characterId> key. A container argument selects a nested item ID. Character root searches include equipment. Use 'pockets' for pocket-only searches. Mutations return true on success or false and an error code on failure. Reads return detached snapshots. Check the result of a mutation even when CanCarryItem succeeded.

| Call | Purpose |
| --- | --- |
| IsReady(src?) | Check provider or character readiness |
| RegisterItem(name, definition), RegisterItems(map) | Register definitions |
| RegisterUsableItem(name, fn), RegisterItemAction(name, label, fn) | Handle use or a custom context action with fn(src, item, parentId) |
| RegisterStash(def), CreateInventory(def) | Register a location or server-only storage |
| RegisterVehicle(entity, vin, access?), GetVehicleInventory(entity, part) | Identify a vehicle and resolve glovebox or trunk |
| OpenInventory(src, key?) | Open a validated inventory |
| GetInventory(root), GetContainer(root, itemId) | Read the entire tree or a child grid |
| GetItemById(root, itemId), GetEquippedItem(root, slot) | Read a specific item |
| FindItems(root, name, meta?, scope?), GetItemCount(root, name, meta?, scope?) | Find instances or count units in the selected scope |
| HasItem(root, name, qty?, meta?, scope?) | Test availability in the selected scope |
| CanCarryItem, AddItem, RemoveItem | Each takes (root, name, qty?, meta?, container?) |
| MoveItem(from, to, itemId, placement?) | Move using one-based x, y, r (boolean), qty, container, slot or swap. Omit coordinates for automatic placement |
| EquipItem(root, itemId, slot), UnequipItem(root, slot) | Change equipment |
| GetMetadata(root, itemId), SetMetadata(root, itemId, patch) | Read or merge metadata |
| SaveInventory(root), ClearInventory(root, container?) | Flush or explicitly remove contents |

Listen for ewe-inventory:loaded(src, characterId) after character load and ewe-inventory:consumed(src, name) when built-in consumables are used. Custom callbacks run after inventory locks are released. Revalidate ownership before granting any delayed effects. Server exports are trusted. Never forward arbitrary client input directly to them.

## Verification

For live verification, use two clients and a test database. Test simultaneous access to one stash, moving a full bag, switching characters, armour damage, ammo consumption, remote holster visibility, changing plates and respawning a registered vehicle with the same VIN. Confirm the database audit and reconnect results. Ammo expenditure relies on client reports bounded by the server's saved amount. This does not replace server anti-cheat.
