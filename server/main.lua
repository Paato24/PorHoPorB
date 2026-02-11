local ESX = exports.es_extended:getSharedObject()

local validStatuses = {
    pending = true,
    preparing = true,
    ready = true,
    completed = true,
    cancelled = true
}

local statusTransitions = {
    pending = { preparing = true, cancelled = true },
    preparing = { ready = true, cancelled = true },
    ready = { completed = true },
    completed = {},
    cancelled = {}
}

local supplyById = {}

for _, supply in ipairs(Config.Supplies) do
    supplyById[supply.id] = supply
end

local function debugPrint(message)
    if not Config.Debug then
        return
    end

    print(('[burguerking] %s'):format(message))
end

local function toInteger(value, fallback)
    local number = tonumber(value)

    if not number then
        return fallback
    end

    return math.floor(number + 0.0)
end

local function success(message, payload)
    payload = payload or {}
    payload.ok = true
    payload.message = message
    return payload
end

local function failure(message, payload)
    payload = payload or {}
    payload.ok = false
    payload.message = message
    return payload
end

local function getPlayerIdentifier(xPlayer)
    if not xPlayer then
        return nil
    end

    if xPlayer.getIdentifier then
        return xPlayer.getIdentifier()
    end

    return xPlayer.identifier
end

local function getPlayerName(xPlayer)
    if not xPlayer then
        return 'Desconocido'
    end

    if xPlayer.getName then
        return xPlayer.getName()
    end

    return GetPlayerName(xPlayer.source) or 'Desconocido'
end

local function getPlayerJob(xPlayer)
    if not xPlayer then
        return nil
    end

    if xPlayer.getJob then
        return xPlayer.getJob()
    end

    return xPlayer.job
end

local function isEmployee(xPlayer)
    local job = getPlayerJob(xPlayer)
    return job and job.name == Config.JobName
end

local function isBoss(xPlayer)
    if not isEmployee(xPlayer) then
        return false
    end

    local job = getPlayerJob(xPlayer)
    local gradeName = job and job.grade_name

    if not gradeName then
        return false
    end

    return Config.BossGrades[gradeName] == true
end

local function getCash(xPlayer)
    if xPlayer.getMoney then
        return xPlayer.getMoney()
    end

    return xPlayer.money or 0
end

local function getBank(xPlayer)
    if not xPlayer.getAccount then
        return 0
    end

    local account = xPlayer.getAccount('bank')
    if not account then
        return 0
    end

    return account.money or 0
end

local function removePlayerMoney(xPlayer, amount)
    local paymentPriority = Config.PaymentPriority or { 'cash', 'bank' }

    for _, method in ipairs(paymentPriority) do
        if method == 'cash' then
            if getCash(xPlayer) >= amount then
                xPlayer.removeMoney(amount, 'burguerking')
                return true, 'cash'
            end
        elseif method == 'bank' then
            if getBank(xPlayer) >= amount then
                xPlayer.removeAccountMoney('bank', amount, 'burguerking')
                return true, 'bank'
            end
        end
    end

    return false, nil
end

local function addPlayerMoney(xPlayer, amount, account)
    local targetAccount = account or 'bank'

    if targetAccount == 'cash' then
        xPlayer.addMoney(amount, 'burguerking')
        return true
    end

    if xPlayer.addAccountMoney then
        xPlayer.addAccountMoney(targetAccount, amount, 'burguerking')
        return true
    end

    xPlayer.addMoney(amount, 'burguerking')
    return true
end

local function getSocietyBalance()
    return MySQL.scalar.await('SELECT balance FROM burguerking_society WHERE id = 1') or 0
end

local function addSocietyBalance(amount)
    MySQL.update.await('UPDATE burguerking_society SET balance = balance + ? WHERE id = 1', { amount })
    return getSocietyBalance()
end

local function removeSocietyBalance(amount)
    local affected = MySQL.update.await(
        'UPDATE burguerking_society SET balance = balance - ? WHERE id = 1 AND balance >= ?',
        { amount, amount }
    )

    return affected and affected > 0
end

