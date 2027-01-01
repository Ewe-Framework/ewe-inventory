-- DO NOT REMOVE
Config = Config or {}

-- General Items
-- Copy a whole entry to add an item. Keep each ID unique across all item files.
-- The ID in brackets is used in exports and saved inventories. Label is shown to players.
-- Width and Height are grid cells. Items rotate by default. Use Rotatable = false to lock them.
-- For a stack, set Stackable = true and specify MaxStack. Weight is optional, in grams per item.
-- Image files go in web/images. Omit Image to use the built-in icon.
Config.Items = {
    -- Food and Drink
    -- Consume removes one item and sends the ewe-inventory:consumed event to other resources.
    ['apple'] = {
        Label = 'Apple',
        Image = 'apple.png',
        Description = 'A fresh apple.',
        Width = 1, Height = 1,
        Stackable = true, MaxStack = 10,
        Consume = true,
        -- Weight = 150,
    },
    ['water'] = {
        Label = 'Water bottle',
        Image = 'water.svg',
        Width = 1, Height = 2,
        Stackable = true, MaxStack = 5,
        Consume = true,
    },

    -- Everyday Items
    ['cash'] = {
        Label = 'Cash',
        Width = 1, Height = 1,
        Stackable = true, MaxStack = 1000000,
    },
    ['cash_usd'] = {
        Label = 'US Dollars',
        Width = 1, Height = 1,
        Stackable = true, MaxStack = 1000000,
    },
    ['paperclip'] = {
        Label = 'Paper clips',
        Width = 1, Height = 1,
        Stackable = true, MaxStack = 100,
    },
    ['laptop'] = {
        Label = 'Laptop',
        Image = 'laptop.png',
        Width = 2, Height = 2,
    },

    -- Phones and SIM Cards
    -- Defaults are assigned to new items. Public lists extra metadata visible to players.
    -- Each slot accepts only the listed item IDs.
    ['sim_card'] = {
        Label = 'SIM card',
        Image = 'sim_card.png',
        Width = 1, Height = 1,
        Public = {'number', 'provider'},
    },
    ['cellphone'] = {
        Label = 'Cellphone',
        Image = 'cellphone.png',
        Width = 1, Height = 2,
        Serial = true,
        Defaults = {battery = 100},
        Public = {'battery', 'serial'},
        Slots = {
            ['sim'] = {Label = 'SIM card', Accepts = {'sim_card'}},
        },
    },
}
