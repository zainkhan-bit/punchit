const { orders } = require('./orderController');

async function getKitchenQueue(req, res, next) {
  try {
    const queue = orders.filter(o => o.status === 'open' || o.status === 'billed');
    res.json(queue);
  } catch (err) {
    next(err);
  }
}

async function updateKitchenStatus(req, res, next) {
  try {
    const orderId = parseInt(req.params.id);
    const { status } = req.body; // pending, preparing, ready, served

    const order = orders.find(o => o.id === orderId);
    if (!order) {
      return res.status(404).json({ error: 'Order nahi mila' });
    }

    if (order.status === 'paid' || order.status === 'cancelled') {
      return res.status(400).json({ error: 'Yeh order close ho chuka hai' });
    }

    order.kitchen_status = status;
    res.json({ success: true, orderId, kitchenStatus: status });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  getKitchenQueue,
  updateKitchenStatus
};
