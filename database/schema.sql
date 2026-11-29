-- PunchIt Fusion SaaS Multi-Tenant Database (MySQL 8)
-- Supports multi-restaurant isolation, RBAC (8 roles), inventory, subscriptions, and audit logging.

DROP DATABASE IF EXISTS punchit;
CREATE DATABASE punchit CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE punchit;

-- ============================================================================
-- 1. SAAS TENANCY & SUBSCRIPTION MANAGEMENT
-- ============================================================================

CREATE TABLE tenants (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  slug VARCHAR(50) NOT NULL UNIQUE,
  logo_url VARCHAR(255) NULL,
  status ENUM('active','suspended','inactive') DEFAULT 'active',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE branches (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  address TEXT NULL,
  phone VARCHAR(30) NULL,
  is_main BOOLEAN DEFAULT FALSE,
  status ENUM('active','inactive') DEFAULT 'active',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  INDEX idx_tenant_branch (tenant_id, id)
);

CREATE TABLE subscriptions (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  plan_name VARCHAR(50) NOT NULL DEFAULT 'Pro',
  max_branches INT DEFAULT 3,
  max_staff INT DEFAULT 25,
  status ENUM('trialing','active','past_due','cancelled') DEFAULT 'active',
  starts_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  expires_at TIMESTAMP NULL,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE
);

-- ============================================================================
-- 2. USERS, ROLES & AUTHENTICATION (8 RBAC ROLES)
-- ============================================================================

CREATE TABLE staff (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NULL,                      -- NULL for global Super Admin
  branch_id INT NULL,
  employee_code VARCHAR(20) NOT NULL,
  email VARCHAR(100) NULL,
  name VARCHAR(100) NOT NULL,
  pin_hash VARCHAR(255) NOT NULL,
  password_hash VARCHAR(255) NULL,
  role ENUM('super_admin','owner','manager','waiter','kitchen','cashier','inventory_manager','accountant','server') NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY idx_tenant_emp_code (tenant_id, employee_code),
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE SET NULL
);

-- ============================================================================
-- 3. KITCHEN STATIONS & MENU CONFIGURATION
-- ============================================================================

CREATE TABLE stations (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  station_type ENUM('item','expo') NOT NULL DEFAULT 'item',
  printer_ip VARCHAR(45) NULL,
  printer_port INT DEFAULT 9100,
  is_active BOOLEAN DEFAULT TRUE,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

CREATE TABLE categories (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  station_id INT NULL,
  sort_order INT DEFAULT 0,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (station_id) REFERENCES stations(id) ON DELETE SET NULL
);

CREATE TABLE menu_items (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  category_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  station_id INT NULL,
  is_available BOOLEAN DEFAULT TRUE,
  image_url VARCHAR(255) NULL,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE,
  FOREIGN KEY (station_id) REFERENCES stations(id) ON DELETE SET NULL
);

CREATE TABLE modifier_groups (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  min_select INT DEFAULT 0,
  max_select INT DEFAULT 1,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

CREATE TABLE modifier_options (
  id INT AUTO_INCREMENT PRIMARY KEY,
  group_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  price DECIMAL(10,2) DEFAULT 0,
  is_available BOOLEAN DEFAULT TRUE,
  FOREIGN KEY (group_id) REFERENCES modifier_groups(id) ON DELETE CASCADE
);

CREATE TABLE menu_item_modifier_groups (
  menu_item_id INT NOT NULL,
  group_id INT NOT NULL,
  PRIMARY KEY (menu_item_id, group_id),
  FOREIGN KEY (menu_item_id) REFERENCES menu_items(id) ON DELETE CASCADE,
  FOREIGN KEY (group_id) REFERENCES modifier_groups(id) ON DELETE CASCADE
);

-- ============================================================================
-- 4. HALLS & DINING TABLES
-- ============================================================================

CREATE TABLE halls (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

CREATE TABLE dining_tables (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  hall_id INT NOT NULL,
  table_number INT NOT NULL,
  capacity INT NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  UNIQUE KEY idx_hall_table (hall_id, table_number),
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (hall_id) REFERENCES halls(id) ON DELETE CASCADE
);

-- ============================================================================
-- 5. PAYMENT METHODS & SETTINGS
-- ============================================================================

CREATE TABLE payment_methods (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  tax_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
  is_active BOOLEAN DEFAULT TRUE,
  sort_order INT DEFAULT 0,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

CREATE TABLE settings (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  restaurant_name VARCHAR(100) NOT NULL,
  service_charge_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
  service_charge_dine_in_only BOOLEAN DEFAULT TRUE,
  receipt_footer VARCHAR(255),
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY idx_tenant_branch_setting (tenant_id, branch_id),
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

-- ============================================================================
-- 6. ORDERS, KOT & TRANSACTIONS
-- ============================================================================

CREATE TABLE orders (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  order_type ENUM('dine_in','takeaway') NOT NULL,
  table_id INT NULL,
  server_id INT NOT NULL,
  customer_name VARCHAR(100) NULL,
  customer_phone VARCHAR(20) NULL,
  status ENUM('open','billed','paid','cancelled') DEFAULT 'open',
  subtotal DECIMAL(10,2) DEFAULT 0,
  discount DECIMAL(10,2) DEFAULT 0,
  service_charge DECIMAL(10,2) DEFAULT 0,
  tax_percent DECIMAL(5,2) DEFAULT 0,
  tax DECIMAL(10,2) DEFAULT 0,
  total DECIMAL(10,2) DEFAULT 0,
  amount_received DECIMAL(10,2) DEFAULT 0,
  payment_method_id INT NULL,
  payment_reference VARCHAR(100) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  closed_at TIMESTAMP NULL,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (table_id) REFERENCES dining_tables(id) ON DELETE SET NULL,
  FOREIGN KEY (server_id) REFERENCES staff(id),
  FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id) ON DELETE SET NULL,
  INDEX idx_tenant_branch_status (tenant_id, branch_id, status)
);

CREATE TABLE kot_batches (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  order_id INT NOT NULL,
  batch_no INT NOT NULL,
  created_by INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY idx_order_batch (order_id, batch_no),
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  FOREIGN KEY (created_by) REFERENCES staff(id)
);

CREATE TABLE order_items (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_id INT NOT NULL,
  kot_batch_id INT NOT NULL,
  menu_item_id INT NOT NULL,
  station_id INT NULL,
  quantity INT NOT NULL,
  unit_price DECIMAL(10,2) NOT NULL,
  note VARCHAR(255) NULL,
  kitchen_status ENUM('pending','preparing','ready','served','void') DEFAULT 'pending',
  voided_by INT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
  FOREIGN KEY (kot_batch_id) REFERENCES kot_batches(id) ON DELETE CASCADE,
  FOREIGN KEY (menu_item_id) REFERENCES menu_items(id),
  FOREIGN KEY (station_id) REFERENCES stations(id) ON DELETE SET NULL,
  FOREIGN KEY (voided_by) REFERENCES staff(id) ON DELETE SET NULL
);

CREATE TABLE order_item_modifiers (
  id INT AUTO_INCREMENT PRIMARY KEY,
  order_item_id INT NOT NULL,
  modifier_option_id INT NOT NULL,
  name VARCHAR(50) NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  FOREIGN KEY (order_item_id) REFERENCES order_items(id) ON DELETE CASCADE,
  FOREIGN KEY (modifier_option_id) REFERENCES modifier_options(id)
);

-- ============================================================================
-- 7. INVENTORY, SUPPLIERS & EXPENSES
-- ============================================================================

CREATE TABLE suppliers (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  contact_name VARCHAR(100) NULL,
  phone VARCHAR(30) NULL,
  email VARCHAR(100) NULL,
  address TEXT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

CREATE TABLE inventory_items (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  name VARCHAR(100) NOT NULL,
  sku VARCHAR(50) NULL,
  unit VARCHAR(20) NOT NULL DEFAULT 'kg',
  quantity_on_hand DECIMAL(10,2) NOT NULL DEFAULT 0,
  reorder_level DECIMAL(10,2) NOT NULL DEFAULT 5,
  cost_per_unit DECIMAL(10,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE
);

CREATE TABLE purchase_orders (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  supplier_id INT NOT NULL,
  status ENUM('draft','ordered','received','cancelled') DEFAULT 'draft',
  total_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
  created_by INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
  FOREIGN KEY (created_by) REFERENCES staff(id)
);

CREATE TABLE stock_adjustments (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  inventory_item_id INT NOT NULL,
  adjustment_type ENUM('wastage','spoilage','count_adjustment','received') NOT NULL,
  quantity DECIMAL(10,2) NOT NULL,
  reason VARCHAR(255) NULL,
  created_by INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (inventory_item_id) REFERENCES inventory_items(id) ON DELETE CASCADE,
  FOREIGN KEY (created_by) REFERENCES staff(id)
);

CREATE TABLE expenses (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NOT NULL,
  branch_id INT NOT NULL,
  category VARCHAR(50) NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  description VARCHAR(255) NULL,
  paid_to VARCHAR(100) NULL,
  created_by INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE,
  FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE,
  FOREIGN KEY (created_by) REFERENCES staff(id)
);

-- ============================================================================
-- 8. AUDIT LOGGING & SECURITY TRACKING
-- ============================================================================

CREATE TABLE audit_logs (
  id INT AUTO_INCREMENT PRIMARY KEY,
  tenant_id INT NULL,
  branch_id INT NULL,
  staff_id INT NULL,
  action VARCHAR(100) NOT NULL,
  entity_type VARCHAR(50) NOT NULL,
  entity_id INT NULL,
  details TEXT NULL,
  ip_address VARCHAR(45) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- 9. SEED DATA FOR DEMO & TESTING
-- ============================================================================

INSERT INTO tenants (id, name, slug, status) VALUES
(1, 'PunchIt Premium Restaurant', 'punchit-demo', 'active');

INSERT INTO branches (id, tenant_id, name, address, phone, is_main) VALUES
(1, 1, 'Main Branch - Gulberg', '123 Main Boulevard, Gulberg III, Lahore', '+92 42 35712345', TRUE);

INSERT INTO subscriptions (tenant_id, plan_name, max_branches, max_staff, status) VALUES
(1, 'Enterprise Pro', 5, 50, 'active');

-- Staff PINs: Default '1234' hashes will be generated by Node.js backend.
-- Sample admin user (Super Admin has NULL tenant_id)
INSERT INTO staff (id, tenant_id, branch_id, employee_code, email, name, pin_hash, password_hash, role) VALUES
(1, NULL, NULL, 'SA100', 'admin@punchit.io', 'Super Admin', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', 'super_admin'),
(2, 1, 1, 'O301', 'owner@punchit.io', 'Restaurant Owner', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', 'owner'),
(3, 1, 1, 'M201', 'manager@punchit.io', 'Branch Manager', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', NULL, 'manager'),
(4, 1, 1, 'S101', NULL, 'Server Ali', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', NULL, 'waiter'),
(5, 1, 1, 'K101', NULL, 'Kitchen Head', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', NULL, 'kitchen'),
(6, 1, 1, 'C101', NULL, 'Cashier Sara', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', NULL, 'cashier'),
(7, 1, 1, 'I101', NULL, 'Inventory Manager', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', NULL, 'inventory_manager'),
(8, 1, 1, 'A101', NULL, 'Accountant Bilal', '$2a$10$e.wP/q2E7mE4E.Y7.Q1xee97a5cE3d0L3qR0.', NULL, 'accountant');

INSERT INTO stations (id, tenant_id, branch_id, name, station_type) VALUES
(1, 1, 1, 'Pizza Make Table', 'item'),
(2, 1, 1, 'Starter Station', 'item'),
(3, 1, 1, 'Grill Station', 'item'),
(4, 1, 1, 'Cut Table', 'expo');

INSERT INTO categories (id, tenant_id, branch_id, name, station_id, sort_order) VALUES
(1, 1, 1, 'Pizza', 1, 1),
(2, 1, 1, 'Starters', 2, 2),
(3, 1, 1, 'Burgers', 3, 3),
(4, 1, 1, 'Drinks', NULL, 4);

INSERT INTO menu_items (id, tenant_id, branch_id, category_id, name, price, is_available) VALUES
(1, 1, 1, 1, 'Chicken Tikka Pizza (M)', 1450.00, TRUE),
(2, 1, 1, 1, 'Fajita Pizza (M)', 1450.00, TRUE),
(3, 1, 1, 1, 'Veggie Pizza (M)', 1250.00, TRUE),
(4, 1, 1, 2, 'Nuggets (6pc)', 450.00, TRUE),
(5, 1, 1, 2, 'Fries', 350.00, TRUE),
(6, 1, 1, 2, 'Oven Baked Wings', 650.00, TRUE),
(7, 1, 1, 3, 'Zinger Burger', 650.00, TRUE),
(8, 1, 1, 3, 'Beef Burger', 750.00, TRUE),
(9, 1, 1, 4, 'Soft Drink', 150.00, TRUE),
(10, 1, 1, 4, 'Mineral Water', 100.00, TRUE),
(11, 1, 1, 4, 'Mint Margarita', 350.00, FALSE);

INSERT INTO modifier_groups (id, tenant_id, branch_id, name, min_select, max_select) VALUES
(1, 1, 1, 'Crust', 1, 1),
(2, 1, 1, 'Extra Toppings', 0, 5),
(3, 1, 1, 'Add-ons', 0, 3);

INSERT INTO modifier_options (id, group_id, name, price) VALUES
(1, 1, 'Regular', 0.00),
(2, 1, 'Stuffed Crust', 300.00),
(3, 1, 'Thin Crust', 0.00),
(4, 2, 'Extra Cheese', 200.00),
(5, 2, 'Olives', 100.00),
(6, 2, 'Jalapeno', 100.00),
(7, 2, 'Mushroom', 150.00),
(8, 2, 'Extra Chicken', 250.00),
(9, 3, 'Cheese Slice', 100.00),
(10, 3, 'Extra Patty', 300.00),
(11, 3, 'Make it Spicy', 0.00);

INSERT INTO menu_item_modifier_groups VALUES
(1,1),(1,2),(2,1),(2,2),(3,1),(3,2),(7,3),(8,3);

INSERT INTO halls (id, tenant_id, branch_id, name) VALUES
(1, 1, 1, 'Main Hall'),
(2, 1, 1, 'Family Hall');

INSERT INTO dining_tables (id, tenant_id, branch_id, hall_id, table_number, capacity) VALUES
(1, 1, 1, 1, 1, 4),
(2, 1, 1, 1, 2, 4),
(3, 1, 1, 1, 3, 6),
(4, 1, 1, 1, 4, 2),
(5, 1, 1, 2, 1, 4),
(6, 1, 1, 2, 2, 6),
(7, 1, 1, 2, 3, 8),
(8, 1, 1, 2, 4, 4);

INSERT INTO payment_methods (id, tenant_id, branch_id, name, tax_percent, sort_order) VALUES
(1, 1, 1, 'Cash', 16.00, 1),
(2, 1, 1, 'Card', 5.00, 2);

INSERT INTO settings (tenant_id, branch_id, restaurant_name, service_charge_percent, service_charge_dine_in_only, receipt_footer) VALUES
(1, 1, 'PunchIt Premium Restaurant', 5.00, TRUE, 'Thank you for dining with PunchIt! Visit again soon.');
