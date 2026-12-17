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
- ব্যবসার ধরন (`business-categories.php`): business category CRUD — name BN/EN, slug, icon, feature checkboxes (pos/inventory/purchase/cashbook/staff/online_store/expiry/batch/size/color/brand/shade/weight/barcode/supplier/reports), sort, status; delete = soft (inactive) if agents use it, hard only if unused
- Settings: site name, WhatsApp, email
- Mobile responsive, Bangla UI, PriyoDeal blue `#0047AB` / orange `#FF7300`

## API (Flutter app-এর জন্য)
Base: `https://priyodeal.smrabby.com/api/`

| Method | Route | কাজ |
|---|---|---|
| GET | `/api/health` | Server + MySQL check |
| GET | `/api/business-categories` | Public: active business categories (ব্যবসার ধরন) sorted, with `features` list — register picker-এর জন্য, token লাগে না |
| POST | `/api/register` | `{name,mobile,email,password,shop_name,business_category_id}` → pending agent; `business_category_id` না পাঠালে fallback `general` (পুরনো app-এর জন্য), পাঠালে active category হতে হবে |
| POST | `/api/login` | `{mobile,password}` → Bearer token (90 দিন) |
| GET | `/api/profile` | Token দিয়ে agent profile + `business_category_id` + `business_category{id,name_bn,name_en,slug,icon,features}` (login response-এও একই) |
| POST | `/api/profile/update` | `{name,mobile,email,shop_name,address,business_category_id}` নিজের profile update, ব্যবসার ধরনও বদলানো যায় (duplicate mobile/email = 409) |
| POST | `/api/forgot/request` | `{email}` → email-এ 6-digit OTP (10 min, ঘণ্টায় সর্বোচ্চ 3); email আছে কিনা জানা যাবে না |
| POST | `/api/forgot/verify` | `{email,otp}` OTP যাচাই (5 বার ভুল হলে বন্ধ) |
| POST | `/api/forgot/reset` | `{email,otp,password}` নতুন password; সব device logout |
| GET | `/api/products` | নিজের + global catalog product (`?mine=1` = শুধু নিজের); `is_own` flag থাকে |
| POST | `/api/products` | নিজের product যোগ |
| POST | `/api/products/update` / `/api/products/delete` | শুধু নিজের product edit / soft-delete |
| GET/POST | `/api/categories` | নিজের + global category list / নিজের category যোগ |
| GET/POST | `/api/purchases` | নিজের purchase; `{supplier_name,paid,items:[{product_id,qty,cost}]}` → নিজের product-এর stock বাড়বে, total/paid/due server হিসাব |
| GET/POST | `/api/staff` | নিজের staff list / যোগ |
| POST | `/api/staff/update` / `/api/staff/delete` | শুধু নিজের staff edit / soft-delete |
| GET | `/api/dashboard` | নিজের orders/sales/due/cash income-expense-balance/product/low-stock summary |
| GET | `/api/orders` | Agent-এর order list |
| POST | `/api/orders` | `{items:[{product_id,qty}],paid,discount,payment_method,customer_name}` → subtotal/discount/total/due/change server হিসাব, stock auto কমবে |
| GET/POST | `/api/cashbook` | নিজের cashbook list + income/expense/balance summary / entry |
| POST | `/api/logout` | Token delete |

**User-wise data:** প্রতিটি agent শুধু নিজের data দেখে/বদলায়। Admin-এর global catalog
(`agent_id` খালি product/category) সবাই দেখতে ও order-এ ব্যবহার করতে পারে, কিন্তু edit/delete পারে না।
নতুন column/table (`agent_id`, `password_resets` ইত্যাদি) API নিজেই runtime-এ তৈরি করে নেয় (idempotent migration) — আলাদা SQL চালাতে হবে না।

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
business-categories.php  Admin: ব্যবসার ধরন CRUD + feature toggles
login.php        Admin login
install.php      One-time setup (table + first admin, then locks)
api/index.php    JSON API for Flutter app
includes/        db.php (PDO), auth.php (session/CSRF), layout.php, business_categories.php (migration+seeds)
assets/          style.css, logo.jpg
schema.sql       MySQL schema
config.sample.php  Copy to config.php on server only
.htaccess        API routing + sensitive file block
```