local function collectIngredientItems()
    local ingredientSet = {}

    for itemName in pairs(Config.IngredientLabels) do
        ingredientSet[itemName] = true
    end

    for _, burger in pairs(Config.Burgers) do
        for _, ingredient in ipairs(burger.recipe or {}) do
            ingredientSet[ingredient.item] = true
        end
    end

    local ingredientItems = {}
    for itemName in pairs(ingredientSet) do
        ingredientItems[#ingredientItems + 1] = itemName
    end

    table.sort(ingredientItems)
    return ingredientItems
end

local function formatRecipeForOrder(burgerKey, quantity)
    local burger = Config.Burgers[burgerKey]
    if not burger or not burger.recipe then
        return {}
    end

    local recipe = {}

    for _, ingredient in ipairs(burger.recipe) do
        local label = ingredient.label or Config.IngredientLabels[ingredient.item] or ingredient.item
        recipe[#recipe + 1] = {
            item = ingredient.item,
            label = label,
            amount = ingredient.amount * quantity
        }
    end

    return recipe
end

local function getMenuData()
    local burgers = {}
    local burgerKeys = {}

    for burgerKey in pairs(Config.Burgers) do
        burgerKeys[#burgerKeys + 1] = burgerKey
    end

    table.sort(burgerKeys)

    for _, burgerKey in ipairs(burgerKeys) do
        local burger = Config.Burgers[burgerKey]
        local ingredients = {}

        for _, ingredient in ipairs(burger.recipe) do
            ingredients[#ingredients + 1] = {
                item = ingredient.item,
                label = ingredient.label or Config.IngredientLabels[ingredient.item] or ingredient.item,
                amount = ingredient.amount
            }
        end

        burgers[#burgers + 1] = {
            key = burgerKey,
            label = burger.label,
            description = burger.description or '',
            price = burger.price,
            ingredients = ingredients
        }
    end

    return burgers
end

local function fetchOrders(limit)
    local maxOrders = toInteger(limit, Config.OrderHistoryLimit) or Config.OrderHistoryLimit
    maxOrders = math.max(10, math.min(maxOrders, 200))

    local rows = MySQL.query.await([[
        SELECT
            id,
            customer_identifier,
            customer_name,
            burger_key,
            quantity,
            price,
            status,
            assigned_identifier,
            assigned_name,
            created_at,
            updated_at
        FROM burguerking_orders
        ORDER BY id DESC
        LIMIT ?
    ]], { maxOrders })

    local orders = {}

    for _, row in ipairs(rows or {}) do
        local burger = Config.Burgers[row.burger_key]
        orders[#orders + 1] = {
            id = row.id,
            customerIdentifier = row.customer_identifier,
            customerName = row.customer_name or 'Cliente',
            burgerKey = row.burger_key,
            burgerLabel = burger and burger.label or row.burger_key,
            quantity = row.quantity,
            totalPrice = row.price,
            status = row.status,
            statusLabel = Config.StatusLabels[row.status] or row.status,
            assignedIdentifier = row.assigned_identifier,
            assignedName = row.assigned_name,
            recipe = formatRecipeForOrder(row.burger_key, row.quantity),
            createdAt = row.created_at,
            updatedAt = row.updated_at
        }
    end

    return orders
end

local function broadcastOrders()
    local orders = fetchOrders(Config.OrderHistoryLimit)

    for _, playerSource in ipairs(GetPlayers()) do
        local sourceNumber = tonumber(playerSource)
        local xPlayer = ESX.GetPlayerFromId(sourceNumber)

        if isEmployee(xPlayer) then
            TriggerClientEvent('burguerking:client:ordersUpdated', sourceNumber, orders)
        end
    end
end

local function ensureTables()
    debugPrint('Ensuring SQL tables exist.')

    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS burguerking_society (
            id TINYINT UNSIGNED NOT NULL DEFAULT 1,
            balance INT NOT NULL DEFAULT 0,
            PRIMARY KEY (id)
        )
    ]])

    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS burguerking_stock (
            item VARCHAR(80) NOT NULL,
            amount INT NOT NULL DEFAULT 0,
            PRIMARY KEY (item)
        )
    ]])

    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS burguerking_orders (
            id INT NOT NULL AUTO_INCREMENT,
            customer_identifier VARCHAR(80) NOT NULL,
            customer_name VARCHAR(90) NOT NULL,
            burger_key VARCHAR(60) NOT NULL,
            quantity INT NOT NULL DEFAULT 1,
            price INT NOT NULL DEFAULT 0,
            status VARCHAR(20) NOT NULL DEFAULT 'pending',
            assigned_identifier VARCHAR(80) DEFAULT NULL,
            assigned_name VARCHAR(90) DEFAULT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (id),
            KEY idx_burguerking_orders_status (status),
            KEY idx_burguerking_orders_customer (customer_identifier)
        )
    ]])

    MySQL.insert.await(
        'INSERT IGNORE INTO burguerking_society (id, balance) VALUES (1, 0)'
    )

    for _, ingredientItem in ipairs(collectIngredientItems()) do
        MySQL.insert.await(
            'INSERT IGNORE INTO burguerking_stock (item, amount) VALUES (?, 0)',
            { ingredientItem }
        )
    end

    local expireMinutes = toInteger(Config.OrderExpireMinutes, 120) or 120
    expireMinutes = math.max(30, expireMinutes)

    MySQL.update.await(
        ('UPDATE burguerking_orders SET status = "cancelled" WHERE status IN ("pending", "preparing") AND created_at < DATE_SUB(NOW(), INTERVAL %d MINUTE)'):format(expireMinutes)
    )
