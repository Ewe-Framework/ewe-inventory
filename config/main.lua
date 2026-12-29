-- DO NOT REMOVE
Config = Config or {}

-- Resource Settings
Config.Language = 'en-NZ' -- Matches a file in locales. The accent colour comes from ewe-ui.

-- Default Key Bindings
-- Players can change existing bindings in Settings > Key Bindings > FiveM.
Config.Key      = 'TAB' -- Open inventory or access the glovebox while seated
Config.Main     = '1'   -- Draw or holster the main weapon
Config.Secondary = '2'  -- Draw or holster the secondary weapon

-- World interactions (trunks, ground drops and stashes)
-- The first running resource in this list handles all world interactions.
-- Keep just one entry to require that provider, or use {} for your own exports-only setup.
-- Configure the interaction key in the provider. Inventory has no nearby key binding.
Config.Interactions = {
    'ox_target',
    'gem_interaction',
}

-- Player Storage
-- Width is the number of columns. Height is the number of rows.
-- New inventories use these dimensions. Saved inventories keep their existing size.
Config.Pockets = {
    Width  = 4,
    Height = 2, -- 4 × 2 gives each character eight pocket slots
}

-- Set a limit in grams, e.g. 25000 for 25 kg, or false for grid space only.
-- Includes worn equipment and container contents. Items without Weight count as zero.
Config.MaxWeight = false

-- Starter Items
-- Granted once when a character's inventory is first created. Items must fit in pockets.
-- Remove the leading -- from an example to enable it. Use item IDs from the item files.
Config.Starter = {
    -- {Item = 'apple', Quantity = 2},
    -- {Item = 'cellphone', Quantity = 1, Metadata = {battery = 100}},
}

-- Trading and Ground Drops
Config.GiveDistance = 3.0 -- Maximum distance between players in metres
Config.DropMinutes  = 30  -- Minutes before dropped items disappear
Config.DropModel    = 'prop_cs_cardbox_01' -- GTA object model for dropped items

-- Administration
Config.Audit = true -- Record inventory transactions in ewe_inventory_logs
