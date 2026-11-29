let staffList = [
  { id: 1, employee_code: 'SA100', name: 'Super Admin', role: 'super_admin', is_active: true },
  { id: 2, employee_code: 'O301', name: 'Restaurant Owner', role: 'owner', is_active: true },
  { id: 3, employee_code: 'M201', name: 'Branch Manager', role: 'manager', is_active: true },
  { id: 4, employee_code: 'S101', name: 'Server Ali', role: 'waiter', is_active: true },
  { id: 5, employee_code: 'K101', name: 'Kitchen Head', role: 'kitchen', is_active: true },
  { id: 6, employee_code: 'C101', name: 'Cashier Sara', role: 'cashier', is_active: true },
  { id: 7, employee_code: 'I101', name: 'Inventory Manager', role: 'inventory_manager', is_active: true },
  { id: 8, employee_code: 'A101', name: 'Accountant Bilal', role: 'accountant', is_active: true }
];

let hallsList = [
  { id: 1, name: 'Main Hall' },
  { id: 2, name: 'Family Hall' }
];

let tablesList = [
  { id: 1, hall_id: 1, table_number: 1, capacity: 4, status: 'free' },
  { id: 2, hall_id: 1, table_number: 2, capacity: 4, status: 'free' },
  { id: 3, hall_id: 1, table_number: 3, capacity: 6, status: 'free' },
  { id: 4, hall_id: 1, table_number: 4, capacity: 2, status: 'free' },
  { id: 5, hall_id: 2, table_number: 1, capacity: 4, status: 'free' },
  { id: 6, hall_id: 2, table_number: 2, capacity: 6, status: 'free' },
  { id: 7, hall_id: 2, table_number: 3, capacity: 8, status: 'free' },
  { id: 8, hall_id: 2, table_number: 4, capacity: 4, status: 'free' }
];

let stationsList = [
  { id: 1, name: 'Pizza Make Table', station_type: 'item', printer_ip: null, printer_port: 9100, is_active: true },
  { id: 2, name: 'Starter Station', station_type: 'item', printer_ip: null, printer_port: 9100, is_active: true },
  { id: 3, name: 'Grill Station', station_type: 'item', printer_ip: null, printer_port: 9100, is_active: true },
  { id: 4, name: 'Cut Table', station_type: 'expo', printer_ip: null, printer_port: 9100, is_active: true }
];

let settings = {
  restaurant_name: 'PunchIt Premium Restaurant',
  service_charge_percent: 5,
  service_charge_dine_in_only: true,
  receipt_footer: 'Thank you for dining with PunchIt! Visit again soon.'
};

async function getStaff(req, res, next) {
  try { res.json(staffList); } catch (e) { next(e); }
}

async function saveStaff(req, res, next) {
  try {
    const s = req.body;
    if (!s.id || s.id === 0) {
      s.id = Date.now();
      staffList.push(s);
    } else {
      const idx = staffList.findIndex(st => st.id === s.id);
      if (idx !== -1) staffList[idx] = s;
    }
    res.json(s);
  } catch (e) { next(e); }
}

async function getHalls(req, res, next) {
  try { res.json(hallsList); } catch (e) { next(e); }
}

async function getTables(req, res, next) {
  try {
    const hallId = parseInt(req.params.hallId || req.query.hallId || 0);
    if (hallId > 0) {
      return res.json(tablesList.filter(t => t.hall_id === hallId));
    }
    res.json(tablesList);
  } catch (e) { next(e); }
}

async function getStations(req, res, next) {
  try { res.json(stationsList); } catch (e) { next(e); }
}

async function getSettings(req, res, next) {
  try { res.json(settings); } catch (e) { next(e); }
}

async function saveSettings(req, res, next) {
  try {
    settings = { ...settings, ...req.body };
    res.json(settings);
  } catch (e) { next(e); }
}

module.exports = {
  getStaff,
  saveStaff,
  getHalls,
  getTables,
  getStations,
  getSettings,
  saveSettings
};
