<?php
/* PriyoDeal Super Admin engine: auto-migration + generic CRUD modules.
   Doc: প্রিয়ডিল এডমিন প্যানেল (21 sections). Tables are created on first
   admin load (CREATE TABLE IF NOT EXISTS) so live needs no phpMyAdmin.
   Same MySQL as APK API -> admin data APK-te, APK data admin-e. */
declare(strict_types=1);
if (!function_exists('pd_has_col')) {
  function pd_has_col(PDO $pdo, string $table, string $col): bool {
    try { $st=$pdo->prepare("SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=?");
      $st->execute([$table,$col]); return (int)$st->fetchColumn()>0; } catch (Throwable $ex) { return false; }
  }
}

function pd_super_schema(PDO $pdo): void {
  static $done = false; if ($done) return; $done = true;
  $sql = [
  "CREATE TABLE IF NOT EXISTS bookings(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    type ENUM('doctor','hotel','tour','vehicle','property','event','service') NOT NULL DEFAULT 'service',
    agent_id INT UNSIGNED NULL, customer_name VARCHAR(160) NULL, customer_mobile VARCHAR(30) NULL,
    title VARCHAR(190) NULL, slot_at DATETIME NULL, total DECIMAL(12,2) NOT NULL DEFAULT 0,
    paid DECIMAL(12,2) NOT NULL DEFAULT 0, commission DECIMAL(12,2) NOT NULL DEFAULT 0,
    status ENUM('pending','confirmed','cancelled','completed','refunded') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_bk(type,status)) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS properties(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    landlord_name VARCHAR(160) NULL, landlord_mobile VARCHAR(30) NULL, tenant_name VARCHAR(160) NULL,
    title VARCHAR(190) NOT NULL, category VARCHAR(80) NULL, address TEXT NULL,
    rent DECIMAL(12,2) NOT NULL DEFAULT 0, advance DECIMAL(12,2) NOT NULL DEFAULT 0,
    available_from DATE NULL, image_url VARCHAR(500) NULL,
    status ENUM('pending','approved','booked','inactive') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS to_let_listings(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(190) NOT NULL, category VARCHAR(80) NULL, owner_name VARCHAR(160) NULL,
    owner_mobile VARCHAR(30) NULL, address TEXT NULL, area VARCHAR(160) NULL,
    rooms INT NULL, rent DECIMAL(12,2) NOT NULL DEFAULT 0, advance DECIMAL(12,2) NOT NULL DEFAULT 0,
    available_from DATE NULL, image_url VARCHAR(500) NULL,
    status ENUM('pending','approved','booked','inactive') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS house_rent_listings(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(190) NOT NULL, category VARCHAR(80) NULL, landlord_name VARCHAR(160) NULL,
    landlord_mobile VARCHAR(30) NULL, tenant_name VARCHAR(160) NULL, address TEXT NULL, area VARCHAR(160) NULL,
    rooms INT NULL, rent DECIMAL(12,2) NOT NULL DEFAULT 0, advance DECIMAL(12,2) NOT NULL DEFAULT 0,
    available_from DATE NULL, image_url VARCHAR(500) NULL,
    status ENUM('pending','approved','booked','inactive') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS tour_packages(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(190) NOT NULL, destination VARCHAR(160) NULL, agency VARCHAR(160) NULL,
    vehicle VARCHAR(120) NULL, guide VARCHAR(120) NULL, seats_total INT NOT NULL DEFAULT 0,
    seats_booked INT NOT NULL DEFAULT 0, price DECIMAL(12,2) NOT NULL DEFAULT 0,
    commission DECIMAL(12,2) NOT NULL DEFAULT 0, starts_at DATETIME NULL, image_url VARCHAR(500) NULL,
    status ENUM('active','inactive','full') NOT NULL DEFAULT 'active',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS referrals(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NOT NULL, referred_agent_id INT UNSIGNED NOT NULL,
    level TINYINT NOT NULL DEFAULT 1, code VARCHAR(40) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_ref(agent_id,referred_agent_id,level)) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS commissions(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NULL, source_type VARCHAR(40) NULL, source_id INT UNSIGNED NULL,
    level TINYINT NOT NULL DEFAULT 1, amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    status ENUM('pending','approved','paid','rejected') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_comm(agent_id,status)) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS withdrawals(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NULL, amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    method VARCHAR(40) NULL, account_no VARCHAR(80) NULL,
    status ENUM('pending','approved','paid','rejected') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS delivery_partners(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(120) NOT NULL, mobile VARCHAR(30) NULL, zone VARCHAR(120) NULL,
    charge DECIMAL(12,2) NOT NULL DEFAULT 0,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS delivery_assignments(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    order_id INT UNSIGNED NULL, partner_id INT UNSIGNED NULL, pickup_address TEXT NULL,
    delivery_address TEXT NULL, charge DECIMAL(12,2) NOT NULL DEFAULT 0,
    tracking_code VARCHAR(60) NULL,
    status ENUM('assigned','picked','on_the_way','delivered','returned') NOT NULL DEFAULT 'assigned',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS coupons(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(60) NOT NULL UNIQUE, discount_type ENUM('percent','fixed') NOT NULL DEFAULT 'percent',
    discount_value DECIMAL(12,2) NOT NULL DEFAULT 0, min_order DECIMAL(12,2) NOT NULL DEFAULT 0,
    starts_at DATETIME NULL, ends_at DATETIME NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS banners(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(190) NULL, image_url VARCHAR(500) NULL, link_url VARCHAR(500) NULL,
    placement VARCHAR(60) NOT NULL DEFAULT 'home', `sort` INT NOT NULL DEFAULT 0,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS campaigns(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(190) NOT NULL, channel ENUM('push','sms','email','referral','ad') NOT NULL DEFAULT 'push',
    message TEXT NULL, target VARCHAR(120) NULL, scheduled_at DATETIME NULL,
    status ENUM('draft','scheduled','sent','inactive') NOT NULL DEFAULT 'draft',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS support_tickets(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NULL, customer_name VARCHAR(160) NULL, customer_mobile VARCHAR(30) NULL,
    subject VARCHAR(190) NOT NULL, message TEXT NULL,
    type ENUM('complaint','question','refund','dispute','merchant','feedback','other') NOT NULL DEFAULT 'other',
    status ENUM('open','pending','resolved','closed') NOT NULL DEFAULT 'open',
    reply TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS faqs(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    question VARCHAR(255) NOT NULL, answer TEXT NULL, `sort` INT NOT NULL DEFAULT 0,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS cms_pages(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    slug VARCHAR(80) NOT NULL UNIQUE, title VARCHAR(190) NOT NULL, body TEXT NULL,
    status ENUM('published','draft') NOT NULL DEFAULT 'published',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS branches(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(160) NOT NULL, address TEXT NULL, mobile VARCHAR(30) NULL, manager VARCHAR(120) NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS attendance(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    staff_id INT UNSIGNED NULL, staff_name VARCHAR(120) NULL, entry_date DATE NOT NULL,
    check_in TIME NULL, check_out TIME NULL,
    status ENUM('present','absent','leave','late') NOT NULL DEFAULT 'present',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS salary_payments(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    staff_id INT UNSIGNED NULL, staff_name VARCHAR(120) NULL, month VARCHAR(7) NULL,
    amount DECIMAL(12,2) NOT NULL DEFAULT 0, method VARCHAR(40) NULL,
    status ENUM('pending','paid') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS ledger_entries(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    entry_date DATE NOT NULL, account_name VARCHAR(160) NOT NULL,
    voucher_type ENUM('journal','debit','credit','payment','receipt') NOT NULL DEFAULT 'journal',
    debit DECIMAL(12,2) NOT NULL DEFAULT 0, credit DECIMAL(12,2) NOT NULL DEFAULT 0,
    vat DECIMAL(12,2) NOT NULL DEFAULT 0, tax DECIMAL(12,2) NOT NULL DEFAULT 0,
    ref_type VARCHAR(40) NULL, ref_id INT UNSIGNED NULL, note TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX idx_led(entry_date)) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS payment_transactions(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NULL, order_id INT UNSIGNED NULL,
    method ENUM('bkash','nagad','rocket','bank','cod','card','other') NOT NULL DEFAULT 'bkash',
    trx_id VARCHAR(80) NULL, amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    type ENUM('customer_payment','merchant_payment','refund','settlement','withdrawal') NOT NULL DEFAULT 'customer_payment',
    status ENUM('pending','verified','failed','refunded') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS product_reviews(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    product_id INT UNSIGNED NULL, agent_id INT UNSIGNED NULL, customer_name VARCHAR(160) NULL,
    rating TINYINT NOT NULL DEFAULT 5, review TEXT NULL,
    status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS kyc_documents(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NULL, doc_type VARCHAR(60) NULL, doc_no VARCHAR(80) NULL,
    file_url VARCHAR(500) NULL,
    status ENUM('pending','verified','rejected') NOT NULL DEFAULT 'pending',
    note TEXT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS doctors(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(160) NOT NULL, specialty VARCHAR(120) NULL, chamber VARCHAR(190) NULL,
    mobile VARCHAR(30) NULL, fee DECIMAL(12,2) NOT NULL DEFAULT 0, slot_info VARCHAR(190) NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS partner_applications(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NULL, business_name VARCHAR(190) NULL, business_type VARCHAR(120) NULL,
    owner_name VARCHAR(160) NULL, phone_1 VARCHAR(40) NULL, phone_2 VARCHAR(40) NULL, email VARCHAR(160) NULL,
    division VARCHAR(80) NULL, district VARCHAR(80) NULL, upazila VARCHAR(80) NULL, address TEXT NULL,
    website VARCHAR(190) NULL, bank_account VARCHAR(120) NULL, merchant_number VARCHAR(80) NULL,
    trade_license_no VARCHAR(80) NULL, tin_number VARCHAR(80) NULL, bin_number VARCHAR(80) NULL,
    description TEXT NULL, payload JSON NULL,
    status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS notifications(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(190) NOT NULL, message TEXT NULL,
    channel ENUM('push','sms','email','in_app') NOT NULL DEFAULT 'push',
    target ENUM('all','users','merchants','couriers') NOT NULL DEFAULT 'all',
    status ENUM('draft','sent','inactive') NOT NULL DEFAULT 'draft',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS payment_methods(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(80) NOT NULL, provider VARCHAR(80) NULL, account_no VARCHAR(80) NULL,
    instruction TEXT NULL, charge_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS departments(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(120) NOT NULL, designation VARCHAR(120) NULL, note TEXT NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS chart_accounts(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(30) NULL, name VARCHAR(160) NOT NULL,
    type ENUM('asset','liability','income','expense','equity') NOT NULL DEFAULT 'income',
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS admin_api_keys(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    label VARCHAR(120) NOT NULL, key_hash CHAR(64) NOT NULL, last_used_at DATETIME NULL,
    status ENUM('active','revoked') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  "CREATE TABLE IF NOT EXISTS admin_roles(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(80) NOT NULL UNIQUE, label VARCHAR(120) NOT NULL, permissions TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB",
  ];
  foreach ($sql as $s) { try { $pdo->exec($s); } catch (Throwable $ex) {} }
  // Additive columns on existing tables (APK sync fields).
  $cols = [
    ['products','featured',"TINYINT(1) NOT NULL DEFAULT 0"],
    ['products','discount_price',"DECIMAL(12,2) NULL"],
    ['agents','kyc_status',"VARCHAR(20) NOT NULL DEFAULT 'pending'"],
    ['agents','referral_code',"VARCHAR(40) NULL"],
    ['agents','referred_by',"INT UNSIGNED NULL"],
    ['agents','commission_rate',"DECIMAL(5,2) NOT NULL DEFAULT 0"],
    ['staff','department',"VARCHAR(80) NULL"],
    ['staff','designation',"VARCHAR(80) NULL"],
    ['staff','branch_id',"INT UNSIGNED NULL"],['admins','totp_secret',"VARCHAR(64) NULL"],['admins','totp_enabled',"TINYINT(1) NOT NULL DEFAULT 0"],
  ];
  foreach ($cols as [$t,$c,$def]) {
    if (!pd_has_col($pdo,$t,$c)) { try { $pdo->exec("ALTER TABLE `$t` ADD COLUMN `$c` $def"); } catch (Throwable $ex) {} }
  }
  // Wider order statuses (doc section 5), keeps old values.
  try { $pdo->exec("ALTER TABLE orders MODIFY status ENUM('pending','confirmed','processing','ready','shipped','delivered','cancelled','returned','exchanged','refunded') NOT NULL DEFAULT 'pending'"); } catch (Throwable $ex) {}
  // Seed roles (doc section 19) + CMS pages (section 15), insert-ignore.
  $roles = [
    ['super_admin','Super Admin','view,add,edit,delete,approve,reject,export,print,payment_approve,refund_approve'],
    ['admin','Admin','view,add,edit,approve,reject,export,print'],
    ['manager','Manager','view,add,edit,approve,export'],
    ['accounts_manager','Accounts Manager','view,add,edit,export,print,payment_approve'],
    ['sales_manager','Sales Manager','view,add,edit,approve,export'],
    ['booking_manager','Booking Manager','view,add,edit,approve,export'],
    ['merchant_manager','Merchant Manager','view,add,edit,approve,reject,export'],
    ['marketing_manager','Marketing Manager','view,add,edit,export'],
    ['support_manager','Support Manager','view,add,edit,approve,export'],
    ['auditor','Auditor','view,export,print'],
  ];
  try {
    $st = $pdo->prepare("INSERT IGNORE INTO admin_roles(name,label,permissions) VALUES(?,?,?)");
    foreach ($roles as $r) $st->execute($r);
    $st = $pdo->prepare("INSERT IGNORE INTO cms_pages(slug,title,body) VALUES(?,?,?)");
    foreach ([['about','About Us',''],['contact','Contact Us',''],['privacy','Privacy Policy',''],
      ['terms','Terms & Conditions',''],['return-refund','Return & Refund Policy',''],
      ['delivery-policy','Delivery Policy',''],['merchant-agreement','Merchant Agreement',''],
      ['referral-policy','Referral Policy','']] as $p) $st->execute($p);
    // Policy bodies (30 Dec 2026): seed from policies.json only where the
    // admin has not written anything yet, so admin edits are never overwritten.
    $polFile = __DIR__ . '/policies.json';
    if (is_file($polFile)) {
      $pol = json_decode((string)file_get_contents($polFile), true);
      $up = $pdo->prepare("UPDATE cms_pages SET title=?, body=? WHERE slug=? AND (body IS NULL OR TRIM(body)='')");
      foreach (($pol['policies'] ?? []) as $row) {
        if (!empty($row['slug']) && !empty($row['body'])) {
          $up->execute([$row['title'] ?? $row['slug'], $row['body'], $row['slug']]);
        }
      }
    }
    $st = $pdo->prepare("INSERT IGNORE INTO settings(skey,svalue) VALUES(?,?)");
    foreach ([['referral_level1_percent','5'],['referral_level2_percent','3'],['referral_level3_percent','2'],
      ['merchant_commission_percent','10'],['vat_percent','0'],['tax_percent','0'],
      ['maintenance_mode','0'],['app_version','1.0.5'],['seo_title','PriyoDeal'],
      ['seo_description','PriyoDeal - Shop, Book, Save More'],['fraud_alert','1'],['cod_enabled','1'],['delivery_charge','60'],['homepage_sections','banner,featured,offers'],['sms_provider',''],['email_provider',''],['payment_gateway','manual'],['admin_ip_whitelist',''],['password_min_length','8']] as $s) $st->execute($s);
  } catch (Throwable $ex) {}
}

/** Generic CRUD module definitions. field: [label, type, options?] */
function pd_modules(): array {
  $st = fn(array $o) => ['Status','select',$o];
  return [
  'bookings'=>['table'=>'bookings','title'=>'Booking Management','fields'=>[
    'type'=>['Booking Type','select',['doctor','hotel','tour','vehicle','property','event','service']],
    'agent_id'=>['Merchant','fk','agents'],'customer_name'=>['Customer Name','text'],
    'customer_mobile'=>['Customer Mobile','text'],'title'=>['Title','text'],
    'slot_at'=>['Schedule / Slot','datetime'],'total'=>['Total ৳','number'],
    'paid'=>['Paid ৳','number'],'commission'=>['Commission ৳','number'],
    'status'=>$st(['pending','confirmed','cancelled','completed','refunded']),'note'=>['Note','textarea']]],
  'properties'=>['table'=>'properties','title'=>'Property Management','fields'=>[
    'title'=>['Property Title','text'],'category'=>['Category','select',['house','flat','commercial','land','other']],
    'landlord_name'=>['Landlord','text'],'landlord_mobile'=>['Landlord Mobile','text'],
    'tenant_name'=>['Tenant','text'],'address'=>['Address','textarea'],
    'rent'=>['Rent ৳','number'],'advance'=>['Advance ৳','number'],
    'available_from'=>['Available From','date'],'image_url'=>['Image','image'],
    'status'=>$st(['pending','approved','booked','inactive']),'note'=>['Note','textarea']]],
  'to_let_listings'=>['table'=>'to_let_listings','title'=>'To-let Management','fields'=>[
    'title'=>['To-let Title','text'],'category'=>['Category','select',['flat','house','room','mess','commercial','other']],
    'owner_name'=>['Owner','text'],'owner_mobile'=>['Owner Mobile','text'],
    'address'=>['Address','textarea'],'area'=>['Area','text'],'rooms'=>['Rooms','number'],
    'rent'=>['Rent ৳','number'],'advance'=>['Advance ৳','number'],
    'available_from'=>['Available From','date'],'image_url'=>['Image','image'],
    'status'=>$st(['pending','approved','booked','inactive']),'note'=>['Note','textarea']]],
  'house_rent_listings'=>['table'=>'house_rent_listings','title'=>'HouseRent Management','fields'=>[
    'title'=>['House Title','text'],'category'=>['Category','select',['house','flat','duplex','commercial','other']],
    'landlord_name'=>['Landlord','text'],'landlord_mobile'=>['Landlord Mobile','text'],
    'tenant_name'=>['Tenant','text'],'address'=>['Address','textarea'],'area'=>['Area','text'],'rooms'=>['Rooms','number'],
    'rent'=>['Rent ৳','number'],'advance'=>['Advance ৳','number'],
    'available_from'=>['Available From','date'],'image_url'=>['Image','image'],
    'status'=>$st(['pending','approved','booked','inactive']),'note'=>['Note','textarea']]],
  'tour_packages'=>['table'=>'tour_packages','title'=>'Tour & Travel','fields'=>[
    'title'=>['Package Title','text'],'destination'=>['Destination','text'],
    'agency'=>['Travel Agency','text'],'vehicle'=>['Vehicle (Bus/Car/Microbus)','text'],
    'guide'=>['Tour Guide','text'],'seats_total'=>['Total Seats','number'],
    'seats_booked'=>['Booked Seats','number'],'price'=>['Price ৳','number'],
    'commission'=>['Commission ৳','number'],'starts_at'=>['Tour Date','datetime'],
    'image_url'=>['Image','image'],'status'=>$st(['active','inactive','full']),'note'=>['Note','textarea']]],
  'referrals'=>['table'=>'referrals','title'=>'Referral Users (Level 1/2/3)','fields'=>[
    'agent_id'=>['Referrer User/Merchant','fk','agents'],'referred_agent_id'=>['Referred User/Merchant','fk','agents'],
    'level'=>['Level','select',['1','2','3']],'code'=>['Referral Code','text']]],
  'commissions'=>['table'=>'commissions','title'=>'Referral / Merchant Commission','fields'=>[
    'agent_id'=>['Merchant/User','fk','agents'],'source_type'=>['Source (order/booking/sale)','text'],
    'source_id'=>['Source ID','fk','orders'],'level'=>['Level','select',['1','2','3']],
    'amount'=>['Amount ৳','number'],'status'=>$st(['pending','approved','paid','rejected']),'note'=>['Note','textarea']]],
  'withdrawals'=>['table'=>'withdrawals','title'=>'Withdrawal Requests','fields'=>[
    'agent_id'=>['Merchant','fk','agents'],'amount'=>['Amount ৳','number'],
    'method'=>['Method','select',['bkash','nagad','rocket','bank']],
    'account_no'=>['Account No','text'],'status'=>$st(['pending','approved','paid','rejected']),'note'=>['Note','textarea']]],
  'delivery_partners'=>['table'=>'delivery_partners','title'=>'Delivery Partners','fields'=>[
    'name'=>['Name','text'],'mobile'=>['Mobile','text'],'zone'=>['Delivery Zone','text'],
    'charge'=>['Charge ৳','number'],'status'=>$st(['active','inactive'])]],
  'delivery_assignments'=>['table'=>'delivery_assignments','title'=>'Delivery Assignment & Tracking','fields'=>[
    'order_id'=>['Order ID','fk','orders'],'partner_id'=>['Partner ID','fk','delivery_partners'],
    'pickup_address'=>['Pickup Address','textarea'],'delivery_address'=>['Delivery Address','textarea'],
    'charge'=>['Charge ৳','number'],'tracking_code'=>['Tracking Code','text'],
    'status'=>$st(['assigned','picked','on_the_way','delivered','returned']),'note'=>['Note','textarea']]],
  'coupons'=>['table'=>'coupons','title'=>'Coupon Management','fields'=>[
    'code'=>['Coupon Code','text'],'discount_type'=>['Type','select',['percent','fixed']],
    'discount_value'=>['Discount Value','number'],'min_order'=>['Min Order ৳','number'],
    'starts_at'=>['Starts','datetime'],'ends_at'=>['Ends','datetime'],'status'=>$st(['active','inactive'])]],
  'banners'=>['table'=>'banners','title'=>'Banner / Slider','fields'=>[
    'title'=>['Title','text'],'image_url'=>['Image','image'],'link_url'=>['Link URL','text'],
    'placement'=>['Placement','select',['home','slider','offer','category']],
    'sort'=>['Sort','number'],'status'=>$st(['active','inactive'])]],
  'campaigns'=>['table'=>'campaigns','title'=>'Marketing Campaigns','fields'=>[
    'title'=>['Title','text'],'channel'=>['Channel','select',['push','sms','email','referral','ad']],
    'message'=>['Message','textarea'],'target'=>['Target','text'],
    'scheduled_at'=>['Schedule','datetime'],'status'=>$st(['draft','scheduled','sent','inactive'])]],
  'support_tickets'=>['table'=>'support_tickets','title'=>'Support Tickets / Complaints','fields'=>[
    'agent_id'=>['Merchant','fk','agents'],'customer_name'=>['Customer','text'],
    'customer_mobile'=>['Mobile','text'],'subject'=>['Subject','text'],
    'type'=>['Type','select',['complaint','question','refund','dispute','merchant','feedback','other']],
    'message'=>['Message','textarea'],'reply'=>['Reply','textarea'],
    'status'=>$st(['open','pending','resolved','closed'])]],
  'faqs'=>['table'=>'faqs','title'=>'FAQ Management','fields'=>[
    'question'=>['Question','text'],'answer'=>['Answer','textarea'],
    'sort'=>['Sort','number'],'status'=>$st(['active','inactive'])]],
  'cms_pages'=>['table'=>'cms_pages','title'=>'Website Pages (About/Policy/Terms)','fields'=>[
    'slug'=>['Slug','text'],'title'=>['Title','text'],'body'=>['Body','textarea'],
    'status'=>$st(['published','draft'])]],
  'branches'=>['table'=>'branches','title'=>'Branch Management','fields'=>[
    'name'=>['Branch Name','text'],'address'=>['Address','textarea'],'mobile'=>['Mobile','text'],
    'manager'=>['Manager','text'],'status'=>$st(['active','inactive'])]],
  'attendance'=>['table'=>'attendance','title'=>'Employee Attendance','fields'=>[
    'staff_id'=>['Staff ID','fk','staff'],'staff_name'=>['Staff Name','text'],
    'entry_date'=>['Date','date'],'check_in'=>['Check In','text'],'check_out'=>['Check Out','text'],
    'status'=>$st(['present','absent','leave','late']),'note'=>['Note','textarea']]],
  'salary_payments'=>['table'=>'salary_payments','title'=>'Employee Salary','fields'=>[
    'staff_id'=>['Staff ID','fk','staff'],'staff_name'=>['Staff Name','text'],'month'=>['Month (YYYY-MM)','text'],
    'amount'=>['Amount ৳','number'],'method'=>['Method','select',['cash','bkash','bank']],
    'status'=>$st(['pending','paid']),'note'=>['Note','textarea']]],
  'ledger_entries'=>['table'=>'ledger_entries','title'=>'Ledger / Journal / Voucher','fields'=>[
    'entry_date'=>['Date','date'],'account_name'=>['Account (Chart of Accounts)','text'],
    'voucher_type'=>['Voucher','select',['journal','debit','credit','payment','receipt']],
    'debit'=>['Debit ৳','number'],'credit'=>['Credit ৳','number'],
    'vat'=>['VAT ৳','number'],'tax'=>['Tax/TDS/VDS ৳','number'],
    'ref_type'=>['Ref Type','text'],'ref_id'=>['Ref ID','fk','orders'],'note'=>['Note','textarea']]],
  'payment_transactions'=>['table'=>'payment_transactions','title'=>'Payment Transactions','fields'=>[
    'agent_id'=>['Merchant/User','fk','agents'],'order_id'=>['Order ID','fk','orders'],
    'payer_type'=>['Payer Type','select',['customer','merchant','courier','admin','supplier']],'payer_id'=>['Payer ID','number'],
    'payee_type'=>['Payee Type','select',['customer','merchant','courier','admin','supplier']],'payee_id'=>['Payee ID','number'],
    'courier_id'=>['Courier','fk','delivery_partners'],'method'=>['Method','select',['bkash','nagad','rocket','bank','cod','card','other']],
    'trx_id'=>['TrxID','text'],'amount'=>['Amount ৳','number'],
    'type'=>['Type','select',['customer_payment','merchant_payment','refund','settlement','withdrawal']],
    'status'=>$st(['pending','verified','failed','refunded']),'note'=>['Note','textarea']]],
  'product_reviews'=>['table'=>'product_reviews','title'=>'Product Reviews','fields'=>[
    'product_id'=>['Product ID','fk','products'],'agent_id'=>['Merchant','fk','agents'],
    'customer_name'=>['Customer','text'],'rating'=>['Rating (1-5)','number'],
    'review'=>['Review','textarea'],'status'=>$st(['pending','approved','rejected'])]],
  'kyc_documents'=>['table'=>'kyc_documents','title'=>'KYC Verification Documents','fields'=>[
    'agent_id'=>['Merchant','fk','agents'],'doc_type'=>['Doc Type','select',['nid','trade_licence','passport','photo','other']],
    'doc_no'=>['Doc No','text'],'file_url'=>['File URL','text'],
    'status'=>$st(['pending','verified','rejected']),'note'=>['Note','textarea']]],
  'doctors'=>['table'=>'doctors','title'=>'Healthcare / Doctors','fields'=>[
    'name'=>['Doctor Name','text'],'specialty'=>['Specialty','text'],'chamber'=>['Chamber','text'],
    'mobile'=>['Mobile','text'],'fee'=>['Visit Fee ৳','number'],'slot_info'=>['Slot / Schedule','text'],
    'status'=>$st(['active','inactive'])]],
  'partner_applications'=>['table'=>'partner_applications','title'=>'Partner Applications','fields'=>[
    'business_name'=>['Business Name','text'],'business_type'=>['Business Type','text'],
    'owner_name'=>['Owner Name','text'],'phone_1'=>['Phone','text'],'email'=>['Email','text'],
    'district'=>['District','text'],'upazila'=>['Upazila','text'],'address'=>['Address','textarea'],
    'trade_license_no'=>['Trade License','text'],'description'=>['Description','textarea'],
    'status'=>$st(['pending','approved','rejected'])]],
  'notifications'=>['table'=>'notifications','title'=>'Notifications','fields'=>[
    'title'=>['Title','text'],'message'=>['Message','textarea'],
    'channel'=>['Channel','select',['push','sms','email','in_app']],
    'target'=>['Target','select',['all','users','merchants','couriers']],
    'status'=>$st(['draft','sent','inactive'])]],
  'payment_methods'=>['table'=>'payment_methods','title'=>'Payment Gateway / Methods','fields'=>[
    'name'=>['Method (bKash/Nagad/Rocket/Bank/COD)','text'],'provider'=>['Provider','text'],
    'account_no'=>['Account / Merchant No','text'],'instruction'=>['Instruction','textarea'],
    'charge_percent'=>['Charge %','number'],'status'=>$st(['active','inactive'])]],
  'departments'=>['table'=>'departments','title'=>'Departments & Designations','fields'=>[
    'name'=>['Department','text'],'designation'=>['Designation','text'],'note'=>['Note','textarea'],
    'status'=>$st(['active','inactive'])]],
  'chart_accounts'=>['table'=>'chart_accounts','title'=>'Chart of Accounts','fields'=>[
    'code'=>['Code','text'],'name'=>['Account Name','text'],
    'type'=>['Type','select',['asset','liability','income','expense','equity']],
    'status'=>$st(['active','inactive'])]],
  'admin_roles'=>['table'=>'admin_roles','title'=>'Roles & Permissions','fields'=>[
    'name'=>['Role Key','text'],'label'=>['Label','text'],
    'permissions'=>['Permissions (comma)','textarea']]],
  ];
}

