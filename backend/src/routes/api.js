const express = require('express');
const router = express.Router();

const { authenticateToken, requireRoles } = require('../middleware/auth');

const authController = require('../controllers/authController');
const menuController = require('../controllers/menuController');
const orderController = require('../controllers/orderController');
const kitchenController = require('../controllers/kitchenController');
const cashierController = require('../controllers/cashierController');
const inventoryController = require('../controllers/inventoryController');
const reportController = require('../controllers/reportController');
const saasController = require('../controllers/saasController');
const adminController = require('../controllers/adminController');

// 1. Auth routes (Public)
router.post('/auth/login', authController.login);

// 2. Menu routes
router.get('/categories', menuController.getCategories);
router.post('/categories', authenticateToken, requireRoles('owner', 'manager'), menuController.saveCategory);
router.delete('/categories/:id', authenticateToken, requireRoles('owner', 'manager'), menuController.deleteCategory);

router.get('/menu', menuController.getMenuItems);
router.post('/menu', authenticateToken, requireRoles('owner', 'manager'), menuController.saveMenuItem);
router.delete('/menu/:id', authenticateToken, requireRoles('owner', 'manager'), menuController.deleteMenuItem);

router.get('/modifier-groups', menuController.getModifierGroups);

// 3. Order routes
router.get('/orders', orderController.getOrders);
router.post('/orders', authenticateToken, orderController.placeOrder);
router.delete('/orders/:id', authenticateToken, requireRoles('owner', 'manager'), orderController.cancelOrder);

// 4. Kitchen routes
router.get('/kitchen/queue', kitchenController.getKitchenQueue);
router.put('/orders/:id/kitchen-status', authenticateToken, requireRoles('kitchen', 'manager', 'owner'), kitchenController.updateKitchenStatus);

// 5. Cashier routes
router.get('/payment-methods', cashierController.getPaymentMethods);
router.post('/orders/:id/pay', authenticateToken, requireRoles('cashier', 'waiter', 'manager', 'owner'), cashierController.payOrder);

// 6. Inventory routes
router.get('/inventory/suppliers', authenticateToken, requireRoles('inventory_manager', 'manager', 'owner'), inventoryController.getSuppliers);
router.get('/inventory/items', authenticateToken, requireRoles('inventory_manager', 'manager', 'owner'), inventoryController.getInventoryItems);
router.post('/inventory/purchase-orders', authenticateToken, requireRoles('inventory_manager', 'manager', 'owner'), inventoryController.createPurchaseOrder);
router.post('/inventory/adjustments', authenticateToken, requireRoles('inventory_manager', 'manager', 'owner'), inventoryController.createStockAdjustment);

// 7. Report & Financial routes
router.get('/reports/daily', authenticateToken, requireRoles('accountant', 'manager', 'owner'), reportController.getDailyReport);
router.get('/reports/expenses', authenticateToken, requireRoles('accountant', 'manager', 'owner'), reportController.getExpenses);
router.post('/reports/expenses', authenticateToken, requireRoles('accountant', 'manager', 'owner'), reportController.addExpense);

// 8. Multi-Restaurant SaaS routes (Super Admin / Owner)
router.get('/saas/tenants', authenticateToken, requireRoles('super_admin'), saasController.getTenants);
router.post('/saas/tenants', authenticateToken, requireRoles('super_admin'), saasController.registerTenant);
router.put('/saas/tenants/:id/toggle-status', authenticateToken, requireRoles('super_admin'), saasController.toggleTenantStatus);

// 9. Admin & Setup routes
router.get('/staff', authenticateToken, requireRoles('manager', 'owner'), adminController.getStaff);
router.post('/staff', authenticateToken, requireRoles('manager', 'owner'), adminController.saveStaff);

router.get('/halls', adminController.getHalls);
router.get('/halls/:hallId/tables', adminController.getTables);
router.get('/tables', adminController.getTables);
router.get('/stations', adminController.getStations);
router.get('/settings', adminController.getSettings);
router.put('/settings', authenticateToken, requireRoles('owner', 'manager'), adminController.saveSettings);

module.exports = router;
