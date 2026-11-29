let suppliers = [
  { id: 1, name: 'Metro Cash & Carry', contact_name: 'Imran Khan', phone: '+92 300 1234567', email: 'orders@metro.pk' },
  { id: 2, name: 'Poultry Farms Ltd', contact_name: 'Usman Ali', phone: '+92 321 9876543', email: 'sales@poultry.pk' }
];

let inventoryItems = [
  { id: 1, name: 'Mozzarella Cheese', sku: 'INV-CHE-01', unit: 'kg', quantity_on_hand: 25.5, reorder_level: 10, cost_per_unit: 1400 },
  { id: 2, name: 'Chicken Boneless', sku: 'INV-CHK-02', unit: 'kg', quantity_on_hand: 40, reorder_level: 15, cost_per_unit: 750 },
  { id: 3, name: 'Burger Buns', sku: 'INV-BUN-03', unit: 'pcs', quantity_on_hand: 120, reorder_level: 50, cost_per_unit: 45 }
];

let purchaseOrders = [];
let stockAdjustments = [];

async function getSuppliers(req, res, next) {
  try {
    res.json(suppliers);
  } catch (err) { next(err); }
}

async function getInventoryItems(req, res, next) {
  try {
    res.json(inventoryItems);
  } catch (err) { next(err); }
}

async function createPurchaseOrder(req, res, next) {
  try {
    const po = { id: Date.now(), ...req.body, created_at: new Date().toISOString() };
    purchaseOrders.push(po);
    res.status(201).json(po);
  } catch (err) { next(err); }
}

async function createStockAdjustment(req, res, next) {
  try {
    const { inventory_item_id, adjustment_type, quantity, reason } = req.body;
    const item = inventoryItems.find(i => i.id === parseInt(inventory_item_id));
    if (item) {
      if (adjustment_type === 'received') {
        item.quantity_on_hand += parseFloat(quantity);
      } else {
        item.quantity_on_hand -= parseFloat(quantity);
      }
    }
    const adj = { id: Date.now(), inventory_item_id, adjustment_type, quantity, reason, created_at: new Date().toISOString() };
    stockAdjustments.push(adj);
    res.status(201).json({ success: true, item, adjustment: adj });
  } catch (err) { next(err); }
}

module.exports = {
  getSuppliers,
  getInventoryItems,
  createPurchaseOrder,
  createStockAdjustment
};
