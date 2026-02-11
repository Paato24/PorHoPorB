const appElement = document.getElementById('app');
const contentElement = document.getElementById('content');
const titleElement = document.getElementById('panel-title');
const subtitleElement = document.getElementById('panel-subtitle');
const closeButton = document.getElementById('close-btn');
const refreshButton = document.getElementById('refresh-btn');
const toastElement = document.getElementById('toast');

const state = {
    mode: null,
    burgers: [],
    orders: [],
    statusLabels: {},
    maxQuantity: 5,
    busy: false
};

let toastTimer = null;

function getResourceName() {
    if (typeof GetParentResourceName === 'function') {
        return GetParentResourceName();
    }

    return 'burguerking';
}

function formatMoney(value) {
    const amount = Math.floor(Number(value) || 0);
    return amount.toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
}

function clearNode(element) {
    while (element.firstChild) {
        element.removeChild(element.firstChild);
    }
}

function showToast(message, type = 'info') {
    if (!message) return;

    toastElement.textContent = message;
    toastElement.classList.remove('hidden', 'success', 'error', 'info');
    toastElement.classList.add(type);

    if (toastTimer) {
        clearTimeout(toastTimer);
    }

    toastTimer = setTimeout(() => {
        toastElement.classList.add('hidden');
        toastElement.classList.remove('success', 'error', 'info');
    }, 3200);
}

async function postNui(eventName, payload = {}) {
    try {
        const response = await fetch(`https://${getResourceName()}/${eventName}`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json; charset=UTF-8'
            },
            body: JSON.stringify(payload)
        });

        return await response.json();
    } catch (error) {
        return { ok: false, message: 'No se pudo conectar con el cliente.' };
    }
}

function openPanel() {
    appElement.classList.remove('hidden');
}

function hidePanel() {
    appElement.classList.add('hidden');
    state.mode = null;
    state.busy = false;
}

async function closePanel() {
    await postNui('closeUI', {});
    hidePanel();
}

function renderEmpty(text) {
    clearNode(contentElement);

    const empty = document.createElement('div');
    empty.className = 'empty-state';
    empty.textContent = text;
    contentElement.appendChild(empty);
}

async function requestOrders() {
    const response = await postNui('fetchOrders', {});
    if (Array.isArray(response.orders)) {
        state.orders = response.orders;
        renderTablet();
    }
}

function createActionButton(label, className, onClick) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = `btn ${className}`;
    button.textContent = label;
    button.addEventListener('click', onClick);
    return button;
}

async function handleCreateOrder(burgerKey, quantityInput, orderButton) {
    if (state.busy) return;

    let quantity = Number(quantityInput.value || 1);
    quantity = Math.floor(quantity);
    if (!Number.isFinite(quantity) || quantity < 1) quantity = 1;
    if (quantity > state.maxQuantity) quantity = state.maxQuantity;

    state.busy = true;
    orderButton.disabled = true;

    const response = await postNui('createOrder', { burgerKey, quantity });
    showToast(response.message || 'No hubo respuesta del servidor.', response.ok ? 'success' : 'error');

    state.busy = false;
    orderButton.disabled = false;
}

async function handleStatusUpdate(orderId, status) {
    if (state.busy) return;
    state.busy = true;

    const response = await postNui('updateOrderStatus', { orderId, status });
    showToast(response.message || 'No hubo respuesta del servidor.', response.ok ? 'success' : 'error');

    if (response.ok) {
        await requestOrders();
    }

    state.busy = false;
}

function renderCustomer() {
    titleElement.textContent = 'Burguerking - Pedidos';
    subtitleElement.textContent = 'Selecciona una hamburguesa, revisa ingredientes y confirma.';
    refreshButton.classList.add('hidden');

    if (!Array.isArray(state.burgers) || state.burgers.length === 0) {
        renderEmpty('No hay productos configurados en este momento.');
        return;
    }

    clearNode(contentElement);

    state.burgers.forEach((burger) => {
        const card = document.createElement('article');
        card.className = 'card';

        const title = document.createElement('h3');
        title.textContent = burger.label || 'Hamburguesa';

        const description = document.createElement('p');
        description.textContent = burger.description || 'Sin descripcion';

        const price = document.createElement('p');
        price.innerHTML = `<span class="price-tag">$${formatMoney(burger.price)}</span>`;

        const ingredientList = document.createElement('ul');
        ingredientList.className = 'ingredients';

        (burger.ingredients || []).forEach((ingredient) => {
            const ingredientRow = document.createElement('li');
            ingredientRow.textContent = `${ingredient.label} x${ingredient.amount}`;
            ingredientList.appendChild(ingredientRow);
        });

        const footer = document.createElement('div');
        footer.className = 'card-footer';

        const qtyInput = document.createElement('input');
        qtyInput.type = 'number';
        qtyInput.className = 'qty-input';
        qtyInput.min = '1';
        qtyInput.max = String(state.maxQuantity);
        qtyInput.value = '1';

        const orderButton = createActionButton('Pedir', '', async () => {
            await handleCreateOrder(burger.key, qtyInput, orderButton);
        });

        footer.appendChild(qtyInput);
        footer.appendChild(orderButton);

        card.appendChild(title);
        card.appendChild(description);
        card.appendChild(price);
        card.appendChild(ingredientList);
        card.appendChild(footer);

        contentElement.appendChild(card);
    });
}

