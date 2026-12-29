-- DO NOT REMOVE
Config = Config or {}

-- Vehicle Storage
-- Maximum distance in metres from the trunk interaction, including front storage.
Config.TrunkDistance = 1.5

-- Width and Height are measured in grid cells. Omit a compartment to disable it.
-- Existing saved compartments keep their original dimensions.
-- The server uses the vehicle type unless the model is listed in Config.Models below.
Config.Vehicles = {
    ['automobile'] = {
        glovebox = {Width = 3, Height = 2},
        trunk    = {Width = 6, Height = 4},
    },
    ['compact'] = {
        glovebox = {Width = 3, Height = 2},
        trunk    = {Width = 5, Height = 3},
    },
    ['suv'] = {
        glovebox = {Width = 4, Height = 2},
        trunk    = {Width = 7, Height = 5},
    },
    ['van'] = {
        glovebox = {Width = 4, Height = 2},
        trunk    = {Width = 10, Height = 6},
    },
    ['truck'] = {
        glovebox = {Width = 4, Height = 2},
        trunk    = {Width = 12, Height = 8},
    },
    ['bike'] = {
        trunk = {Width = 2, Height = 2},
    },
    ['boat'] = {
        trunk = {Width = 5, Height = 4},
    },
}

-- Model Overrides
-- Use the vehicle spawn name on the left. Choose a profile above or define a custom layout.
Config.Models = {
    ['blista']  = 'compact',
    ['granger'] = 'suv',
    ['baller']  = 'suv',
    ['burrito'] = 'van',
    ['speedo']  = 'van',
    ['mule']    = 'truck',
    ['bison']   = 'truck',

    ['adder'] = {
        front    = true, -- Use the front of the vehicle for trunk access
        glovebox = {Width = 3, Height = 2},
        trunk    = {Width = 4, Height = 3},

        -- Optional restrictions. Leave commented out to allow all seats and items.
        -- seats = {-1, 0}, -- Driver and front passenger only
        -- gloveboxAccepts = {'cellphone', 'cash'},
        -- trunkAccepts = {'small_backpack', 'laptop'},
    },
}
