-- DO NOT REMOVE
Config = Config or {}

-- Clothing and Accessories
-- Equipment matches a slot in config/equipment.lua. Width and Height are the stored item size.
-- Drawable is the clothing style number. Texture selects its colour or pattern, starting at 0.
-- Check both freemode models when adding custom clothing.
Config.Wearables = {
    ['armour'] = {
        Label = 'Body armour',
        Equipment = 'armour',
        Width = 2, Height = 2,
        Defaults = {armour = 100}, -- Protection on a new vest, from 0 to 100
        Appearance = {
            Male   = {Drawable = 12, Texture = 0},
            Female = {Drawable = 12, Texture = 0},
        },
    },
    ['bracelet'] = {
        Label = 'Bracelet',
        Equipment = 'bracelet',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 1, Texture = 0},
            Female = {Drawable = 1, Texture = 0},
        },
    },
    ['earring'] = {
        Label = 'Earring',
        Equipment = 'earring',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 1, Texture = 0},
            Female = {Drawable = 1, Texture = 0},
        },
    },
    ['glasses'] = {
        Label = 'Sunglasses',
        Equipment = 'glasses',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 5, Texture = 0},
            Female = {Drawable = 5, Texture = 0},
        },
    },
    ['hat'] = {
        Label = 'Cap',
        Equipment = 'hat',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 10, Texture = 0},
            Female = {Drawable = 10, Texture = 0},
        },
    },
    ['mask'] = {
        Label = 'Mask',
        Equipment = 'mask',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 1, Texture = 0},
            Female = {Drawable = 1, Texture = 0},
        },
    },
    ['necklace'] = {
        Label = 'Chain',
        Equipment = 'necklace',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 1, Texture = 0},
            Female = {Drawable = 1, Texture = 0},
        },
    },
    ['watch'] = {
        Label = 'Watch',
        Equipment = 'wrist',
        Width = 1, Height = 1,
        Appearance = {
            Male   = {Drawable = 1, Texture = 0},
            Female = {Drawable = 1, Texture = 0},
        },
    },
    -- Backpacks
    -- Container controls the inside grid. A 4 × 2 grid holds eight cells.
    -- Existing bags retain their saved grid. These sizes apply to newly created bags.
    ['small_backpack'] = {
        Label = 'Small backpack',
        Equipment = 'backpack',
        Width = 2, Height = 2,
        Container = {Width = 4, Height = 2}, -- 8 cells
        Appearance = {
            Male   = {Drawable = 8, Texture = 0},
            Female = {Drawable = 8, Texture = 0},
        },
    },
    ['satchel'] = {
        Label = 'Satchel',
        Equipment = 'backpack',
        Width = 2, Height = 2,
        Container = {Width = 5, Height = 2}, -- 10 cells
        Appearance = {
            Male   = {Drawable = 40, Texture = 0},
            Female = {Drawable = 40, Texture = 0},
        },
    },
    ['medium_backpack'] = {
        Label = 'Medium backpack',
        Equipment = 'backpack',
        Width = 2, Height = 2,
        Container = {Width = 4, Height = 3}, -- 12 cells
        Appearance = {
            Male   = {Drawable = 41, Texture = 0},
            Female = {Drawable = 41, Texture = 0},
        },
    },
    ['large_backpack'] = {
        Label = 'Large backpack',
        Equipment = 'backpack',
        Width = 2, Height = 2,
        Container = {Width = 5, Height = 4}, -- 20 cells
        Appearance = {
            Male   = {Drawable = 44, Texture = 0},
            Female = {Drawable = 44, Texture = 0},
        },
    },
    ['hiking_backpack'] = {
        Label = 'Hiking backpack',
        Equipment = 'backpack',
        Width = 2, Height = 2,
        Container = {Width = 6, Height = 5}, -- 30 cells
        Appearance = {
            Male   = {Drawable = 45, Texture = 0},
            Female = {Drawable = 45, Texture = 0},
        },
    },
    ['duffel'] = {
        Label = 'Duffel bag',
        Equipment = 'backpack',
        Width = 2, Height = 2,
        Container = {Width = 8, Height = 4}, -- 32 cells
        Appearance = {
            Male   = {Drawable = 46, Texture = 0},
            Female = {Drawable = 46, Texture = 0},
        },
    },
}
