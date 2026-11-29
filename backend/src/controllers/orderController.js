const pool = require('../config/db');

let orders = [
  {
    id: 101,
    order_type: 'dine_in',
    table_id: 1,
    server_id: 4,
    customer_name: '',
    customer_phone: '',
    status: 'open',
    kitchen_status: 'pending',
    subtotal: 1800,
    discount: 0,
    service_charge: 90,
    tax_percent: 16,
    tax: 288,
    total: 2178,
    items: [
      { menu_item_id: 1, quantity: 1, unit_price: 1450, note: 'No onions', modifiers: [1] },
      { menu_item_id: 5, quantity: 1, unit_price: 350, note: '', modifiers: [] }
    ],
    created_at: new Date().toISOString()
  }
];

let nextOrderId = 102;

async function getOrders(req, res, next) {
  try {
    const activeOnly = req.query.active === '1' || req.query.active === 'true';
    let result = orders;
    if (activeOnly) {
      result = orders.filter(o => o.status === 'open' || o.status === 'billed');
    }
    res.json(result);
  } catch (err) {
    next(err);
  }
}

async function placeOrder(req, res, next) {
  try {
    const { type, tableId, serverId, customerName, customerPhone, items } = req.body;

    if (!items || items.length === 0) {
      return res.status(400).json({ error: 'Cart mein kam az kam 1 item hona chahiye' });
    }

    const orderId = nextOrderId++;
    const subtotal = items.reduce((sum, item) => {
      const itemTotal = (item.unit_price || 0) * (item.quantity || 1);
      return sum + itemTotal;
    }, 0);

    const newOrder = {
      id: orderId,
      order_type: type || 'dine_in',
      table_id: tableId || null,
      server_id: serverId || req.user?.id || 4,
      customer_name: customerName || '',
      customer_phone: customerPhone || '',
      status: 'open',
      kitchen_status: 'pending',
      subtotal,
      discount: 0,
      service_charge: type === 'dine_in' ? subtotal * 0.05 : 0,
      tax_percent: 16,
      tax: subtotal * 0.16,
      total: subtotal * 1.21,
      items: items || [],
      created_at: new Date().toISOString()
    };

    orders.push(newOrder);

    res.status(201).json({ id: orderId, order: newOrder });
  } catch (err) {
    next(err);
  }
}

async function cancelOrder(req, res, next) {
  try {
    const orderId = parseInt(req.params.id);
    const order = orders.find(o => o.id === orderId);

    if (!order) {
      return res.status(404).json({ error: 'Order nahi mila' });
    }

    if (order.status === 'paid') {
      return res.status(400).json({ error: 'Paid order cancel nahi ho sakta' });
    }

    order.status = 'cancelled';
    res.json({ success: true, order });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  getOrders,
  placeOrder,
  cancelOrder,
  orders
};
