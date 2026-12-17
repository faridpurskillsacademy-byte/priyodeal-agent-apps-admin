<?php
declare(strict_types=1);
// PriyoDeal API — base https://priyodeal.smrabby.com/api/
// ALL data from MySQL. No browser/local storage.
// User-wise scoping: every agent sees/edits only own data, plus the shared
// global catalog (products/categories with agent_id IS NULL, read-only for agents).
require_once dirname(__DIR__).'/includes/db.php';
require_once dirname(__DIR__).'/includes/business_categories.php';
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
if ($_SERVER['REQUEST_METHOD']==='OPTIONS') exit;

class ApiException extends Exception {
  public int $http;
  public function __construct(string $msg, int $http = 422) { parent::__construct($msg); $this->http = $http; }
}
function out($data, int $code = 200): void { http_response_code($code); echo json_encode($data, JSON_UNESCAPED_UNICODE); exit; }
function fail(string $msg, int $code = 422): void { throw new ApiException($msg, $code); }
function body(): array { $j = json_decode(file_get_contents('php://input'), true); return is_array($j) ? $j : $_POST; }
function money($v): float { return round((float)$v, 2); }
function req_num(array $in, string $key, float $min = 0): float {
  if (!isset($in[$key]) || !is_numeric($in[$key])) fail("$key must be a number");
  $v = (float)$in[$key]; if ($v < $min) fail("$key must be >= $min"); return $v;
}
function opt_num(array $in, string $key, float $default = 0, float $min = 0): float {
  if (!isset($in[$key]) || $in[$key] === '') return $default;
  return req_num($in, $key, $min);
}

