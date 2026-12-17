-- PriyoDeal Agent Apps Admin - MySQL schema (utf8mb4)
SET NAMES utf8mb4;
CREATE TABLE IF NOT EXISTS admins(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(120) NOT NULL, email VARCHAR(190) NOT NULL UNIQUE,
 password_hash VARCHAR(255) NOT NULL, role ENUM('super_admin','admin') NOT NULL DEFAULT 'admin',
 status ENUM('active','blocked') NOT NULL DEFAULT 'active',
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS business_categories(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 name_bn VARCHAR(120) NOT NULL, name_en VARCHAR(120) NOT NULL,
 slug VARCHAR(80) NOT NULL UNIQUE, icon VARCHAR(64) NULL,
 features TEXT NULL, `sort` INT NOT NULL DEFAULT 0,
 status ENUM('active','inactive') NOT NULL DEFAULT 'active',
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 INDEX idx_bc_status_sort(status, `sort`)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS agents(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(120) NOT NULL, mobile VARCHAR(30) NOT NULL UNIQUE, email VARCHAR(190) NULL UNIQUE,
 password_hash VARCHAR(255) NOT NULL, shop_name VARCHAR(190) NULL, address TEXT NULL,
 business_category_id INT UNSIGNED NULL,
 status ENUM('pending','active','blocked') NOT NULL DEFAULT 'pending',
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 INDEX idx_agents_business_category(business_category_id),
 CONSTRAINT fk_agent_bc FOREIGN KEY(business_category_id) REFERENCES business_categories(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS categories(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NULL,
 name VARCHAR(120) NOT NULL, name_bn VARCHAR(120) NULL,
 status ENUM('active','inactive') NOT NULL DEFAULT 'active', created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 INDEX idx_categories_agent(agent_id),
 CONSTRAINT fk_cat_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS products(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NULL, category_id INT UNSIGNED NULL,
 name VARCHAR(190) NOT NULL, name_bn VARCHAR(190) NULL, sku VARCHAR(80) NULL,
 UNIQUE KEY uq_prod_agent_sku(agent_id, sku), INDEX idx_products_agent(agent_id),
 price DECIMAL(12,2) NOT NULL DEFAULT 0, cost_price DECIMAL(12,2) NOT NULL DEFAULT 0,
 stock INT NOT NULL DEFAULT 0, unit VARCHAR(40) NOT NULL DEFAULT 'pcs', image_url VARCHAR(500) NULL,
 status ENUM('active','inactive') NOT NULL DEFAULT 'active',
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 CONSTRAINT fk_prod_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE,
 CONSTRAINT fk_prod_cat FOREIGN KEY(category_id) REFERENCES categories(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS orders(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NULL,
 customer_name VARCHAR(160) NULL, customer_mobile VARCHAR(30) NULL,
 subtotal DECIMAL(12,2) NOT NULL DEFAULT 0, discount DECIMAL(12,2) NOT NULL DEFAULT 0,
 total DECIMAL(12,2) NOT NULL DEFAULT 0, paid DECIMAL(12,2) NOT NULL DEFAULT 0, due DECIMAL(12,2) NOT NULL DEFAULT 0,
 payment_method ENUM('cash','bkash','nagad','rocket','bank','cod') NOT NULL DEFAULT 'cash',
 status ENUM('pending','confirmed','delivered','cancelled') NOT NULL DEFAULT 'pending',
 note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 CONSTRAINT fk_ord_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS order_items(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, order_id INT UNSIGNED NOT NULL, product_id INT UNSIGNED NULL,
 product_name VARCHAR(190) NOT NULL, qty DECIMAL(10,2) NOT NULL DEFAULT 1, price DECIMAL(12,2) NOT NULL DEFAULT 0,
 subtotal DECIMAL(12,2) NOT NULL DEFAULT 0,
 CONSTRAINT fk_item_order FOREIGN KEY(order_id) REFERENCES orders(id) ON DELETE CASCADE,
 CONSTRAINT fk_item_prod FOREIGN KEY(product_id) REFERENCES products(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS purchases(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NULL, supplier_name VARCHAR(160) NULL,
 total DECIMAL(12,2) NOT NULL DEFAULT 0, paid DECIMAL(12,2) NOT NULL DEFAULT 0, due DECIMAL(12,2) NOT NULL DEFAULT 0,
 note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 INDEX idx_purchases_agent(agent_id),
 CONSTRAINT fk_pur_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS purchase_items(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, purchase_id INT UNSIGNED NOT NULL, product_id INT UNSIGNED NULL,
 product_name VARCHAR(190) NOT NULL, qty DECIMAL(10,2) NOT NULL DEFAULT 1,
 cost DECIMAL(12,2) NOT NULL DEFAULT 0, subtotal DECIMAL(12,2) NOT NULL DEFAULT 0,
 INDEX idx_pi_purchase(purchase_id),
 CONSTRAINT fk_pi_purchase FOREIGN KEY(purchase_id) REFERENCES purchases(id) ON DELETE CASCADE,
 CONSTRAINT fk_pi_prod FOREIGN KEY(product_id) REFERENCES products(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS password_resets(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL, email VARCHAR(190) NOT NULL,
 otp_hash CHAR(64) NOT NULL, attempts INT NOT NULL DEFAULT 0,
 expires_at DATETIME NOT NULL, used_at DATETIME NULL,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 INDEX idx_pr_email_created(email, created_at), INDEX idx_pr_agent(agent_id),
 CONSTRAINT fk_pr_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS cashbook(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NULL,
 type ENUM('income','expense') NOT NULL, category VARCHAR(120) NULL,
 amount DECIMAL(12,2) NOT NULL DEFAULT 0, note TEXT NULL, entry_date DATE NOT NULL,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 CONSTRAINT fk_cash_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS staff(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NULL,
 name VARCHAR(120) NOT NULL, mobile VARCHAR(30) NULL, role VARCHAR(80) NULL,
 salary DECIMAL(12,2) NOT NULL DEFAULT 0, status ENUM('active','inactive') NOT NULL DEFAULT 'active',
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 CONSTRAINT fk_staff_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE SET NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS settings(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, skey VARCHAR(120) NOT NULL UNIQUE, svalue TEXT NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS api_tokens(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL,
 token_hash CHAR(64) NOT NULL UNIQUE, device VARCHAR(190) NULL,
 expires_at DATETIME NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 CONSTRAINT fk_tok_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS activity_log(
 id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, actor_type VARCHAR(30) NULL, actor_id INT UNSIGNED NULL,
 action VARCHAR(190) NOT NULL, details TEXT NULL, ip VARCHAR(60) NULL,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB;
INSERT IGNORE INTO settings(skey,svalue) VALUES
 ('site_name','PriyoDeal'),('currency','BDT'),('support_whatsapp','8801306968286'),
 ('support_email','rabbyislam.tech@gmail.com');
INSERT IGNORE INTO categories(name,name_bn) VALUES ('General','সাধারণ');

INSERT IGNORE INTO business_categories(name_bn,name_en,slug,icon,features,`sort`,status) VALUES
 ('কসমেটিকস','Cosmetics','cosmetics','💄','["pos", "inventory", "purchase", "cashbook", "staff", "online_store", "barcode", "supplier", "reports", "brand", "shade"]',1,'active'),
 ('মুদি দোকান','Grocery','grocery','🛒','["pos", "inventory", "purchase", "cashbook", "staff", "online_store", "barcode", "supplier", "reports", "weight", "expiry"]',2,'active'),
 ('গার্মেন্টস','Garments','garments','👕','["pos", "inventory", "purchase", "cashbook", "staff", "online_store", "barcode", "supplier", "reports", "size", "color"]',3,'active'),
 ('ওষুধের দোকান','Pharmacy','pharmacy','💊','["pos", "inventory", "purchase", "cashbook", "staff", "online_store", "barcode", "supplier", "reports", "expiry", "batch"]',4,'active'),
 ('সাধারণ/অন্যান্য','General','general','🏪','["pos", "inventory", "purchase", "cashbook", "staff", "online_store", "barcode", "supplier", "reports"]',5,'active');