end

local function getStockRows()
    local rows = MySQL.query.await('SELECT item, amount FROM burguerking_stock')
    local stockMap = {}

    for _, row in ipairs(rows or {}) do
        stockMap[row.item] = row.amount
    end

    local result = {}
    for itemName, label in pairs(Config.IngredientLabels) do
        result[#result + 1] = {
            item = itemName,
            label = label,
            amount = stockMap[itemName] or 0
        }
    end

    table.sort(result, function(left, right)
        return left.label < right.label
    end)

    return result
end

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    CreateThread(function()
        Wait(200)
        ensureTables()
        broadcastOrders()
    end)
end)

lib.callback.register('burguerking:server:getMenuData', function(_source)
    return {
        burgers = getMenuData(),
        statusLabels = Config.StatusLabels
    }
end)

lib.callback.register('burguerking:server:createOrder', function(source, payload)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return failure('No se encontro tu personaje.')
    end

    local burgerKey = payload and payload.burgerKey
    local quantity = toInteger(payload and payload.quantity, 1) or 1

    if not burgerKey or not Config.Burgers[burgerKey] then
        return failure('La hamburguesa seleccionada no existe.')
    end

    quantity = math.max(1, quantity)
    if quantity > Config.MaxOrderQuantity then
        return failure(('Solo puedes pedir hasta x%s por orden.'):format(Config.MaxOrderQuantity))
    end

    local burger = Config.Burgers[burgerKey]
    local totalPrice = burger.price * quantity

    local paid, paymentMethod = removePlayerMoney(xPlayer, totalPrice)
    if not paid then
        return failure(('No tienes suficiente dinero para pagar $%s.'):format(totalPrice))
    end

    local identifier = getPlayerIdentifier(xPlayer) or ('source:%s'):format(source)
    local customerName = getPlayerName(xPlayer)

    local orderId = MySQL.insert.await([[
        INSERT INTO burguerking_orders
            (customer_identifier, customer_name, burger_key, quantity, price, status)
        VALUES
            (?, ?, ?, ?, ?, 'pending')
    ]], {
        identifier,
        customerName,
        burgerKey,
        quantity,
        totalPrice
    })

    if not orderId then
        addPlayerMoney(xPlayer, totalPrice, paymentMethod == 'bank' and 'bank' or 'cash')
        return failure('No se pudo crear la orden. Intenta nuevamente.')
    end

    broadcastOrders()

    return success(
        ('Pedido #%s registrado. Espera en el mostrador de retiro cuando este listo.'):format(orderId),
        { orderId = orderId }
    )
end)

lib.callback.register('burguerking:server:getOrders', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isEmployee(xPlayer) then
        return {}
    end

    return fetchOrders(Config.OrderHistoryLimit)
end)

