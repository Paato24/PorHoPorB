Config = {}

Config.Debug = false

Config.JobName = 'burgerking'
Config.TabletCommand = 'bktablet'
Config.TabletKey = 'F5'

Config.OrderHistoryLimit = 100
Config.MaxOrderQuantity = 5
Config.CraftStepDuration = 3500
Config.StockWithdrawMax = 20
Config.OrderExpireMinutes = 120

Config.BossGrades = {
    boss = true
}

Config.PaymentPriority = { 'cash', 'bank' }
Config.WithdrawToAccount = 'bank'

Config.StatusLabels = {
    pending = 'Pendiente',
    preparing = 'En preparacion',
    ready = 'Listo para entregar',
    completed = 'Entregado',
    cancelled = 'Cancelado'
}

Config.Points = {
    Boss = vector3(-1195.16, -893.67, 14.0),
    OrderTerminal = vector3(-1193.64, -893.35, 14.0),
    IngredientStorage = vector3(-1198.11, -897.35, 14.0),
    CraftStation = vector3(-1199.52, -899.19, 14.0),
    PickupCounter = vector3(-1194.39, -894.66, 14.0)
}

Config.TargetRadius = 1.25

Config.IngredientLabels = {
    bk_meat = 'Carne',
    bk_bun = 'Pan',
    bk_onion = 'Cebolla',
    bk_mustard = 'Mostaza',
    bk_mayo = 'Mayonesa',
    bk_ketchup = 'Ketchup',
    bk_tomato = 'Tomate',
    bk_lettuce = 'Lechuga',
    bk_cheese = 'Queso',
    bk_bacon = 'Bacon'
}

Config.Supplies = {
    { id = 'supply_meat', item = 'bk_meat', label = 'Caja de carne', amount = 25, price = 450 },
    { id = 'supply_bun', item = 'bk_bun', label = 'Caja de pan', amount = 30, price = 320 },
    { id = 'supply_onion', item = 'bk_onion', label = 'Saco de cebolla', amount = 30, price = 180 },
    { id = 'supply_mustard', item = 'bk_mustard', label = 'Mostaza industrial', amount = 40, price = 220 },
    { id = 'supply_mayo', item = 'bk_mayo', label = 'Mayonesa industrial', amount = 40, price = 220 },
    { id = 'supply_ketchup', item = 'bk_ketchup', label = 'Ketchup industrial', amount = 40, price = 220 },
    { id = 'supply_tomato', item = 'bk_tomato', label = 'Caja de tomate', amount = 30, price = 250 },
    { id = 'supply_lettuce', item = 'bk_lettuce', label = 'Caja de lechuga', amount = 30, price = 210 },
    { id = 'supply_cheese', item = 'bk_cheese', label = 'Pack de queso', amount = 35, price = 280 },
    { id = 'supply_bacon', item = 'bk_bacon', label = 'Caja de bacon', amount = 25, price = 360 }
}

Config.Burgers = {
    classic = {
        label = 'Whopper Clasica',
        item = 'bk_burger_classic',
        price = 650,
        description = 'Carne, pan, cebolla, tomate, ketchup, mostaza y mayonesa.',
        recipe = {
            { item = 'bk_bun', amount = 1, label = 'Pan' },
            { item = 'bk_meat', amount = 1, label = 'Carne' },
            { item = 'bk_onion', amount = 1, label = 'Cebolla' },
            { item = 'bk_tomato', amount = 1, label = 'Tomate' },
            { item = 'bk_ketchup', amount = 1, label = 'Ketchup' },
            { item = 'bk_mustard', amount = 1, label = 'Mostaza' },
            { item = 'bk_mayo', amount = 1, label = 'Mayonesa' }
        }
    },
    cheese = {
        label = 'King Cheese',
        item = 'bk_burger_cheese',
        price = 780,
        description = 'Carne doble con queso, tomate, lechuga y salsas.',
        recipe = {
            { item = 'bk_bun', amount = 1, label = 'Pan' },
            { item = 'bk_meat', amount = 2, label = 'Carne' },
            { item = 'bk_cheese', amount = 1, label = 'Queso' },
            { item = 'bk_tomato', amount = 1, label = 'Tomate' },
            { item = 'bk_lettuce', amount = 1, label = 'Lechuga' },
            { item = 'bk_ketchup', amount = 1, label = 'Ketchup' },
            { item = 'bk_mayo', amount = 1, label = 'Mayonesa' }
        }
    },
    bacon = {
        label = 'Bacon Supreme',
        item = 'bk_burger_bacon',
        price = 920,
        description = 'Carne, bacon, queso, cebolla caramelizada y mostaza.',
        recipe = {
            { item = 'bk_bun', amount = 1, label = 'Pan' },
            { item = 'bk_meat', amount = 1, label = 'Carne' },
            { item = 'bk_bacon', amount = 2, label = 'Bacon' },
            { item = 'bk_cheese', amount = 1, label = 'Queso' },
            { item = 'bk_onion', amount = 1, label = 'Cebolla' },
            { item = 'bk_mustard', amount = 1, label = 'Mostaza' },
            { item = 'bk_ketchup', amount = 1, label = 'Ketchup' }
        }
    }
}
