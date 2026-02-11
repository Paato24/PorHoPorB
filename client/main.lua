local ESX = exports.es_extended:getSharedObject()

local PlayerData = {}
local uiState = {
    open = false,
    mode = nil
}

local cachedOrders = {}
local targetRegistered = false

local openBossMenu
local openSupplyMenu
local openIngredientMenu
local openCraftMenu
local openPickupMenu
local openCustomerUi
local openTabletUi

local function formatCash(value)
    local amount = math.floor(tonumber(value) or 0)
    local formatted = tostring(amount)

    while true do
        local replaced
        formatted, replaced = formatted:gsub('^(-?%d+)(%d%d%d)', '%1.%2')
        if replaced == 0 then
            break
        end
    end

    return formatted
end

local function notify(description, notificationType)
    lib.notify({
        title = 'Burguerking',
        description = description,
        type = notificationType or 'inform'
    })
end

local function isEmployee()
    return PlayerData.job and PlayerData.job.name == Config.JobName
end

local function isBoss()
    if not isEmployee() then
        return false
    end

    local gradeName = PlayerData.job.grade_name
    if not gradeName then
        return false
    end

    return Config.BossGrades[gradeName] == true
end

local function closeUi()
    if not uiState.open then
        return
    end

    uiState.open = false
    uiState.mode = nil

    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function refreshTabletFromServer()
    local orders = lib.callback.await('burguerking:server:getOrders', false) or {}
    cachedOrders = orders

    if uiState.open and uiState.mode == 'tablet' then
        SendNUIMessage({
            action = 'setOrders',
            orders = cachedOrders
        })
    end
end

openCustomerUi = function()
    local menuData = lib.callback.await('burguerking:server:getMenuData', false)
    if not menuData or not menuData.burgers then
        notify('No se pudo cargar el menu de pedidos.', 'error')
        return
    end

    uiState.open = true
    uiState.mode = 'customer'

    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openCustomer',
        burgers = menuData.burgers,
        maxQuantity = Config.MaxOrderQuantity
    })
end

openTabletUi = function()
    if not isEmployee() then
        notify('Solo empleados de Burguerking pueden usar la tablet.', 'error')
        return
    end

    local orders = lib.callback.await('burguerking:server:getOrders', false) or {}
    cachedOrders = orders

    uiState.open = true
    uiState.mode = 'tablet'

    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openTablet',
        orders = cachedOrders,
        statusLabels = Config.StatusLabels
    })
end

openSupplyMenu = function()
    local payload = lib.callback.await('burguerking:server:getBossData', false)
    if not payload or not payload.ok then
        notify(payload and payload.message or 'No se pudo cargar las compras de insumos.', 'error')
        return
    end

    local options = {}

    for _, supply in ipairs(payload.supplies or {}) do
        local supplyId = supply.id
        local title = ('%s  (+%s)'):format(supply.label, supply.amount)
        local description = ('Precio: $%s | Stock actual: %s'):format(formatCash(supply.price), supply.stock)

        options[#options + 1] = {
            title = title,
            description = description,
            icon = 'fa-solid fa-box',
            onSelect = function()
                local response = lib.callback.await('burguerking:server:buySupply', false, supplyId)
                notify(response and response.message or 'No hubo respuesta.', response and response.ok and 'success' or 'error')

                if response and response.ok then
                    openSupplyMenu()
                end
            end
        }
    end

    options[#options + 1] = {
        title = 'Volver',
        icon = 'fa-solid fa-arrow-left',
        onSelect = function()
            openBossMenu()
        end
    }

    lib.registerContext({
        id = 'bk_supply_menu',
        title = 'Burguerking - Compra de insumos',
        options = options
    })

    lib.showContext('bk_supply_menu')
end

