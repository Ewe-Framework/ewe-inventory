-- DO NOT REMOVE
Config = Config or {}

-- Weapons
-- Equipment selects the main or secondary slot. Weapon is the GTA weapon name.
-- Ammo matches an ammunition item below. Clip is the maximum number of loaded rounds.
-- Defaults apply when the weapon is created. Serial assigns a unique serial number.
Config.Weapons = {
    ['rifle'] = {
        Label = 'Carbine rifle',
        Image = 'rifle.svg',
        Width = 4, Height = 2,
        Equipment = 'main',
        Weapon = 'WEAPON_CARBINERIFLE',
        Ammo = 'ammo_rifle',
        Clip = 30,
        Serial = true,
        Defaults = {ammunition = 0, durability = 100},

        -- Holstered position on the back. First three values are X, Y, Z offsets
        -- in metres, followed by X, Y, Z rotations in degrees.
        Back = {0.13, -0.18, 0.01, 0.0, 155.0, 0.0},

        -- Each slot accepts the listed items. Map each item to its GTA component below.
        Slots = {
            ['muzzle'] = {Label = 'Muzzle', Accepts = {'suppressor'}},
        },
        Components = {
            ['suppressor'] = 'COMPONENT_AT_AR_SUPP',
        },
    },
    ['pistol'] = {
        Label = 'Pistol',
        Image = 'pistol.svg',
        Width = 2, Height = 1,
        Equipment = 'secondary', -- Concealed while holstered
        Weapon = 'WEAPON_PISTOL',
        Ammo = 'ammo_9mm',
        Clip = 12,
        Serial = true,
        Defaults = {ammunition = 0, durability = 100},
    },

    -- Ammunition
    -- One item equals one round. Reloading draws rounds from the player's pockets.
    ['ammo_9mm'] = {
        Label = '9mm ammunition',
        Width = 1, Height = 1,
        Stackable = true, MaxStack = 100,
    },
    ['ammo_rifle'] = {
        Label = 'Rifle ammunition',
        Width = 1, Height = 1,
        Stackable = true, MaxStack = 100,
    },

    -- Attachments
    ['suppressor'] = {
        Label = 'Suppressor',
        Image = 'suppressor.svg',
        Width = 1, Height = 2,
    },
}