function renderRecipeChips(orderCard, recipe) {
    const chipsContainer = document.createElement('div');
    chipsContainer.className = 'recipe-chips';

    (recipe || []).forEach((ingredient) => {
        const chip = document.createElement('span');
        chip.className = 'recipe-chip';
        chip.textContent = `${ingredient.label} x${ingredient.amount}`;
        chipsContainer.appendChild(chip);
    });

    orderCard.appendChild(chipsContainer);
}

function renderTablet() {
    titleElement.textContent = 'Burguerking - Tablet';
    subtitleElement.textContent = 'Pedidos en tiempo real';
    refreshButton.classList.remove('hidden');

    if (!Array.isArray(state.orders) || state.orders.length === 0) {
        renderEmpty('No hay pedidos para mostrar.');
        return;
    }

    clearNode(contentElement);

    state.orders.forEach((order) => {
        const card = document.createElement('article');
        card.className = 'card';

        const header = document.createElement('div');
        header.className = 'order-header';

        const title = document.createElement('h3');
        title.textContent = `#${order.id} - ${order.burgerLabel} x${order.quantity}`;

        const status = document.createElement('span');
        status.className = `status ${order.status || 'pending'}`;
        status.textContent = order.statusLabel || state.statusLabels[order.status] || order.status;

        header.appendChild(title);
        header.appendChild(status);

        const customer = document.createElement('p');
        customer.textContent = `Cliente: ${order.customerName || 'Cliente'} | Total: $${formatMoney(order.totalPrice || 0)}`;

        const assignee = document.createElement('p');
        assignee.textContent = `Asignado a: ${order.assignedName || 'Sin asignar'}`;

        card.appendChild(header);
        card.appendChild(customer);
        card.appendChild(assignee);

        renderRecipeChips(card, order.recipe || []);

        const actions = document.createElement('div');
        actions.className = 'order-actions';

        if (order.status === 'pending') {
            actions.appendChild(createActionButton('Tomar', 'success', async () => {
                await handleStatusUpdate(order.id, 'preparing');
            }));
            actions.appendChild(createActionButton('Cancelar', 'danger', async () => {
                await handleStatusUpdate(order.id, 'cancelled');
            }));
        } else if (order.status === 'preparing') {
            actions.appendChild(createActionButton('Cancelar', 'danger', async () => {
                await handleStatusUpdate(order.id, 'cancelled');
            }));
        } else if (order.status === 'ready') {
            const readyButton = createActionButton('Listo para retiro', 'ghost', () => {});
            readyButton.disabled = true;
            actions.appendChild(readyButton);
        } else if (order.status === 'completed') {
            const completedButton = createActionButton('Entregado', 'ghost', () => {});
            completedButton.disabled = true;
            actions.appendChild(completedButton);
        } else if (order.status === 'cancelled') {
            const cancelledButton = createActionButton('Cancelado', 'ghost', () => {});
            cancelledButton.disabled = true;
            actions.appendChild(cancelledButton);
        }

        card.appendChild(actions);
        contentElement.appendChild(card);
    });
}

window.addEventListener('message', (event) => {
    const data = event.data || {};

    if (data.action === 'openCustomer') {
        state.mode = 'customer';
        state.burgers = Array.isArray(data.burgers) ? data.burgers : [];
        state.maxQuantity = Number(data.maxQuantity) > 0 ? Number(data.maxQuantity) : 5;
        openPanel();
        renderCustomer();
        return;
    }

    if (data.action === 'openTablet') {
        state.mode = 'tablet';
        state.orders = Array.isArray(data.orders) ? data.orders : [];
        state.statusLabels = data.statusLabels || {};
        openPanel();
        renderTablet();
        return;
    }

    if (data.action === 'setOrders') {
        state.orders = Array.isArray(data.orders) ? data.orders : [];
        if (state.mode === 'tablet') {
            renderTablet();
        }
        return;
    }

    if (data.action === 'close') {
        hidePanel();
    }
});

closeButton.addEventListener('click', async () => {
    await closePanel();
});

refreshButton.addEventListener('click', async () => {
    if (state.mode !== 'tablet') return;
    await requestOrders();
    showToast('Pedidos actualizados.', 'info');
});

window.addEventListener('keydown', async (event) => {
    if (event.key !== 'Escape') return;
    if (appElement.classList.contains('hidden')) return;
    await closePanel();
});