/* ---------- Runtime migrations (idempotent, safe to run every request) ---------- */
function ensure_migrations(PDO $pdo): void {
  $pdo->exec("CREATE TABLE IF NOT EXISTS password_resets(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    agent_id INT UNSIGNED NOT NULL, email VARCHAR(190) NOT NULL,
    otp_hash CHAR(64) NOT NULL, attempts INT NOT NULL DEFAULT 0,
    expires_at DATETIME NOT NULL, used_at DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_pr_email_created(email, created_at), INDEX idx_pr_agent(agent_id),
    CONSTRAINT fk_pr_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  $pdo->exec("CREATE TABLE IF NOT EXISTS purchase_items(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    purchase_id INT UNSIGNED NOT NULL, product_id INT UNSIGNED NULL,
    product_name VARCHAR(190) NOT NULL, qty DECIMAL(10,2) NOT NULL DEFAULT 1,
    cost DECIMAL(12,2) NOT NULL DEFAULT 0, subtotal DECIMAL(12,2) NOT NULL DEFAULT 0,
    INDEX idx_pi_purchase(purchase_id),
    CONSTRAINT fk_pi_purchase FOREIGN KEY(purchase_id) REFERENCES purchases(id) ON DELETE CASCADE,
    CONSTRAINT fk_pi_prod FOREIGN KEY(product_id) REFERENCES products(id) ON DELETE SET NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");

  // Columns to add if missing: table => [column => definition]
  $want = [
    'products'   => ['agent_id' => 'INT UNSIGNED NULL'],
    'categories' => ['agent_id' => 'INT UNSIGNED NULL'],
    'purchases'  => ['agent_id' => 'INT UNSIGNED NULL', 'due' => 'DECIMAL(12,2) NOT NULL DEFAULT 0'],
    'orders'     => ['subtotal' => 'DECIMAL(12,2) NOT NULL DEFAULT 0', 'discount' => 'DECIMAL(12,2) NOT NULL DEFAULT 0'],
  ];
  $have = [];
  $q = $pdo->query("SELECT TABLE_NAME t, COLUMN_NAME c FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN ('products','categories','purchases','orders')");
  foreach ($q->fetchAll() as $r) $have[$r['t']][$r['c']] = true;
  foreach ($want as $table => $cols) {
    foreach ($cols as $col => $def) {
      if (empty($have[$table][$col])) $pdo->exec("ALTER TABLE `$table` ADD COLUMN `$col` $def");
    }
  }
  // Indexes for agent scoping (add if missing).
  $idx = [];
  $q = $pdo->query("SELECT TABLE_NAME t, INDEX_NAME i, COLUMN_NAME c, NON_UNIQUE nu FROM information_schema.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN ('products','categories','purchases','orders','cashbook','staff')");
  foreach ($q->fetchAll() as $r) $idx[$r['t']][$r['i']][] = $r;
  foreach (['products','categories','purchases'] as $table) {
    if (empty($idx[$table]['idx_'.$table.'_agent'])) {
      $pdo->exec("ALTER TABLE `$table` ADD INDEX `idx_{$table}_agent` (agent_id)");
    }
  }
  // SKU must be unique per agent, not globally (two agents may use the same SKU).
  if (!empty($idx['products'])) {
    foreach ($idx['products'] as $name => $cols) {
      if ($name === 'PRIMARY' || $name === 'uq_prod_agent_sku') continue;
      if (count($cols) === 1 && $cols[0]['c'] === 'sku' && (int)$cols[0]['nu'] === 0
          && preg_match('/^[A-Za-z0-9_]+$/', $name)) {
        $pdo->exec("ALTER TABLE products DROP INDEX `$name`");
      }
    }
    if (empty($idx['products']['uq_prod_agent_sku'])) {
      $pdo->exec("ALTER TABLE products ADD UNIQUE INDEX uq_prod_agent_sku (agent_id, sku)");
    }
  }
  // Business categories table/column/seeds + default existing agents to general.
  ensure_business_categories($pdo);
}

function agent_auth(): array {
  $h = $_SERVER['HTTP_AUTHORIZATION'] ?? '';
  if (!preg_match('/Bearer\s+(.+)/i', $h, $m)) out(['ok'=>false,'error'=>'Token required'], 401);
  $st = db()->prepare("SELECT a.* FROM api_tokens t JOIN agents a ON a.id=t.agent_id
    WHERE t.token_hash=? AND a.status='active' AND (t.expires_at IS NULL OR t.expires_at>NOW()) LIMIT 1");
  $st->execute([hash('sha256', trim($m[1]))]); $a = $st->fetch();
  if (!$a) out(['ok'=>false,'error'=>'Invalid/expired token or agent not approved'], 401);
  $a['id'] = (int)$a['id']; unset($a['password_hash']); return $a;
}
function fresh_agent(PDO $pdo, int $id): array {
  $st = $pdo->prepare("SELECT a.id,a.name,a.mobile,a.email,a.shop_name,a.address,a.status,
      a.business_category_id,a.created_at,a.updated_at,
      bc.name_bn bc_name_bn,bc.name_en bc_name_en,bc.slug bc_slug,bc.icon bc_icon,
      bc.features bc_features,bc.`sort` bc_sort,bc.status bc_status
    FROM agents a LEFT JOIN business_categories bc ON bc.id = a.business_category_id
    WHERE a.id=?");
  $st->execute([$id]); $a = $st->fetch(); $a['id'] = (int)$a['id'];
  $a['business_category_id'] = $a['business_category_id'] === null ? null : (int)$a['business_category_id'];
  $a['business_category'] = $a['bc_slug'] === null ? null : bc_format([
    'id' => $a['business_category_id'], 'name_bn' => $a['bc_name_bn'],
    'name_en' => $a['bc_name_en'], 'slug' => $a['bc_slug'], 'icon' => $a['bc_icon'],
    'features' => $a['bc_features'], 'sort' => $a['bc_sort'], 'status' => $a['bc_status'],
  ]);
  unset($a['bc_name_bn'],$a['bc_name_en'],$a['bc_slug'],$a['bc_icon'],
        $a['bc_features'],$a['bc_sort'],$a['bc_status']);
  return $a;
}
/**
 * Resolve business_category_id from request input.
 * Missing/empty -> fallback "general" (backward compat for old app builds
 * that do not send a category yet). Provided -> must exist and be active.
 */
function resolve_business_category_id(PDO $pdo, array $in): ?int {
  if (!array_key_exists('business_category_id', $in)
      || $in['business_category_id'] === null || $in['business_category_id'] === '') {
    return bc_general_id($pdo);
  }
  if (!is_numeric($in['business_category_id']) || (int)$in['business_category_id'] <= 0) {
    fail('business_category_id must be a valid category id');
  }
  $st = $pdo->prepare("SELECT id FROM business_categories WHERE id=? AND status='active'");
  $st->execute([(int)$in['business_category_id']]);
  if (!$st->fetch()) fail('Business category not found');
  return (int)$in['business_category_id'];
}
/** Category must be own or global; returns id or null. */
function valid_category(PDO $pdo, $cid, int $agentId): ?int {
  if ($cid === null || $cid === '' || (int)$cid === 0) return null;
  $st = $pdo->prepare("SELECT id FROM categories WHERE id=? AND status='active' AND (agent_id=? OR agent_id IS NULL)");
  $st->execute([(int)$cid, $agentId]);
  if (!$st->fetch()) fail('Category not found');
  return (int)$cid;
}

$route = trim($_GET['route'] ?? '', '/');
if ($route === '') { // direct /api/index.php?route=login or path info fallback
  $uri = parse_url($_SERVER['REQUEST_URI'] ?? '', PHP_URL_PATH);
  $pos = strpos($uri, '/api/'); if ($pos !== false) $route = trim(substr($uri, $pos + 5), '/');
}
$method = $_SERVER['REQUEST_METHOD'];

try {
  $pdo = db(); $in = body();
  ensure_migrations($pdo);

  if ($route === '' || $route === 'health') {
    out(['ok'=>true,'service'=>'PriyoDeal API','database'=>'MySQL','time'=>date('c')]);
  }

  /* ---------------- Business categories (public, for register picker) ---------------- */
  if (($route === 'business-categories' || $route === 'business_categories') && $method === 'GET') {
    $rows = $pdo->query("SELECT id,name_bn,name_en,slug,icon,features,`sort`,status
      FROM business_categories WHERE status='active' ORDER BY `sort` ASC, id ASC")->fetchAll();
    out(['ok'=>true,'business_categories'=>array_map('bc_format', $rows)]);
  }

  /* ---------------- Auth ---------------- */
  if ($route === 'register' && $method === 'POST') {
    $name = trim($in['name'] ?? ''); $mobile = trim($in['mobile'] ?? '');
    $email = trim($in['email'] ?? '') ?: null; $pass = (string)($in['password'] ?? '');
    if (!$name || !$mobile || strlen($pass) < 6) fail('name, mobile, password (min 6) required');
    if ($email !== null && !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Valid email required');
    $st = $pdo->prepare("SELECT mobile, email FROM agents WHERE mobile=? OR (email IS NOT NULL AND email=?) LIMIT 1");
    $st->execute([$mobile, $email]); $dup = $st->fetch();
    if ($dup) {
      fail($dup['mobile'] === $mobile
        ? 'This mobile number is already registered. Please login.'
        : 'This email is already registered. Please login.', 409);
    }
    $bcId = resolve_business_category_id($pdo, $in);
    $pdo->prepare("INSERT INTO agents(name,mobile,email,password_hash,shop_name,address,business_category_id,status) VALUES(?,?,?,?,?,?,?,'pending')")
      ->execute([$name, $mobile, $email, password_hash($pass, PASSWORD_DEFAULT),
                 trim($in['shop_name'] ?? '') ?: null, trim($in['address'] ?? '') ?: null, $bcId]);
    $agentId = (int)$pdo->lastInsertId();
    out(['ok'=>true,'message'=>'Registration received. Admin approval pending.','agent_id'=>$agentId,
         'business_category_id'=>$bcId,
         'business_category'=>fresh_agent($pdo, $agentId)['business_category']], 201);
  }

  if ($route === 'login' && $method === 'POST') {
    $id = trim($in['mobile'] ?? $in['email'] ?? $in['identifier'] ?? '');
    $pass = (string)($in['password'] ?? '');
    if (!$id || !$pass) fail('mobile/email and password required');
    $st = $pdo->prepare("SELECT * FROM agents WHERE mobile=? OR email=? LIMIT 1");
    $st->execute([$id, $id]); $a = $st->fetch();
    if (!$a || !password_verify($pass, $a['password_hash'])) {
      out(['ok'=>false,'error'=>'Mobile/email or password wrong'], 401);
    }
    if ($a['status'] === 'pending') {
      out(['ok'=>false,'status'=>'pending','error'=>'Your account is pending admin approval. Please wait for approval, then login.'], 403);
    }
    if ($a['status'] === 'blocked') {
      out(['ok'=>false,'status'=>'blocked','error'=>'Your account is blocked. Please contact PriyoDeal support.'], 403);
    }
    $token = bin2hex(random_bytes(32));
    $pdo->prepare("INSERT INTO api_tokens(agent_id,token_hash,device,expires_at) VALUES(?,?,?,DATE_ADD(NOW(),INTERVAL 90 DAY))")
      ->execute([$a['id'], hash('sha256', $token), trim($in['device'] ?? '') ?: null]);
    out(['ok'=>true,'token'=>$token,'agent'=>fresh_agent($pdo, (int)$a['id'])]);
  }

  if ($route === 'profile' && $method === 'GET') { $a = agent_auth(); out(['ok'=>true,'agent'=>fresh_agent($pdo, $a['id'])]); }

  if ($route === 'profile/update' && $method === 'POST') {
    $a = agent_auth(); $sets = []; $vals = [];
    if (array_key_exists('name', $in)) {
      $v = trim((string)$in['name']); if (!$v) fail('name required'); $sets[] = 'name=?'; $vals[] = $v;
    }
    if (array_key_exists('mobile', $in)) {
      $v = trim((string)$in['mobile']); if (!$v) fail('mobile required');
      $st = $pdo->prepare("SELECT id FROM agents WHERE mobile=? AND id<>?"); $st->execute([$v, $a['id']]);
      if ($st->fetch()) fail('This mobile number is already used by another account.', 409);
      $sets[] = 'mobile=?'; $vals[] = $v;
    }
    if (array_key_exists('email', $in)) {
      $v = trim((string)$in['email']) ?: null;
      if ($v !== null && !filter_var($v, FILTER_VALIDATE_EMAIL)) fail('Valid email required');
      if ($v !== null) {
        $st = $pdo->prepare("SELECT id FROM agents WHERE email=? AND id<>?"); $st->execute([$v, $a['id']]);
        if ($st->fetch()) fail('This email is already used by another account.', 409);
      }
      $sets[] = 'email=?'; $vals[] = $v;
    }
    if (array_key_exists('shop_name', $in)) { $sets[] = 'shop_name=?'; $vals[] = trim((string)$in['shop_name']) ?: null; }
    if (array_key_exists('address', $in))   { $sets[] = 'address=?';   $vals[] = trim((string)$in['address']) ?: null; }
    if (array_key_exists('business_category_id', $in)) {
      $sets[] = 'business_category_id=?'; $vals[] = resolve_business_category_id($pdo, $in);
    }
    if (!$sets) fail('Nothing to update');
    $vals[] = $a['id'];
    $pdo->prepare("UPDATE agents SET ".implode(',', $sets)." WHERE id=?")->execute($vals);
    out(['ok'=>true,'agent'=>fresh_agent($pdo, $a['id'])]);
  }

  if ($route === 'logout' && $method === 'POST') {
    agent_auth(); preg_match('/Bearer\s+(.+)/i', $_SERVER['HTTP_AUTHORIZATION'], $m);
    $pdo->prepare("DELETE FROM api_tokens WHERE token_hash=?")->execute([hash('sha256', trim($m[1]))]);
    out(['ok'=>true,'message'=>'Logged out']);
  }

  /* ---------------- Forgot password (OTP by email) ---------------- */
  if ($route === 'forgot/request' && $method === 'POST') {
    // Generic response always — never reveal whether the email exists.
    $generic = ['ok'=>true,'message'=>'If an active account exists with this email, a 6-digit OTP has been sent. It is valid for 10 minutes.'];
    $email = strtolower(trim((string)($in['email'] ?? '')));
    if (!$email || !filter_var($email, FILTER_VALIDATE_EMAIL)) out($generic);
    $st = $pdo->prepare("SELECT id,name,email FROM agents WHERE email=? AND status='active' LIMIT 1");
    $st->execute([$email]); $a = $st->fetch();
    if (!$a) out($generic);
    $st = $pdo->prepare("SELECT COUNT(*) c FROM password_resets WHERE email=? AND created_at >= DATE_SUB(NOW(), INTERVAL 1 HOUR)");
    $st->execute([$email]);
    if ((int)$st->fetch()['c'] >= 3) out($generic); // rate limit: max 3 OTP/hour per email
    $otp = str_pad((string)random_int(0, 999999), 6, '0', STR_PAD_LEFT);
    $pdo->prepare("UPDATE password_resets SET used_at=NOW() WHERE email=? AND used_at IS NULL")->execute([$email]);
    $pdo->prepare("INSERT INTO password_resets(agent_id,email,otp_hash,expires_at) VALUES(?,?,?,DATE_ADD(NOW(),INTERVAL 10 MINUTE))")
      ->execute([$a['id'], $email, hash('sha256', $otp)]);
    $subject = 'PriyoDeal Password Reset OTP';
    $text = "Dear {$a['name']},\n\n"
      . "Your PriyoDeal password reset OTP is: {$otp}\n"
      . "This OTP is valid for 10 minutes. Do not share it with anyone.\n"
      . "If you did not request a password reset, please ignore this email.\n\n"
      . "প্রিয় {$a['name']},\n\n"
      . "আপনার PriyoDeal পাসওয়ার্ড রিসেট OTP হলো: {$otp}\n"
      . "এই OTP ১০ মিনিট পর্যন্ত কার্যকর থাকবে। কারো সাথে শেয়ার করবেন না।\n"
      . "আপনি পাসওয়ার্ড রিসেটের অনুরোধ না করে থাকলে এই ইমেইলটি উপেক্ষা করুন।\n\n"
      . "— PriyoDeal Team";
    $headers = "From: PriyoDeal <noreply@priyodeal.smrabby.com>\r\n"
      . "Reply-To: noreply@priyodeal.smrabby.com\r\n"
      . "MIME-Version: 1.0\r\nContent-Type: text/plain; charset=UTF-8";
    @mail($a['email'], $subject, $text, $headers);
    log_activity('agent', (int)$a['id'], 'password_reset_otp_request', $email);
    out($generic);
  }

  if (($route === 'forgot/verify' || $route === 'forgot/reset') && $method === 'POST') {
    $email = strtolower(trim((string)($in['email'] ?? '')));
    $otp = trim((string)($in['otp'] ?? ''));
    if (!$email || !preg_match('/^\d{6}$/', $otp)) fail('email and 6-digit OTP required');
    // Expiry compared in DB time (NOW()) — PHP and MySQL timezones may differ.
    $st = $pdo->prepare("SELECT * FROM password_resets WHERE email=? AND used_at IS NULL AND expires_at>NOW() ORDER BY id DESC LIMIT 1");
    $st->execute([$email]); $r = $st->fetch();
    if (!$r) fail('Invalid or expired OTP. Please request a new one.', 400);
    if ((int)$r['attempts'] >= 5) fail('Too many wrong attempts. Please request a new OTP.', 429);
    if (!hash_equals($r['otp_hash'], hash('sha256', $otp))) {
      $pdo->prepare("UPDATE password_resets SET attempts=attempts+1 WHERE id=?")->execute([$r['id']]);
      fail('Invalid or expired OTP. Please request a new one.', 400);
    }
    if ($route === 'forgot/verify') out(['ok'=>true,'verified'=>true,'message'=>'OTP verified. Now set a new password.']);
    $pass = (string)($in['password'] ?? '');
    if (strlen($pass) < 6) fail('password (min 6) required');
    $pdo->beginTransaction();
    $upd = $pdo->prepare("UPDATE agents SET password_hash=? WHERE id=? AND status='active'");
    $upd->execute([password_hash($pass, PASSWORD_DEFAULT), $r['agent_id']]);
    if (!$upd->rowCount()) { $pdo->rollBack(); fail('Account is not active. Please contact PriyoDeal support.', 403); }
    $pdo->prepare("UPDATE password_resets SET used_at=NOW() WHERE email=? AND used_at IS NULL")->execute([$email]);
    $pdo->prepare("DELETE FROM api_tokens WHERE agent_id=?")->execute([$r['agent_id']]); // log out all devices
    $pdo->commit();
    log_activity('agent', (int)$r['agent_id'], 'password_reset_done', $email);
    out(['ok'=>true,'message'=>'Password reset successful. Please login with your new password.']);
  }

  /* ---------------- Products (own + global catalog) ---------------- */
  if ($route === 'products' && $method === 'GET') {
    $a = agent_auth();
    $mine = !empty($_GET['mine']);
    $sql = "SELECT id,agent_id,category_id,name,name_bn,sku,price,cost_price,stock,unit,image_url,status,
              (agent_id = ?) AS is_own
            FROM products WHERE status='active' AND ".($mine ? "agent_id=?" : "(agent_id=? OR agent_id IS NULL)")."
            ORDER BY name";
    $st = $pdo->prepare($sql); $st->execute($mine ? [$a['id'], $a['id']] : [$a['id'], $a['id']]);
    $rows = $st->fetchAll();
    foreach ($rows as &$r) { $r['is_own'] = (bool)$r['is_own']; }
    out(['ok'=>true,'products'=>$rows]);
  }
  if ($route === 'products' && $method === 'POST') {
    $a = agent_auth();
    $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
    $cat = valid_category($pdo, $in['category_id'] ?? null, $a['id']);
    $pdo->prepare("INSERT INTO products(agent_id,category_id,name,name_bn,sku,price,cost_price,stock,unit,image_url,status)
                   VALUES(?,?,?,?,?,?,?,?,?,?,'active')")
      ->execute([$a['id'], $cat, $name, trim((string)($in['name_bn'] ?? '')) ?: null,
                 trim((string)($in['sku'] ?? '')) ?: null,
                 money(opt_num($in, 'price')), money(opt_num($in, 'cost_price')),
                 (int)opt_num($in, 'stock'), trim((string)($in['unit'] ?? 'pcs')) ?: 'pcs',
                 trim((string)($in['image_url'] ?? '')) ?: null]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Product added'], 201);
  }
  if ($route === 'products/update' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $st = $pdo->prepare("SELECT id FROM products WHERE id=? AND agent_id=?"); $st->execute([$id, $a['id']]);
    if (!$st->fetch()) fail('Product not found', 404); // own only; global catalog is read-only
    $sets = []; $vals = [];
    if (array_key_exists('name', $in)) { $v = trim((string)$in['name']); if (!$v) fail('name required'); $sets[]='name=?'; $vals[]=$v; }
    if (array_key_exists('name_bn', $in)) { $sets[]='name_bn=?'; $vals[]=trim((string)$in['name_bn']) ?: null; }
    if (array_key_exists('sku', $in)) { $sets[]='sku=?'; $vals[]=trim((string)$in['sku']) ?: null; }
    if (array_key_exists('category_id', $in)) { $sets[]='category_id=?'; $vals[]=valid_category($pdo, $in['category_id'], $a['id']); }
    if (array_key_exists('price', $in)) { $sets[]='price=?'; $vals[]=money(req_num($in, 'price')); }
    if (array_key_exists('cost_price', $in)) { $sets[]='cost_price=?'; $vals[]=money(req_num($in, 'cost_price')); }
    if (array_key_exists('stock', $in)) { $sets[]='stock=?'; $vals[]=(int)req_num($in, 'stock'); }
    if (array_key_exists('unit', $in)) { $sets[]='unit=?'; $vals[]=trim((string)$in['unit']) ?: 'pcs'; }
    if (array_key_exists('image_url', $in)) { $sets[]='image_url=?'; $vals[]=trim((string)$in['image_url']) ?: null; }
    if (array_key_exists('status', $in)) {
      if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
      $sets[]='status=?'; $vals[]=$in['status'];
    }
    if (!$sets) fail('Nothing to update');
    $vals[] = $id; $vals[] = $a['id'];
    $pdo->prepare("UPDATE products SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
    out(['ok'=>true,'message'=>'Product updated']);
  }
  if ($route === 'products/delete' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM products WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Product not found', 404);
    $pdo->prepare("UPDATE products SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Product deleted']);
  }

  /* ---------------- Categories (own + global) ---------------- */
  if ($route === 'categories' && $method === 'GET') {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT id,agent_id,name,name_bn,status,(agent_id=?) AS is_own FROM categories
      WHERE status='active' AND (agent_id=? OR agent_id IS NULL) ORDER BY name");
    $st->execute([$a['id'], $a['id']]); $rows = $st->fetchAll();
    foreach ($rows as &$r) { $r['is_own'] = (bool)$r['is_own']; }
    out(['ok'=>true,'categories'=>$rows]);
  }
  if ($route === 'categories' && $method === 'POST') {
    $a = agent_auth(); $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
    $pdo->prepare("INSERT INTO categories(agent_id,name,name_bn,status) VALUES(?,?,?,'active')")
      ->execute([$a['id'], $name, trim((string)($in['name_bn'] ?? '')) ?: null]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Category added'], 201);
  }

  /* ---------------- Purchases (own) ---------------- */
  if ($route === 'purchases' && $method === 'GET') {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT * FROM purchases WHERE agent_id=? ORDER BY id DESC LIMIT 200");
    $st->execute([$a['id']]); out(['ok'=>true,'purchases'=>$st->fetchAll()]);
  }
  if ($route === 'purchases' && $method === 'POST') {
    $a = agent_auth();
    $paid = money(opt_num($in, 'paid'));
    $items = $in['items'] ?? [];
    if ($items !== [] && !is_array($items)) fail('items must be a list');
    $pdo->beginTransaction();
    $total = 0.0; $lines = [];
    foreach ($items as $it) {
      if (!is_array($it)) fail('Each item must be an object');
      $pid = (int)($it['product_id'] ?? 0);
      $qty = req_num($it, 'qty'); if ($qty <= 0) fail('qty must be > 0');
      $cost = money(opt_num($it, 'cost'));
      // Stock increases only for the agent's OWN products.
      $st = $pdo->prepare("SELECT * FROM products WHERE id=? AND agent_id=? FOR UPDATE");
      $st->execute([$pid, $a['id']]); $p = $st->fetch();
      if (!$p) fail('Own product not found: '.$pid, 404);
      $sub = money($qty * $cost); $total += $sub; $lines[] = [$p, $qty, $cost, $sub];
    }
    if (!$lines) $total = money(opt_num($in, 'total'));
    $total = money($total); $due = money(max(0, $total - $paid)); $change = money(max(0, $paid - $total));
    $pdo->prepare("INSERT INTO purchases(agent_id,supplier_name,total,paid,due,note) VALUES(?,?,?,?,?,?)")
      ->execute([$a['id'], trim((string)($in['supplier_name'] ?? '')) ?: null, $total, $paid, $due,
                 trim((string)($in['note'] ?? '')) ?: null]);
    $purchaseId = (int)$pdo->lastInsertId();
    foreach ($lines as [$p, $qty, $cost, $sub]) {
      $pdo->prepare("INSERT INTO purchase_items(purchase_id,product_id,product_name,qty,cost,subtotal) VALUES(?,?,?,?,?,?)")
        ->execute([$purchaseId, $p['id'], $p['name'], $qty, $cost, $sub]);
      if ($cost > 0) {
        $pdo->prepare("UPDATE products SET stock=stock+?, cost_price=? WHERE id=? AND agent_id=?")
          ->execute([$qty, $cost, $p['id'], $a['id']]);
      } else {
        $pdo->prepare("UPDATE products SET stock=stock+? WHERE id=? AND agent_id=?")
          ->execute([$qty, $p['id'], $a['id']]);
      }
    }
    $pdo->commit();
    out(['ok'=>true,'id'=>$purchaseId,'total'=>$total,'paid'=>$paid,'due'=>$due,'change'=>$change], 201);
  }

  /* ---------------- Staff (own) ---------------- */
  if ($route === 'staff' && $method === 'GET') {
    $a = agent_auth();
    $sql = "SELECT * FROM staff WHERE agent_id=?".(empty($_GET['all']) ? " AND status='active'" : "")." ORDER BY name";
    $st = $pdo->prepare($sql); $st->execute([$a['id']]);
    out(['ok'=>true,'staff'=>$st->fetchAll()]);
  }
  if ($route === 'staff' && $method === 'POST') {
    $a = agent_auth(); $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
    $pdo->prepare("INSERT INTO staff(agent_id,name,mobile,role,salary,status) VALUES(?,?,?,?,?,'active')")
      ->execute([$a['id'], $name, trim((string)($in['mobile'] ?? '')) ?: null,
                 trim((string)($in['role'] ?? '')) ?: null, money(opt_num($in, 'salary'))]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Staff added'], 201);
  }
  if ($route === 'staff/update' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $sets = []; $vals = [];
    if (array_key_exists('name', $in)) { $v=trim((string)$in['name']); if (!$v) fail('name required'); $sets[]='name=?'; $vals[]=$v; }
    if (array_key_exists('mobile', $in)) { $sets[]='mobile=?'; $vals[]=trim((string)$in['mobile']) ?: null; }
    if (array_key_exists('role', $in)) { $sets[]='role=?'; $vals[]=trim((string)$in['role']) ?: null; }
    if (array_key_exists('salary', $in)) { $sets[]='salary=?'; $vals[]=money(req_num($in, 'salary')); }
    if (array_key_exists('status', $in)) {
      if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
      $sets[]='status=?'; $vals[]=$in['status'];
    }
    if (!$sets) fail('Nothing to update');
    $vals[] = $id; $vals[] = $a['id'];
    $st = $pdo->prepare("UPDATE staff SET ".implode(',', $sets)." WHERE id=? AND agent_id=?");
    $st->execute($vals);
    // rowCount is 0 when values are unchanged too — verify ownership separately.
    $chk = $pdo->prepare("SELECT id FROM staff WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Staff not found', 404);
    out(['ok'=>true,'message'=>'Staff updated']);
  }
  if ($route === 'staff/delete' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM staff WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Staff not found', 404);
    $pdo->prepare("UPDATE staff SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Staff deleted']);
  }

  /* ---------------- Dashboard (agent scoped) ---------------- */
  if ($route === 'dashboard' && $method === 'GET') {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT COUNT(*) orders, COALESCE(SUM(total),0) sales, COALESCE(SUM(due),0) due
      FROM orders WHERE agent_id=? AND status<>'cancelled'");
    $st->execute([$a['id']]); $s = $st->fetch();
    $st = $pdo->prepare("SELECT
        COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END),0) cash_income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) cash_expense
      FROM cashbook WHERE agent_id=?");
    $st->execute([$a['id']]); $c = $st->fetch();
    $st = $pdo->prepare("SELECT COUNT(*) product_count,
        COALESCE(SUM(agent_id=?),0) own_product_count,
        COALESCE(SUM(agent_id=? AND stock<=5),0) low_stock_count
      FROM products WHERE status='active' AND (agent_id=? OR agent_id IS NULL)");
    $st->execute([$a['id'], $a['id'], $a['id']]); $p = $st->fetch();
    out(['ok'=>true,'summary'=>[
      'orders'=>(int)$s['orders'], 'sales'=>money($s['sales']), 'due'=>money($s['due']),
      'cash_income'=>money($c['cash_income']), 'cash_expense'=>money($c['cash_expense']),
      'cash_balance'=>money($c['cash_income'] - $c['cash_expense']),
      'product_count'=>(int)$p['product_count'], 'own_product_count'=>(int)$p['own_product_count'],
      'low_stock_count'=>(int)$p['low_stock_count'],
    ]]);
  }

  /* ---------------- Orders (own; own/global products) ---------------- */
  if ($route === 'orders' && $method === 'GET') {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT * FROM orders WHERE agent_id=? ORDER BY id DESC LIMIT 200");
    $st->execute([$a['id']]); out(['ok'=>true,'orders'=>$st->fetchAll()]);
  }
  if ($route === 'orders' && $method === 'POST') {
    $a = agent_auth(); $items = $in['items'] ?? [];
    if (!is_array($items) || !$items) fail('items required');
    $paid = money(opt_num($in, 'paid'));            // paid >= 0 enforced
    $discount = money(opt_num($in, 'discount'));    // discount >= 0 enforced
    $pm = (string)($in['payment_method'] ?? 'cash');
    if (!in_array($pm, ['cash','bkash','nagad','rocket','bank','cod'], true)) fail('Invalid payment_method');
    $pdo->beginTransaction();
    $subtotal = 0.0; $lines = [];
    foreach ($items as $it) {
      if (!is_array($it)) fail('Each item must be an object');
      $pid = (int)($it['product_id'] ?? 0);
      $qty = req_num($it, 'qty'); if ($qty <= 0) fail('qty must be > 0');
      $st = $pdo->prepare("SELECT * FROM products WHERE id=? AND status='active'
        AND (agent_id=? OR agent_id IS NULL) FOR UPDATE");
      $st->execute([$pid, $a['id']]); $p = $st->fetch();
      if (!$p) fail('Product not found: '.$pid, 404);
      if ((float)$p['stock'] < $qty) fail('Stock kom: '.$p['name']);
      $sub = money($qty * (float)$p['price']); $subtotal += $sub; $lines[] = [$p, $qty, $sub];
    }
    $subtotal = money($subtotal);
    if ($discount > $subtotal) fail('discount cannot be more than subtotal');
    $total = money($subtotal - $discount);
    $due = money(max(0, $total - $paid)); $change = money(max(0, $paid - $total));
    $pdo->prepare("INSERT INTO orders(agent_id,customer_name,customer_mobile,subtotal,discount,total,paid,due,payment_method,status,note)
                   VALUES(?,?,?,?,?,?,?,?,?,'pending',?)")
      ->execute([$a['id'], trim((string)($in['customer_name'] ?? '')) ?: null,
                 trim((string)($in['customer_mobile'] ?? '')) ?: null,
                 $subtotal, $discount, $total, $paid, $due, $pm,
                 trim((string)($in['note'] ?? '')) ?: null]);
    $oid = (int)$pdo->lastInsertId();
    foreach ($lines as [$p, $qty, $sub]) {
      $pdo->prepare("INSERT INTO order_items(order_id,product_id,product_name,qty,price,subtotal) VALUES(?,?,?,?,?,?)")
        ->execute([$oid, $p['id'], $p['name'], $qty, $p['price'], $sub]);
      $pdo->prepare("UPDATE products SET stock=stock-? WHERE id=? AND (agent_id=? OR agent_id IS NULL)")
        ->execute([$qty, $p['id'], $a['id']]);
    }
    $pdo->commit(); log_activity('agent', $a['id'], 'order_create', (string)$oid);
    out(['ok'=>true,'order_id'=>$oid,'subtotal'=>$subtotal,'discount'=>$discount,'total'=>$total,
         'paid'=>$paid,'due'=>$due,'change'=>$change], 201);
  }

  /* ---------------- Cashbook (own) ---------------- */
  if ($route === 'cashbook' && $method === 'GET') {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT * FROM cashbook WHERE agent_id=? ORDER BY entry_date DESC,id DESC LIMIT 200");
    $st->execute([$a['id']]); $rows = $st->fetchAll();
    $st = $pdo->prepare("SELECT
        COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END),0) income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) expense
      FROM cashbook WHERE agent_id=?");
    $st->execute([$a['id']]); $s = $st->fetch();
    out(['ok'=>true,'cashbook'=>$rows,'summary'=>[
      'income'=>money($s['income']), 'expense'=>money($s['expense']),
      'balance'=>money($s['income'] - $s['expense']),
    ]]);
  }
  if ($route === 'cashbook' && $method === 'POST') {
    $a = agent_auth();
    $type = (string)($in['type'] ?? '');
    if (!in_array($type, ['income','expense'], true)) fail('type must be income or expense');
    $amount = money(req_num($in, 'amount')); if ($amount <= 0) fail('amount must be > 0');
    $date = (string)($in['entry_date'] ?? date('Y-m-d'));
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) fail('entry_date must be YYYY-MM-DD');
    $pdo->prepare("INSERT INTO cashbook(agent_id,type,category,amount,note,entry_date) VALUES(?,?,?,?,?,?)")
      ->execute([$a['id'], $type, trim((string)($in['category'] ?? '')) ?: null, $amount,
                 trim((string)($in['note'] ?? '')) ?: null, $date]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId()], 201);
  }

  out(['ok'=>false,'error'=>'Route not found','routes'=>[
    'health','business-categories','register','login','profile','profile/update','logout',
    'forgot/request','forgot/verify','forgot/reset',
    'products','products/update','products/delete','categories',
    'purchases','staff','staff/update','staff/delete',
    'dashboard','orders','cashbook',
  ]], 404);
} catch (ApiException $ex) {
  if (isset($pdo) && $pdo->inTransaction()) $pdo->rollBack();
  out(['ok'=>false,'error'=>$ex->getMessage()], $ex->http);
} catch (Throwable $ex) {
  if (isset($pdo) && $pdo->inTransaction()) $pdo->rollBack();
  if ($ex instanceof PDOException && (string)$ex->getCode() === '23000') {
    out(['ok'=>false,'error'=>'Duplicate value: mobile/email/SKU already used'], 409);
  }
  out(['ok'=>false,'error'=>$ex->getMessage()], 500);
}
