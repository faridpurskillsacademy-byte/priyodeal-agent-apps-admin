# PriyoDeal Agent Apps Admin Panel + MySQL API

**Live domain:** https://priyodeal.smrabby.com/  
**API base (Flutter app):** `https://priyodeal.smrabby.com/api/`  
**Author:** Md. Rabby Islam

> **সব live data MySQL থেকে আসবে। Browser / localStorage-এ কোনো data থাকবে না।**
> Admin panel, agent, product, order, cashbook — সব server MySQL-এ।

## Hostinger Git Deploy
Repo root-ই deployable: `index.php`, `.htaccess`, `api/`, `assets/`, `includes/` root-এ আছে।
Hostinger Git deploy এই repo `priyodeal.smrabby.com`-এর document root-এ deploy করবে।

⚠️ **`config.php` Git-এ নেই (`.gitignore`-এ আছে)।** Server-এ একবার `config.php` বসালে
পরের Git deploy সেটা overwrite/delete করবে না, কারণ file-টা repo-তে tracked না।
DB password কখনো Git / chat-এ দেবেন না — শুধু server-এর `config.php`-তে।

## Setup (Bangla)
1. Hostinger hPanel → **MySQL Databases** → নতুন database + user তৈরি করুন, password নিজে ঠিক করে রাখুন।
2. Git deploy হয়ে গেলে File Manager-এ document root-এ যান।
3. `config.sample.php` copy করে **`config.php`** বানান, ভিতরে DB host (`localhost`), DB name, DB user, DB password বসান। Save করুন।
4. Browser-এ খুলুন: **https://priyodeal.smrabby.com/install.php**
   - নাম, admin email, নিজের ঠিক করা admin password (কমপক্ষে 8 character) দিয়ে Install করুন।
   - এতে MySQL table (`schema.sql`) auto তৈরি + প্রথম admin তৈরি হবে। কোনো default password নেই।
   - Install একবারই চলবে, তারপর lock হয়ে যাবে।
5. **install.php file-টা delete করে দিন** (security).
6. Login: https://priyodeal.smrabby.com/login.php

বিকল্প: phpMyAdmin থেকে `schema.sql` import করেও table বানানো যায়, তারপর install.php দিয়ে admin তৈরি।

## Admin Panel
- Login (session + CSRF, password_hash)
- Dashboard: agent/product/order/sales/cash — সব MySQL live count
- Agents: app থেকে register করা agent Approve / Block / Pending
- Products: add/edit/delete, price/stock/SKU (BDT ৳)
- Orders: status pending → confirmed → delivered / cancelled
- Cashbook: income/expense entry
- Reports: শেষ ৩০ দিনের বিক্রি + low stock
- Settings: site name, WhatsApp, email
- Mobile responsive, Bangla UI, PriyoDeal blue `#0047AB` / orange `#FF7300`

## API (Flutter app-এর জন্য)
Base: `https://priyodeal.smrabby.com/api/`

| Method | Route | কাজ |
|---|---|---|
| GET | `/api/health` | Server + MySQL check |
| POST | `/api/register` | `{name,mobile,email,password,shop_name}` → pending agent |
| POST | `/api/login` | `{mobile,password}` → Bearer token (90 দিন) |
| GET | `/api/profile` | Token দিয়ে agent profile |
| GET | `/api/products` | Active product list (MySQL) |
| GET | `/api/dashboard` | Agent-এর order/sales/due summary |
| GET | `/api/orders` | Agent-এর order list |
| POST | `/api/orders` | `{items:[{product_id,qty}],paid,payment_method,customer_name}` → stock auto কমবে |
| GET/POST | `/api/cashbook` | Cashbook list / entry |
| POST | `/api/logout` | Token delete |

Auth header: `Authorization: Bearer <token>`

Agent register করলে status `pending` থাকবে — Admin panel থেকে **Approve** না করলে login হবে না।

## Security
- PDO prepared statements, `password_hash`, session httponly + SameSite, CSRF token
- API token DB-তে hash (`sha256`) করে রাখা, plain token শুধু login response-এ
- `config.php`, `schema.sql`, `install.lock` web থেকে blocked (`.htaccess`)
- `config.php` / `.env` Git-এ কখনো যাবে না

## Files
```
index.php        Admin panel (dashboard/agents/products/orders/cashbook/reports/settings)
login.php        Admin login
install.php      One-time setup (table + first admin, then locks)
api/index.php    JSON API for Flutter app
includes/        db.php (PDO), auth.php (session/CSRF), layout.php
assets/          style.css, logo.jpg
schema.sql       MySQL schema
config.sample.php  Copy to config.php on server only
.htaccess        API routing + sensitive file block
```
