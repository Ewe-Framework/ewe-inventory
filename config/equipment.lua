-- DO NOT REMOVE
Config = Config or {}

-- Equipment Slots
-- The order below controls the inventory screen. Change Label to rename a slot.
-- Slot matches Equipment on an item. Field is the matching ewe-core appearance key.
-- Weapons use their own models and do not need an appearance field.
Config.Equipment = {
    {Slot = 'hat',       Label = 'Hat',         Field = 'hat'},
    {Slot = 'glasses',   Label = 'Glasses',     Field = 'glasses'},
    {Slot = 'mask',      Label = 'Mask',        Field = 'mask'},
    {Slot = 'earring',   Label = 'Earring',     Field = 'ears'},
    {Slot = 'necklace',  Label = 'Necklace',    Field = 'accessory'},
    {Slot = 'wrist',     Label = 'Wrist',       Field = 'watch'},
    {Slot = 'bracelet',  Label = 'Bracelet',    Field = 'bracelet'},
    {Slot = 'armour',    Label = 'Armour',      Field = 'vest'},
    {Slot = 'backpack',  Label = 'Backpack',    Field = 'bag'},
    {Slot = 'main',      Label = 'Main weapon'},
    {Slot = 'secondary', Label = 'Secondary'},
}
