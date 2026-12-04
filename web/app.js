const orderForm = document.getElementById('orderForm');
const itemInput = document.getElementById('itemInput');
const itemNameInput = document.getElementById('itemNameInput');
const priceInput = document.getElementById('priceInput');
const quantityInput = document.getElementById('quantityInput');
const currencyInput = document.getElementById('currencyInput');
const submitBtn = document.getElementById('submitBtn');
const formFeedback = document.getElementById('formFeedback');
const searchInput = document.getElementById('searchInput');
const clearSearchBtn = document.getElementById('clearSearchBtn');
const orderTableBody = document.getElementById('orderTableBody');
const orderSummary = document.getElementById('orderSummary');

let searchTimer = null;

function formatPrice(value) {
  const num = Number(value);
  if (!Number.isFinite(num)) {
    return String(value ?? '');
  }
  return new Intl.NumberFormat('de-DE', {
    maximumFractionDigits: 2,
  }).format(num);
}

function setFeedback(message, type) {
  formFeedback.textContent = message;
  formFeedback.className = type ? `feedback ${type}` : 'feedback';
}

function createDeleteButton(itemCode) {
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'delete-btn';
  button.title = `Delete ${itemCode}`;
  button.setAttribute('aria-label', `Delete ${itemCode}`);
  button.innerHTML = `
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
      <polyline points="3 6 5 6 21 6"></polyline>
      <path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"></path>
      <path d="M10 11v6"></path>
      <path d="M14 11v6"></path>
      <path d="M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"></path>
    </svg>
  `;
  button.addEventListener('click', () => deleteOrder(itemCode));
  return button;
}

function renderOrders(data) {
  const orders = Array.isArray(data.orders) ? data.orders : [];
  const totalCount = data.totalCount ?? orders.length;
  const query = searchInput.value.trim();

  orderSummary.textContent = query
    ? `Showing ${orders.length} of ${totalCount} items`
    : `${totalCount} ${totalCount === 1 ? 'item' : 'items'}`;

  orderTableBody.innerHTML = '';

  if (orders.length === 0) {
    const emptyRow = document.createElement('tr');
    const emptyCell = document.createElement('td');
    emptyCell.colSpan = 7;
    emptyCell.className = 'empty-state';
    emptyCell.textContent = query
      ? `No orders found matching "${query}".`
      : 'No orders in cart yet.';
    emptyRow.appendChild(emptyCell);
    orderTableBody.appendChild(emptyRow);
    return;
  }

  for (const order of orders) {
    const row = document.createElement('tr');

    const cells = [
      String(order.Id ?? ''),
      String(order.Item ?? ''),
      String(order.ItemName ?? ''),
      String(order.Quantity ?? ''),
      formatPrice(order.Price),
      String(order.Currency ?? 'USD'),
    ];

    for (const value of cells) {
      const td = document.createElement('td');
      td.textContent = value;
      row.appendChild(td);
    }

    const actionTd = document.createElement('td');
    actionTd.className = 'action-cell';
    actionTd.appendChild(createDeleteButton(order.Item));
    row.appendChild(actionTd);

    orderTableBody.appendChild(row);
  }
}

async function fetchOrders(query = '') {
  const url = query
    ? `/api/orders?q=${encodeURIComponent(query)}`
    : '/api/orders';
  const response = await fetch(url);
  const data = await response.json();
  if (!response.ok) {
    throw new Error(data.error || 'Failed to load orders.');
  }
  renderOrders(data);
}

async function deleteOrder(itemCode) {
  try {
    const response = await fetch(`/api/orders/${encodeURIComponent(itemCode)}`, {
      method: 'DELETE',
    });
    const data = await response.json();
    if (!response.ok) {
      throw new Error(data.error || 'Failed to delete order.');
    }
    setFeedback(`Removed item ${itemCode}.`, 'success');
    await fetchOrders(searchInput.value.trim());
  } catch (err) {
    setFeedback(err.message, 'error');
  }
}

orderForm.addEventListener('submit', async (event) => {
  event.preventDefault();
  setFeedback('', '');

  const payload = {
    Item: itemInput.value.trim(),
    ItemName: itemNameInput.value.trim(),
    Price: Number(priceInput.value),
    Quantity: Number(quantityInput.value),
    Currency: currencyInput.value.trim() || 'USD',
  };

  if (!payload.Item) {
    setFeedback('Please enter Item code.', 'error');
    itemInput.focus();
    return;
  }
  if (!payload.ItemName) {
    setFeedback('Please enter Item Name.', 'error');
    itemNameInput.focus();
    return;
  }
  if (!Number.isFinite(payload.Price) || payload.Price <= 0) {
    setFeedback('Price must be a positive number.', 'error');
    priceInput.focus();
    return;
  }
  if (!Number.isInteger(payload.Quantity) || payload.Quantity < 1) {
    setFeedback('Quantity must be an integer >= 1.', 'error');
    quantityInput.focus();
    return;
  }

  submitBtn.disabled = true;
  try {
    const response = await fetch('/api/orders', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    const data = await response.json();
    if (!response.ok) {
      throw new Error(data.error || 'Could not add order.');
    }

    orderForm.reset();
    currencyInput.value = 'USD';
    setFeedback(`Added "${payload.ItemName}" (${payload.Item}) to order.json.`, 'success');
    await fetchOrders(searchInput.value.trim());
    itemInput.focus();
  } catch (err) {
    setFeedback(err.message, 'error');
  } finally {
    submitBtn.disabled = false;
  }
});

searchInput.addEventListener('input', () => {
  const query = searchInput.value.trim();
  clearSearchBtn.hidden = query.length === 0;
  clearTimeout(searchTimer);
  searchTimer = setTimeout(() => {
    fetchOrders(query).catch((err) => setFeedback(err.message, 'error'));
  }, 120);
});

clearSearchBtn.addEventListener('click', () => {
  searchInput.value = '';
  clearSearchBtn.hidden = true;
  fetchOrders('').catch((err) => setFeedback(err.message, 'error'));
  searchInput.focus();
});

fetchOrders().catch((err) => setFeedback(err.message, 'error'));