lib.callback.register('burguerking:server:updateOrderStatus', function(source, orderId, nextStatus)
    local xPlayer = ESX.GetPlayerFromId(source)

    if not isEmployee(xPlayer) then
        return failure('No tienes permisos para gestionar pedidos.')
    end

    local parsedOrderId = toInteger(orderId, 0) or 0
    if parsedOrderId <= 0 then
        return failure('Numero de pedido invalido.')
    end

    if not validStatuses[nextStatus] then
        return failure('Estado de pedido invalido.')
    end

    local order = MySQL.single.await(
        'SELECT id, status, assigned_identifier FROM burguerking_orders WHERE id = ?',
        { parsedOrderId }
    )

    if not order then
        return failure('El pedido no existe.')
    end

    local transitions = statusTransitions[order.status]
    if not transitions or not transitions[nextStatus] then
        return failure('No puedes cambiar de ese estado al estado elegido.')
    end

    local playerIdentifier = getPlayerIdentifier(xPlayer)
    local playerName = getPlayerName(xPlayer)
    local orderAssigned = order.assigned_identifier and order.assigned_identifier ~= '' and order.assigned_identifier or nil

    if orderAssigned and orderAssigned ~= playerIdentifier and not isBoss(xPlayer) then
        return failure('Ese pedido esta asignado a otro trabajador.')
    end

    local affected = 0

    if nextStatus == 'preparing' then
        affected = MySQL.update.await(
            [[
                UPDATE burguerking_orders
                SET status = ?, assigned_identifier = ?, assigned_name = ?
                WHERE id = ?
            ]],
            { nextStatus, playerIdentifier, playerName, parsedOrderId }
        )
    else
        affected = MySQL.update.await(
            'UPDATE burguerking_orders SET status = ? WHERE id = ?',
            { nextStatus, parsedOrderId }
        )
    end

    if not affected or affected <= 0 then
        return failure('No se pudo actualizar el estado del pedido.')
    end

    broadcastOrders()
    return success(('Pedido #%s actualizado a: %s.'):format(parsedOrderId, Config.StatusLabels[nextStatus] or nextStatus))
end)

lib.callback.register('burguerking:server:getCraftQueue', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)

    if not isEmployee(xPlayer) then
        return {}
    end

    local playerIdentifier = getPlayerIdentifier(xPlayer)
    local rows = MySQL.query.await([[
        SELECT id, customer_name, burger_key, quantity, status, assigned_identifier
        FROM burguerking_orders
        WHERE status IN ('pending', 'preparing')
        ORDER BY id ASC
        LIMIT 80
    ]])

    local queue = {}
    for _, row in ipairs(rows or {}) do
        local isAssignedToOther = row.assigned_identifier and row.assigned_identifier ~= '' and row.assigned_identifier ~= playerIdentifier
        if not isAssignedToOther then
            local burger = Config.Burgers[row.burger_key]
            queue[#queue + 1] = {
                id = row.id,
                customerName = row.customer_name or 'Cliente',
                burgerKey = row.burger_key,
                burgerLabel = burger and burger.label or row.burger_key,
                quantity = row.quantity,
                status = row.status
            }
        end
    end

    return queue
end)

