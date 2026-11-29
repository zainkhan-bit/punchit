const { orders } = require('./orderController');

let paymentMethods = [
  { id: 1, name: 'Cash', tax_percent: 16, is_active: true, sort_order: 1 },
  { id: 2, name: 'Card', tax_percent: 5, is_active: true, sort_order: 2 }
];

async function getPaymentMethods(req, res, next) {
  try {
    res.json(paymentMethods);
  } catch (err) {
    next(err);
  }
}

async function payOrder(req, res, next) {
  try {
    const orderId = parseInt(req.params.id);
    const { payment_method_id, discount = 0, amount_received = 0, reference = '' } = req.body;

    const order = orders.find(o => o.id === orderId);
    if (!order) {
      return res.status(404).json({ error: 'Order nahi mila' });
    }

    if (order.status === 'paid') {
      return res.status(400).json({ error: 'Ek order ki payment do baar nahi ho sakti' });
    }

    const method = paymentMethods.find(m => m.id === parseInt(payment_method_id)) || paymentMethods[0];

    const d = Math.min(discount, order.subtotal);
    const afterDiscount = order.subtotal - d;
    const tax = afterDiscount * (method.tax_percent / 100);
    const service = order.order_type === 'dine_in' ? afterDiscount * 0.05 : 0;
    const finalTotal = Math.round(afterDiscount + tax + service);

    if (amount_received < finalTotal) {
      return res.status(400).json({
        error: `Raqam kam hai. Required Total: Rs. ${finalTotal}, Cash Received: Rs. ${amount_received}`
      });
    }

    order.status = 'paid';
    order.discount = d;
    order.tax_percent = method.tax_percent;
    order.tax = tax;
    order.service_charge = service;
    order.total = finalTotal;
    order.amount_received = amount_received;
    order.payment_method = method;
    order.payment_reference = reference;
    order.closed_at = new Date().toISOString();

    res.json({ success: true, order });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  getPaymentMethods,
  payOrder,
  paymentMethods
};