openBossMenu = function()
    if not isBoss() then
        notify('Solo el jefe puede usar este punto.', 'error')
        return
    end

    local payload = lib.callback.await('burguerking:server:getBossData', false)
    if not payload or not payload.ok then
        notify(payload and payload.message or 'No se pudo abrir el panel de jefe.', 'error')
        return
    end

    local balance = payload.balance or 0

    lib.registerContext({
        id = 'bk_boss_menu',
        title = 'Burguerking - Gestion de jefe',
        options = {
            {
                title = ('Caja de sociedad: $%s'):format(formatCash(balance)),
                icon = 'fa-solid fa-wallet',
                readOnly = true
            },
            {
                title = 'Depositar dinero',
                icon = 'fa-solid fa-arrow-up-right-dots',
                onSelect = function()
                    local dialog = lib.inputDialog('Depositar dinero a la caja', {
                        { type = 'number', label = 'Monto', min = 1, required = true }
                    })

                    if not dialog then
                        return
                    end

                    local amount = tonumber(dialog[1]) or 0
                    local response = lib.callback.await('burguerking:server:bossDeposit', false, amount)
                    notify(response and response.message or 'No hubo respuesta.', response and response.ok and 'success' or 'error')

                    if response and response.ok then
                        openBossMenu()
                    end
                end
            },
            {
                title = 'Retirar dinero',
                icon = 'fa-solid fa-arrow-down',
                onSelect = function()
                    local dialog = lib.inputDialog('Retirar dinero de la caja', {
                        { type = 'number', label = 'Monto', min = 1, required = true }
                    })

                    if not dialog then
                        return
                    end

                    local amount = tonumber(dialog[1]) or 0
                    local response = lib.callback.await('burguerking:server:bossWithdraw', false, amount)
                    notify(response and response.message or 'No hubo respuesta.', response and response.ok and 'success' or 'error')

                    if response and response.ok then
                        openBossMenu()
                    end
                end
            },
            {
                title = 'Comprar insumos',
                icon = 'fa-solid fa-cart-shopping',
                onSelect = function()
                    openSupplyMenu()
                end
            }
        }
    })

    lib.showContext('bk_boss_menu')
end

openIngredientMenu = function()
    if not isEmployee() then
        notify('Solo empleados pueden retirar ingredientes.', 'error')
        return
    end

    local stock = lib.callback.await('burguerking:server:getStock', false) or {}
    if #stock == 0 then
        notify('No hay ingredientes cargados en la despensa.', 'error')
        return
    end

    local options = {}

    for _, ingredient in ipairs(stock) do
        local ingredientItem = ingredient.item
        local ingredientLabel = ingredient.label
        local ingredientAmount = ingredient.amount

        options[#options + 1] = {
            title = ingredientLabel,
            description = ('Stock disponible: %s'):format(ingredientAmount),
            icon = 'fa-solid fa-warehouse',
            onSelect = function()
                local dialog = lib.inputDialog(('Retirar %s'):format(ingredientLabel), {
                    { type = 'number', label = 'Cantidad', min = 1, max = Config.StockWithdrawMax, required = true }
                })

                if not dialog then
                    return
                end

                local quantity = tonumber(dialog[1]) or 0
                local response = lib.callback.await('burguerking:server:takeIngredient', false, ingredientItem, quantity)
                notify(response and response.message or 'No hubo respuesta.', response and response.ok and 'success' or 'error')

                if response and response.ok then
                    openIngredientMenu()
                end
            end
        }
    end

    lib.registerContext({
        id = 'bk_ingredient_menu',
        title = 'Burguerking - Despensa de ingredientes',
        options = options
    })

    lib.showContext('bk_ingredient_menu')
end

