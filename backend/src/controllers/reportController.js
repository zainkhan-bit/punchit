const { orders } = require('./orderController');

let expenses = [
  { id: 1, category: 'Utilities', amount: 15000, description: 'Electricity Bill', paid_to: 'LESCO', created_at: new Date().toISOString() },
  { id: 2, category: 'Supplies', amount: 8500, description: 'Cleaning supplies', paid_to: 'Local Market', created_at: new Date().toISOString() }
];

async function getDailyReport(req, res, next) {
  try {
    const paidOrders = orders.filter(o => o.status === 'paid');
    const totalSales = paidOrders.reduce((sum, o) => sum + (o.total || 0), 0);
    const totalCash = paidOrders.filter(o => o.payment_method?.name === 'Cash').reduce((sum, o) => sum + (o.total || 0), 0);
    const totalCard = paidOrders.filter(o => o.payment_method?.name === 'Card').reduce((sum, o) => sum + (o.total || 0), 0);
    const totalExpenses = expenses.reduce((sum, e) => sum + e.amount, 0);

    res.json({
      date: new Date().toISOString().split('T')[0],
      totalOrders: orders.length,
      paidOrdersCount: paidOrders.length,
      totalSales,
      totalCash,
      totalCard,
      totalExpenses,
      netProfit: totalSales - totalExpenses
    });
  } catch (err) {
    next(err);
  }
}

async function getExpenses(req, res, next) {
  try {
    res.json(expenses);
  } catch (err) { next(err); }
}

async function addExpense(req, res, next) {
  try {
    const expense = { id: Date.now(), ...req.body, created_at: new Date().toISOString() };
    expenses.push(expense);
    res.status(201).json(expense);
  } catch (err) { next(err); }
}

module.exports = {
  getDailyReport,
  getExpenses,
  addExpense
};