lib.callback.register('burguerking:server:craftOrder', function(source, orderId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isEmployee(xPlayer) then
        return failure('No tienes permisos para cocinar pedidos.')
    end

    local parsedOrderId = toInteger(orderId, 0) or 0
    if parsedOrderId <= 0 then
        return failure('Pedido invalido.')
    end

    local order = MySQL.single.await([[
        SELECT id, burger_key, quantity, status, assigned_identifier
        FROM burguerking_orders
        WHERE id = ?
    ]], { parsedOrderId })

    if not order then
        return failure('No se encontro el pedido.')
    end

    local playerIdentifier = getPlayerIdentifier(xPlayer)
    local playerName = getPlayerName(xPlayer)
    local assignedIdentifier = order.assigned_identifier and order.assigned_identifier ~= '' and order.assigned_identifier or nil

    if order.status == 'pending' then
        MySQL.update.await(
            'UPDATE burguerking_orders SET status = ?, assigned_identifier = ?, assigned_name = ? WHERE id = ?',
            { 'preparing', playerIdentifier, playerName, parsedOrderId }
        )
        order.status = 'preparing'
        assignedIdentifier = playerIdentifier
    end

    if order.status ~= 'preparing' then
        return failure('Ese pedido no esta en preparacion.')
    end

    if assignedIdentifier and assignedIdentifier ~= playerIdentifier and not isBoss(xPlayer) then
        return failure('Ese pedido esta asignado a otro trabajador.')
    end

    local burger = Config.Burgers[order.burger_key]
    if not burger then
        return failure('La receta de esta hamburguesa no existe en configuracion.')
    end

    local requiredItems = {}
    local missingItems = {}

    for _, ingredient in ipairs(burger.recipe) do
        local neededAmount = ingredient.amount * order.quantity
        local currentCount = exports.ox_inventory:Search(source, 'count', ingredient.item) or 0
        local ingredientLabel = ingredient.label or Config.IngredientLabels[ingredient.item] or ingredient.item

        requiredItems[#requiredItems + 1] = {
            item = ingredient.item,
            amount = neededAmount,
            label = ingredientLabel
        }

        if currentCount < neededAmount then
            missingItems[#missingItems + 1] = ('%s x%s'):format(ingredientLabel, neededAmount)
        end
    end

    if #missingItems > 0 then
        return failure('Faltan ingredientes: ' .. table.concat(missingItems, ', '))
    end

    local removedItems = {}
    for _, required in ipairs(requiredItems) do
        local removed = exports.ox_inventory:RemoveItem(source, required.item, required.amount)

        if not removed then
            for _, rollback in ipairs(removedItems) do
                exports.ox_inventory:AddItem(source, rollback.item, rollback.amount)
            end

            return failure(('No se pudo consumir %s de tu inventario.'):format(required.label))
        end

        removedItems[#removedItems + 1] = required
    end

    local affected = MySQL.update.await([[
        UPDATE burguerking_orders
        SET status = 'ready', assigned_identifier = ?, assigned_name = ?
        WHERE id = ? AND status = 'preparing'
    ]], { playerIdentifier, playerName, parsedOrderId })

    if not affected or affected <= 0 then
        for _, rollback in ipairs(removedItems) do
            exports.ox_inventory:AddItem(source, rollback.item, rollback.amount)
        end

        return failure('No se pudo marcar el pedido como listo.')
    end

    broadcastOrders()
    return success(('Pedido #%s cocinado y listo para retiro.'):format(parsedOrderId))
end)

lib.callback.register('burguerking:server:getStock', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)

    if not isEmployee(xPlayer) then
        return {}
    end

    return getStockRows()
end)

lib.callback.register('burguerking:server:takeIngredient', function(source, itemName, amount)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isEmployee(xPlayer) then
        return failure('No tienes permisos para retirar ingredientes.')
    end

    if not itemName or not Config.IngredientLabels[itemName] then
        return failure('Ingrediente invalido.')
    end

    local parsedAmount = toInteger(amount, 0) or 0
    if parsedAmount <= 0 then
        return failure('Cantidad invalida.')
    end

    if parsedAmount > Config.StockWithdrawMax then
        return failure(('La cantidad maxima por retiro es x%s.'):format(Config.StockWithdrawMax))
    end

    local affected = MySQL.update.await(
        'UPDATE burguerking_stock SET amount = amount - ? WHERE item = ? AND amount >= ?',
        { parsedAmount, itemName, parsedAmount }
    )

    if not affected or affected <= 0 then
        return failure('No hay stock suficiente en la despensa.')
    end

    local added = exports.ox_inventory:AddItem(source, itemName, parsedAmount)
    if not added then
        MySQL.update.await(
            'UPDATE burguerking_stock SET amount = amount + ? WHERE item = ?',
            { parsedAmount, itemName }
        )

        return failure('No tienes espacio en el inventario para retirar esos items.')
    end

    return success(('Retiraste %s x%s.'):format(Config.IngredientLabels[itemName], parsedAmount))
end)

lib.callback.register('burguerking:server:getBossData', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isBoss(xPlayer) then
        return failure('Solo el jefe puede abrir este panel.')
    end

    local stock = getStockRows()
    local stockMap = {}

    for _, stockRow in ipairs(stock) do
        stockMap[stockRow.item] = stockRow.amount
    end

    local supplies = {}
    for _, supply in ipairs(Config.Supplies) do
        supplies[#supplies + 1] = {
            id = supply.id,
            item = supply.item,
            label = supply.label,
            amount = supply.amount,
            price = supply.price,
            stock = stockMap[supply.item] or 0
        }
    end

    return success('Panel de jefe cargado.', {
        balance = getSocietyBalance(),
        supplies = supplies
    })
end)

lib.callback.register('burguerking:server:bossDeposit', function(source, amount)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isBoss(xPlayer) then
        return failure('Solo el jefe puede depositar dinero en caja.')
    end

    local parsedAmount = toInteger(amount, 0) or 0
    if parsedAmount <= 0 then
        return failure('Monto invalido.')
    end

    local paid = removePlayerMoney(xPlayer, parsedAmount)
    if not paid then
        return failure('No tienes dinero suficiente para depositar esa cantidad.')
    end

    local newBalance = addSocietyBalance(parsedAmount)
    return success(('Depositaste $%s en la caja del negocio.'):format(parsedAmount), { balance = newBalance })
end)

lib.callback.register('burguerking:server:bossWithdraw', function(source, amount)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isBoss(xPlayer) then
        return failure('Solo el jefe puede retirar dinero de caja.')
    end

    local parsedAmount = toInteger(amount, 0) or 0
    if parsedAmount <= 0 then
        return failure('Monto invalido.')
    end

    if not removeSocietyBalance(parsedAmount) then
        return failure('No hay saldo suficiente en la caja del negocio.')
    end

    local deposited = addPlayerMoney(xPlayer, parsedAmount, Config.WithdrawToAccount)
    if not deposited then
        addSocietyBalance(parsedAmount)
        return failure('No se pudo entregar el dinero. Operacion revertida.')
    end

    return success(('Retiraste $%s de la caja del negocio.'):format(parsedAmount), { balance = getSocietyBalance() })
end)

lib.callback.register('burguerking:server:buySupply', function(source, supplyId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not isBoss(xPlayer) then
        return failure('Solo el jefe puede comprar insumos.')
    end

    local supply = supplyById[supplyId]
    if not supply then
        return failure('Insumo invalido.')
    end

    if not removeSocietyBalance(supply.price) then
        return failure('No hay suficiente saldo para esta compra.')
    end

    MySQL.update.await([[
        INSERT INTO burguerking_stock (item, amount)
        VALUES (?, ?)
        ON DUPLICATE KEY UPDATE amount = amount + VALUES(amount)
    ]], { supply.item, supply.amount })

    return success(
        ('Compraste %s (+%s unidades) por $%s.'):format(supply.label, supply.amount, supply.price),
        { balance = getSocietyBalance() }
    )
end)

lib.callback.register('burguerking:server:getReadyOrders', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return {}
    end

    local identifier = getPlayerIdentifier(xPlayer)
    if not identifier then
        return {}
    end

    local rows = MySQL.query.await([[
        SELECT id, burger_key, quantity, created_at
        FROM burguerking_orders
        WHERE customer_identifier = ? AND status = 'ready'
        ORDER BY id ASC
        LIMIT 20
    ]], { identifier })

    local orders = {}
    for _, row in ipairs(rows or {}) do
        local burger = Config.Burgers[row.burger_key]
        orders[#orders + 1] = {
            id = row.id,
            burgerKey = row.burger_key,
            burgerLabel = burger and burger.label or row.burger_key,
            quantity = row.quantity,
            createdAt = row.created_at
        }
    end

    return orders
end)

lib.callback.register('burguerking:server:claimOrder', function(source, orderId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return failure('No se encontro tu personaje.')
    end

    local parsedOrderId = toInteger(orderId, 0) or 0
    if parsedOrderId <= 0 then
        return failure('Pedido invalido.')
    end

    local identifier = getPlayerIdentifier(xPlayer)
    if not identifier then
        return failure('No se pudo validar tu identificador.')
    end

    local order = MySQL.single.await([[
        SELECT id, burger_key, quantity
        FROM burguerking_orders
        WHERE id = ? AND customer_identifier = ? AND status = 'ready'
    ]], { parsedOrderId, identifier })

    if not order then
        return failure('Este pedido no esta listo para ser retirado.')
    end

    local burger = Config.Burgers[order.burger_key]
    if not burger or not burger.item then
        return failure('No existe item final para la hamburguesa configurada.')
    end

    local added = exports.ox_inventory:AddItem(source, burger.item, order.quantity)
    if not added then
        return failure('No tienes espacio suficiente en inventario para retirar el pedido.')
    end

    local affected = MySQL.update.await(
        'UPDATE burguerking_orders SET status = ? WHERE id = ? AND status = ?',
        { 'completed', parsedOrderId, 'ready' }
    )

    if not affected or affected <= 0 then
        exports.ox_inventory:RemoveItem(source, burger.item, order.quantity)
        return failure('No se pudo confirmar la entrega del pedido.')
    end

    broadcastOrders()
    return success(('Retiraste %s x%s. Gracias por comprar en Burguerking.'):format(burger.label, order.quantity))
end)
