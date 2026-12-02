Config = {}

-- vanta-target interactions (on by default; `setr UseTarget false` in server.cfg for [E] prompts)
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

Config.Jobname = 'garbage'
Config.RequireDuty = true             -- the job must be on duty (garbage is on duty by default in vanta-core)

-- ── The truck ──────────────────────────────────────────────────────────────
Config.Vehicle = 'trash2'
Config.PlatePrefix = 'GARB'           -- plates are this + 4 digits
Config.TruckPrice = 250               -- deposit taken from the bank when the truck comes out, refunded when it's returned
Config.ReturnDistance = 40.0          -- the truck must be this close to the depot to get the deposit back

-- ── Routes (all decided by the server) ─────────────────────────────────────
Config.MinStops = 5
Config.MaxStops = 8                   -- never more than the number of bins below
Config.MinBagsPerStop = 2
Config.MaxBagsPerStop = 5
Config.BagLowerWorth = 50             -- each bag pays a random amount between these, rolled on the server
Config.BagUpperWorth = 100

-- ── Anti-cheat limits ──────────────────────────────────────────────────────
Config.BinDistance = 3.0              -- how close to the bin you must be to grab a bag
Config.TruckDistance = 6.0            -- how close to the truck you must be to throw a bag in
Config.TruckAtStopDistance = 35.0     -- the truck must be parked this close to the bin
Config.GrabTime = { 3000, 5000 }      -- ms to pick a bag up (the server picks it and checks it)
Config.MinSecondsBetweenStops = 20    -- driving from one stop to the next can't take less than this
Config.MaxRoutesPerHour = 4           -- routes one character can start per hour

-- ── Cryptostick finds ──────────────────────────────────────────────────────
Config.GiveCryptoStick = true
Config.CryptoStickChance = 25         -- percent chance per finished stop (rolled on the server)

-- ── Places ─────────────────────────────────────────────────────────────────
Config.Peds = {
    {
        model = 's_m_y_garbage',
        coords = vector4(-322.24, -1546.02, 30.02, 294.97),
        zoneOptions = { length = 3.0, width = 3.0 }, -- [E] zone when UseTarget is false
    },
}
Config.PedDistance = 4.0              -- how close to the garbage man you must be to start a route or get paid

Config.Locations = {
    ['main'] = {
        label = 'Garbage Depot',
        coords = vector3(-313.84, -1522.82, 27.56),
    },
    ['vehicle'] = {
        label = 'Garbage Truck Storage',
        coords = { -- parking spots the truck spawns in
            vector4(-333.84, -1527.28, 27.28, 1.97),
            vector4(-327.55, -1527.69, 27.25, 359.43),
        },
    },
    ['trashcan'] = {
        { name = 'Forum Drive', coords = vector4(-168.07, -1662.8, 33.31, 137.5) },
        { name = 'Grove Street', coords = vector4(118.06, -1943.96, 20.43, 179.5) },
        { name = 'Jamestown Street', coords = vector4(297.94, -2018.26, 20.49, 119.5) },
        { name = 'Davis Avenue', coords = vector4(424.98, -1523.57, 29.28, 120.08) },
        { name = 'Little Bighorn Avenue', coords = vector4(488.49, -1284.1, 29.24, 138.5) },
        { name = 'Vespucci Boulevard', coords = vector4(307.47, -1033.6, 29.03, 46.5) },
        { name = 'Elgin Avenue', coords = vector4(239.19, -681.5, 37.15, 178.5) },
        { name = 'Elgin Avenue North', coords = vector4(543.51, -204.41, 54.16, 199.5) },
        { name = 'Power Street', coords = vector4(268.72, -25.92, 73.36, 90.5) },
        { name = 'Alta Street', coords = vector4(267.03, 276.01, 105.54, 332.5) },
        { name = 'Didion Drive', coords = vector4(21.65, 375.44, 112.67, 323.5) },
        { name = 'Milton Road', coords = vector4(-546.9, 286.57, 82.85, 127.5) },
        { name = 'Eastbourne Way', coords = vector4(-683.23, -169.62, 37.74, 267.5) },
        { name = 'Eastbourne Way West', coords = vector4(-771.02, -218.06, 37.05, 277.5) },
        { name = 'Industry Passage', coords = vector4(-1057.06, -515.45, 35.83, 61.5) },
        { name = 'Boulevard Del Perro', coords = vector4(-1558.64, -478.22, 35.18, 179.5) },
        { name = 'Sandcastle Way', coords = vector4(-1350.0, -895.64, 13.36, 17.5) },
        { name = 'Magellan Avenue', coords = vector4(-1243.73, -1359.72, 3.93, 287.5) },
        { name = 'Palomino Avenue', coords = vector4(-845.87, -1113.07, 6.91, 253.5) },
        { name = 'South Rockford Drive', coords = vector4(-635.21, -1226.45, 11.8, 143.5) },
        { name = 'South Arsenal Street', coords = vector4(-587.74, -1739.13, 22.47, 339.5) },
    },
}