local function buildRecipeForOrder(order)
    local burger = Config.Burgers[order.burgerKey]
    if not burger then
        return nil, nil
    end

    local lines = {}
    local steps = {}

    for _, ingredient in ipairs(burger.recipe) do
        local needed = ingredient.amount * order.quantity
        local label = ingredient.label or Config.IngredientLabels[ingredient.item] or ingredient.item

        lines[#lines + 1] = ('- %s x%s'):format(label, needed)
        steps[#steps + 1] = {
            label = label,
            amount = needed
        }
    end

    return lines, steps
end

local function startOrderCraft(order)
    if not isEmployee() then
        notify('Solo empleados pueden cocinar pedidos.', 'error')
        return
    end

    if order.status == 'pending' then
        local takeResponse = lib.callback.await('burguerking:server:updateOrderStatus', false, order.id, 'preparing')
        if not takeResponse or not takeResponse.ok then
            notify(takeResponse and takeResponse.message or 'No se pudo tomar el pedido.', 'error')
            return
        end
    end

    local recipeLines, recipeSteps = buildRecipeForOrder(order)
    if not recipeLines or not recipeSteps then
        notify('Este pedido no tiene receta configurada.', 'error')
        return
    end

    local confirmation = lib.alertDialog({
        header = ('Preparar pedido #%s'):format(order.id),
        content = table.concat(recipeLines, '\n'),
        centered = true,
        cancel = true,
        labels = {
            confirm = 'Comenzar',
            cancel = 'Cancelar'
        }
    })

    if confirmation ~= 'confirm' then
        return
    end

    for _, step in ipairs(recipeSteps) do
        local progressDuration = Config.CraftStepDuration + (step.amount * 225)
        local progress = lib.progressCircle({
            duration = progressDuration,
            position = 'bottom',
            useWhileDead = false,
            canCancel = true,
            disable = {
                move = true,
                car = true,
                combat = true
            },
            label = ('Preparando: %s x%s'):format(step.label, step.amount)
        })

        if not progress then
            notify('Preparacion cancelada.', 'error')
            return
        end
    end

    local craftResponse = lib.callback.await('burguerking:server:craftOrder', false, order.id)
    notify(craftResponse and craftResponse.message or 'No hubo respuesta.', craftResponse and craftResponse.ok and 'success' or 'error')

    if craftResponse and craftResponse.ok then
        openCraftMenu()
    end
end

openCraftMenu = function()
    if not isEmployee() then
        notify('Solo empleados pueden cocinar pedidos.', 'error')
        return
    end

    local queue = lib.callback.await('burguerking:server:getCraftQueue', false) or {}
    if #queue == 0 then
        notify('No hay pedidos pendientes para cocina.', 'inform')
        return
    end

    local options = {}

    for _, order in ipairs(queue) do
        local orderData = order
        local statusLabel = Config.StatusLabels[order.status] or order.status

        options[#options + 1] = {
            title = ('#%s - %s x%s'):format(order.id, order.burgerLabel, order.quantity),
            description = ('Cliente: %s | Estado: %s'):format(order.customerName, statusLabel),
            icon = 'fa-solid fa-fire-burner',
            onSelect = function()
                startOrderCraft(orderData)
            end
        }
    end

    lib.registerContext({
        id = 'bk_craft_menu',
        title = 'Burguerking - Cocina',
        options = options
    })

    lib.showContext('bk_craft_menu')
end

openPickupMenu = function()
    local readyOrders = lib.callback.await('burguerking:server:getReadyOrders', false) or {}
    if #readyOrders == 0 then
        notify('No tienes pedidos listos para retirar.', 'inform')
        return
    end

    local options = {}
    for _, order in ipairs(readyOrders) do
        local orderId = order.id

        options[#options + 1] = {
            title = ('#%s - %s x%s'):format(order.id, order.burgerLabel, order.quantity),
            description = 'Retirar pedido listo',
            icon = 'fa-solid fa-box-open',
            onSelect = function()
                local response = lib.callback.await('burguerking:server:claimOrder', false, orderId)
                notify(response and response.message or 'No hubo respuesta.', response and response.ok and 'success' or 'error')

                if response and response.ok then
                    openPickupMenu()
                end
            end
        }
    end

    lib.registerContext({
        id = 'bk_pickup_menu',
        title = 'Burguerking - Retiro de pedido',
        options = options
    })

    lib.showContext('bk_pickup_menu')
end

local function registerTargetPoints()
    if targetRegistered then
        return
    end

    targetRegistered = true

    exports.ox_target:addSphereZone({
        coords = Config.Points.OrderTerminal,
        radius = Config.TargetRadius,
        options = {
            {
                name = 'bk_order_terminal',
                icon = 'fa-solid fa-burger',
                label = 'Hacer pedido',
                onSelect = function()
                    openCustomerUi()
                end
            }
        }
    })

    exports.ox_target:addSphereZone({
        coords = Config.Points.PickupCounter,
        radius = Config.TargetRadius,
        options = {
            {
                name = 'bk_pickup_orders',
                icon = 'fa-solid fa-box',
                label = 'Retirar pedido',
                onSelect = function()
                    openPickupMenu()
                end
            }
        }
    })

    exports.ox_target:addSphereZone({
        coords = Config.Points.IngredientStorage,
        radius = Config.TargetRadius,
        options = {
            {
                name = 'bk_ingredient_storage',
                icon = 'fa-solid fa-warehouse',
                label = 'Retirar ingredientes',
                canInteract = function()
                    return isEmployee()
                end,
                onSelect = function()
                    openIngredientMenu()
                end
            }
        }
    })

    exports.ox_target:addSphereZone({
        coords = Config.Points.CraftStation,
        radius = Config.TargetRadius,
        options = {
            {
                name = 'bk_craft_station',
                icon = 'fa-solid fa-fire-burner',
                label = 'Cocinar pedidos',
                canInteract = function()
                    return isEmployee()
                end,
                onSelect = function()
                    openCraftMenu()
                end
            }
        }
    })

    exports.ox_target:addSphereZone({
        coords = Config.Points.Boss,
        radius = Config.TargetRadius,
        options = {
            {
                name = 'bk_boss_manage',
                icon = 'fa-solid fa-crown',
                label = 'Gestion de jefe',
                canInteract = function()
                    return isBoss()
                end,
                onSelect = function()
                    openBossMenu()
                end
            }
        }
    })
end

CreateThread(function()
    while not ESX.IsPlayerLoaded() do
        Wait(250)
    end

    PlayerData = ESX.GetPlayerData()
    registerTargetPoints()
end)

RegisterNetEvent('esx:playerLoaded', function(xPlayer)
    PlayerData = xPlayer
end)

RegisterNetEvent('esx:setJob', function(job)
    PlayerData.job = job
end)

RegisterNetEvent('burguerking:client:ordersUpdated', function(orders)
    cachedOrders = orders or {}

    if uiState.open and uiState.mode == 'tablet' then
        SendNUIMessage({
            action = 'setOrders',
            orders = cachedOrders
        })
    end
end)

RegisterCommand(Config.TabletCommand, function()
    if not isEmployee() then
        notify('No trabajas en Burguerking.', 'error')
        return
    end

    if uiState.open and uiState.mode == 'tablet' then
        closeUi()
        return
    end

    openTabletUi()
end, false)

RegisterKeyMapping(Config.TabletCommand, 'Abrir tablet de Burguerking', 'keyboard', Config.TabletKey)

RegisterNUICallback('closeUI', function(_, cb)
    closeUi()
    cb({ ok = true })
end)

RegisterNUICallback('createOrder', function(data, cb)
    local response = lib.callback.await('burguerking:server:createOrder', false, data)
    notify(response and response.message or 'No hubo respuesta del servidor.', response and response.ok and 'success' or 'error')

    if response and response.ok then
        closeUi()
    end

    cb(response or { ok = false, message = 'Sin respuesta.' })
end)

RegisterNUICallback('fetchOrders', function(_, cb)
    refreshTabletFromServer()
    cb({ orders = cachedOrders })
end)

RegisterNUICallback('updateOrderStatus', function(data, cb)
    local response = lib.callback.await('burguerking:server:updateOrderStatus', false, data.orderId, data.status)
    notify(response and response.message or 'No hubo respuesta del servidor.', response and response.ok and 'success' or 'error')

    if response and response.ok then
        refreshTabletFromServer()
    end

    cb(response or { ok = false, message = 'Sin respuesta.' })
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    SetNuiFocus(false, false)
end)
