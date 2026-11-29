const pool = require('../config/db');

// Mock in-memory menu items for fallback
let categories = [
  { id: 1, name: 'Pizza', station_id: 1, sort_order: 1 },
  { id: 2, name: 'Starters', station_id: 2, sort_order: 2 },
  { id: 3, name: 'Burgers', station_id: 3, sort_order: 3 },
  { id: 4, name: 'Drinks', station_id: null, sort_order: 4 }
];

let menuItems = [
  { id: 1, category_id: 1, name: 'Chicken Tikka Pizza (M)', price: 1450, station_id: 1, is_available: true, modifier_groups: [1, 2] },
  { id: 2, category_id: 1, name: 'Fajita Pizza (M)', price: 1450, station_id: 1, is_available: true, modifier_groups: [1, 2] },
  { id: 3, category_id: 1, name: 'Veggie Pizza (M)', price: 1250, station_id: 1, is_available: true, modifier_groups: [1, 2] },
  { id: 4, category_id: 2, name: 'Nuggets (6pc)', price: 450, station_id: 2, is_available: true, modifier_groups: [] },
  { id: 5, category_id: 2, name: 'Fries', price: 350, station_id: 2, is_available: true, modifier_groups: [] },
  { id: 6, category_id: 2, name: 'Oven Baked Wings', price: 650, station_id: 2, is_available: true, modifier_groups: [] },
  { id: 7, category_id: 3, name: 'Zinger Burger', price: 650, station_id: 3, is_available: true, modifier_groups: [3] },
  { id: 8, category_id: 3, name: 'Beef Burger', price: 750, station_id: 3, is_available: true, modifier_groups: [3] },
  { id: 9, category_id: 4, name: 'Soft Drink', price: 150, station_id: null, is_available: true, modifier_groups: [] },
  { id: 10, category_id: 4, name: 'Mineral Water', price: 100, station_id: null, is_available: true, modifier_groups: [] },
  { id: 11, category_id: 4, name: 'Mint Margarita', price: 350, station_id: null, is_available: false, modifier_groups: [] }
];

let modifierGroups = [
  {
    id: 1, name: 'Crust', min_select: 1, max_select: 1,
    options: [
      { id: 1, name: 'Regular', price: 0, is_available: true },
      { id: 2, name: 'Stuffed Crust', price: 300, is_available: true },
      { id: 3, name: 'Thin Crust', price: 0, is_available: true }
    ]
  },
  {
    id: 2, name: 'Extra Toppings', min_select: 0, max_select: 5,
    options: [
      { id: 4, name: 'Extra Cheese', price: 200, is_available: true },
      { id: 5, name: 'Olives', price: 100, is_available: true },
      { id: 6, name: 'Jalapeno', price: 100, is_available: true },
      { id: 7, name: 'Mushroom', price: 150, is_available: true },
      { id: 8, name: 'Extra Chicken', price: 250, is_available: true }
    ]
  },
  {
    id: 3, name: 'Add-ons', min_select: 0, max_select: 3,
    options: [
      { id: 9, name: 'Cheese Slice', price: 100, is_available: true },
      { id: 10, name: 'Extra Patty', price: 300, is_available: true },
      { id: 11, name: 'Make it Spicy', price: 0, is_available: true }
    ]
  }
];

async function getCategories(req, res, next) {
  try {
    try {
      const tenantId = req.user?.tenant_id || 1;
      const [rows] = await pool.query('SELECT * FROM categories WHERE tenant_id = ? ORDER BY sort_order', [tenantId]);
      if (rows.length > 0) return res.json(rows);
    } catch (e) {}
    res.json(categories);
  } catch (err) {
    next(err);
  }
}

async function getMenuItems(req, res, next) {
  try {
    try {
      const tenantId = req.user?.tenant_id || 1;
      const [rows] = await pool.query('SELECT * FROM menu_items WHERE tenant_id = ?', [tenantId]);
      if (rows.length > 0) return res.json(rows);
    } catch (e) {}
    res.json(menuItems);
  } catch (err) {
    next(err);
  }
}

async function getModifierGroups(req, res, next) {
  try {
    try {
      const tenantId = req.user?.tenant_id || 1;
      const [rows] = await pool.query('SELECT * FROM modifier_groups WHERE tenant_id = ?', [tenantId]);
      if (rows.length > 0) return res.json(rows);
    } catch (e) {}
    res.json(modifierGroups);
  } catch (err) {
    next(err);
  }
}

async function saveCategory(req, res, next) {
  try {
    const cat = req.body;
    if (!cat.id || cat.id === 0) {
      cat.id = Date.now();
      categories.push(cat);
    } else {
      const idx = categories.findIndex(c => c.id === cat.id);
      if (idx !== -1) categories[idx] = cat;
    }
    res.json(cat);
  } catch (err) {
    next(err);
  }
}

async function deleteCategory(req, res, next) {
  try {
    const id = parseInt(req.params.id);
    const hasItems = menuItems.some(m => m.category_id === id);
    if (hasItems) {
      return res.status(400).json({ error: 'Is category mein products hain, yeh delete nahi ho sakti' });
    }
    categories = categories.filter(c => c.id !== id);
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
}

async function saveMenuItem(req, res, next) {
  try {
    const item = req.body;
    if (!item.id || item.id === 0) {
      item.id = Date.now();
      menuItems.push(item);
    } else {
      const idx = menuItems.findIndex(m => m.id === item.id);
      if (idx !== -1) menuItems[idx] = item;
    }
    res.json(item);
  } catch (err) {
    next(err);
  }
}

async function deleteMenuItem(req, res, next) {
  try {
    const id = parseInt(req.params.id);
    menuItems = menuItems.filter(m => m.id !== id);
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
}

module.exports = {
  getCategories,
  getMenuItems,
  getModifierGroups,
  saveCategory,
  deleteCategory,
  saveMenuItem,
  deleteMenuItem
};
