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

/* ---------- Shared helpers (aliases, paging, accounts, balances) ---------- */
/** ?limit=&offset= for list routes. Default 500 (was hard 200), max 2000. */
function paging(): array {
  $limit = isset($_GET['limit']) && is_numeric($_GET['limit']) ? (int)$_GET['limit'] : 500;
  $offset = isset($_GET['offset']) && is_numeric($_GET['offset']) ? (int)$_GET['offset'] : 0;
  return [max(1, min(2000, $limit)), max(0, $offset)];
}
/** First present numeric value among alias keys, or $default. */
function alias_num(array $in, array $keys, ?float $default = 0.0): ?float {
  foreach ($keys as $k) {
    if (isset($in[$k]) && $in[$k] !== '') {
      if (!is_numeric($in[$k])) fail("$k must be a number");
      $v = (float)$in[$k]; if ($v < 0) fail("$k must be >= 0"); return $v;
    }
  }
  return $default;
}
function alias_str(array $in, array $keys): ?string {
  foreach ($keys as $k) {
    if (isset($in[$k]) && is_scalar($in[$k]) && trim((string)$in[$k]) !== '') return trim((string)$in[$k]);
  }
  return null;
}
function valid_date($v, string $key = 'date'): string {
  $v = trim((string)$v);
  $d = DateTime::createFromFormat('Y-m-d', $v);
  if (!$d || $d->format('Y-m-d') !== $v) fail("$key must be YYYY-MM-DD");
  return $v;
}
function entry_date_of(array $in): string {
  $v = alias_str($in, ['entry_date', 'date', 'order_date', 'purchase_date']);
  return $v === null ? date('Y-m-d') : valid_date(substr($v, 0, 10));
}
/** cash | bank | mfs | ledger (bkash/nagad/rocket/upay/mobile => mfs, cod => cash). */
function norm_account_type($raw, string $default = 'cash'): string {
  $s = strtolower(trim((string)($raw ?? '')));
  if ($s === '') return $default;
  if (in_array($s, ['bkash','nagad','rocket','upay','mfs','mobile','mobile_banking','mobilebanking'], true)) return 'mfs';
  if (in_array($s, ['bank','card'], true)) return 'bank';
  if ($s === 'ledger') return 'ledger';
  return 'cash'; // cash, cod, unknown legacy strings
}
function norm_payment_method($raw, string $default = 'cash'): string {
  $s = strtolower(trim((string)($raw ?? '')));
  if ($s === '') return $default;
  if (in_array($s, ['mobile','mobile_banking','mobilebanking'], true)) $s = 'mfs';
  if (!in_array($s, ['cash','bkash','nagad','rocket','bank','cod','mfs','card','other','ledger'], true)) {
    fail('Invalid payment_method');
  }
  return $s;
}
/**
 * Resolve [account_id, account_type, payment_method] from account_id /
 * account (id or type string) / account_type / payment_method.
 * account_id must be the agent's own active account.
 */
function resolve_account(PDO $pdo, int $agentId, array $in): array {
  $pm = norm_payment_method($in['payment_method'] ?? $in['method'] ?? null);
  $type = norm_account_type($in['account_type'] ?? $in['payment_method'] ?? $in['method'] ?? null);
  $accId = null;
  $rawAcc = $in['account_id'] ?? null;
  if (($rawAcc === null || $rawAcc === '') && isset($in['account']) && is_numeric($in['account'])) $rawAcc = $in['account'];
  if ($rawAcc !== null && $rawAcc !== '' && (int)$rawAcc > 0) {
    $st = $pdo->prepare("SELECT id,type FROM accounts WHERE id=? AND agent_id=? AND status='active'");
    $st->execute([(int)$rawAcc, $agentId]); $acc = $st->fetch();
    if (!$acc) fail('Account not found', 404);
    $accId = (int)$acc['id']; $type = $acc['type'];
    if (!isset($in['payment_method']) && !isset($in['method'])) $pm = $type;
  } elseif (isset($in['account']) && is_string($in['account']) && trim($in['account']) !== '') {
    $type = norm_account_type($in['account']);
  }
  return [$accId, $type, $pm];
}
function product_format(array $r): array {
  $r['price'] = money($r['price'] ?? 0); $r['cost_price'] = money($r['cost_price'] ?? 0);
  $r['sell_price'] = $r['price']; $r['buy_price'] = $r['cost_price']; // app aliases, both ways
  $r['stock'] = (float)($r['stock'] ?? 0);
  if (isset($r['is_own'])) $r['is_own'] = (bool)$r['is_own'];
  // Per-size stock map {"M":10,"L":5}; {} when the product has no size rows.
  // Cast to object so empty/numeric-size maps still encode as JSON objects.
  $r['size_stock'] = (object)($r['size_stock'] ?? []);
  return $r;
}

/* ---------- Per-size stock (garments M/L/XL/XXL etc.) ---------- */
/** Normalize a size label: trimmed, upper-case, max 20 chars. Null if empty. */
function norm_size($raw): ?string {
  if (!is_scalar($raw)) return null;
  $s = strtoupper(trim((string)$raw));
  if ($s === '') return null;
  if (strlen($s) > 20) fail('size must be at most 20 characters');
  return $s;
}
/**
 * Parse request `size_stock`: map {"M":10,"L":5} or list
 * [{"size":"M","stock":10}] (qty/quantity aliases ok), or a JSON string
 * of either. Returns ordered size => stock map. Caller checks presence
 * with array_key_exists so "not sent" differs from "sent empty".
 */
function parse_size_stock($raw): array {
  if (is_string($raw)) {
    $raw = trim($raw) === '' ? [] : json_decode($raw, true);
    if (!is_array($raw)) fail('size_stock must be a map like {"M":10,"L":5}');
  }
  if (!is_array($raw)) fail('size_stock must be a map like {"M":10,"L":5}');
  $map = [];
  foreach ($raw as $k => $v) {
    if (is_array($v)) { // list entry {"size":"M","stock":10}
      $size = norm_size($v['size'] ?? null);
      $qty = $v['stock'] ?? $v['qty'] ?? $v['quantity'] ?? null;
    } else {            // map entry "M": 10
      $size = norm_size($k);
      $qty = $v;
    }
    if ($size === null) fail('size_stock: each size name is required');
    if (!is_numeric($qty) || (float)$qty < 0) fail("size_stock[$size] must be a number >= 0");
    $map[$size] = (float)$qty; // duplicate size in a list: last wins
  }
  return $map;
}
/** size => stock rows for one product, insertion order (M,L,XL,XXL). */
function size_stock_rows(PDO $pdo, int $productId, bool $forUpdate = false): array {
  $st = $pdo->prepare("SELECT size,stock FROM product_size_stock WHERE product_id=? ORDER BY id"
    .($forUpdate ? " FOR UPDATE" : ""));
  $st->execute([$productId]);
  $map = [];
  foreach ($st->fetchAll() as $r) $map[$r['size']] = (float)$r['stock'];
  return $map;
}
/** Attach size_stock maps to product rows with ONE extra query (no N+1). */
function attach_size_stock(PDO $pdo, array $rows): array {
  if (!$rows) return $rows;
  $ids = array_map(fn($r) => (int)$r['id'], $rows);
  $byProduct = [];
  $q = $pdo->query("SELECT product_id,size,stock FROM product_size_stock
    WHERE product_id IN (".implode(',', $ids).") ORDER BY id");
  foreach ($q->fetchAll() as $r) $byProduct[(int)$r['product_id']][$r['size']] = (float)$r['stock'];
  foreach ($rows as &$r) $r['size_stock'] = $byProduct[(int)$r['id']] ?? [];
  return $rows;
}
/** products.size display = comma list of sizes with stock > 0 (back-compat). */
function sync_product_size_display(PDO $pdo, int $productId): void {
  $rows = size_stock_rows($pdo, $productId);
  if (!$rows) return; // not size-tracked: leave the manual size string alone
  $inStock = array_keys(array_filter($rows, fn($q) => $q > 0));
  $pdo->prepare("UPDATE products SET size=? WHERE id=?")
    ->execute([$inStock ? implode(',', $inStock) : null, $productId]);
}
/**
 * Replace a product's per-size stock with $map (product create/update):
 * upsert given sizes, delete this product's rows for sizes not given,
 * products.stock = SUM(map), products.size = sizes with stock > 0.
 */
function apply_size_stock(PDO $pdo, int $productId, array $map): void {
  $up = $pdo->prepare("INSERT INTO product_size_stock(product_id,size,stock) VALUES(?,?,?)
    ON DUPLICATE KEY UPDATE stock=VALUES(stock)");
  foreach ($map as $size => $qty) $up->execute([$productId, $size, $qty]);
  if ($map) {
    $ph = implode(',', array_fill(0, count($map), '?'));
    $pdo->prepare("DELETE FROM product_size_stock WHERE product_id=? AND size NOT IN ($ph)")
      ->execute(array_merge([$productId], array_keys($map)));
  } else {
    $pdo->prepare("DELETE FROM product_size_stock WHERE product_id=?")->execute([$productId]);
  }
  $inStock = array_keys(array_filter($map, fn($q) => $q > 0));
  $pdo->prepare("UPDATE products SET stock=?, size=? WHERE id=?")
    ->execute([array_sum($map), $inStock ? implode(',', $inStock) : null, $productId]);
}
/** Add $delta to one size row (create if $create), then refresh size display. */
function adjust_size_stock(PDO $pdo, int $productId, string $size, float $delta, bool $create): void {
  if ($create) {
    $pdo->prepare("INSERT INTO product_size_stock(product_id,size,stock) VALUES(?,?,?)
      ON DUPLICATE KEY UPDATE stock=stock+VALUES(stock)")
      ->execute([$productId, $size, $delta]);
  } else {
    $pdo->prepare("UPDATE product_size_stock SET stock=stock+? WHERE product_id=? AND size=?")
      ->execute([$delta, $productId, $size]);
  }
  sync_product_size_display($pdo, $productId);
}
/**
 * Restock one size after order cancel / sale return. Only when the product
 * is size-tracked (has rows) — otherwise creating a lone row would make an
 * untracked product suddenly require size at POS with partial allocation.
 */
function restock_size_stock(PDO $pdo, int $productId, ?string $size, float $qty): void {
  if ($size === null || $qty == 0.0) return;
  if (!size_stock_rows($pdo, $productId)) return;
  adjust_size_stock($pdo, $productId, $size, $qty, true);
}
function cashbook_format(array $r): array {
  $r['amount'] = money($r['amount'] ?? 0);
  $r['direction'] = $r['type'] === 'income' ? 'in' : 'out';
  $r['date'] = $r['entry_date'] ?? null;
  $r['account'] = $r['account_type'] ?? 'cash';
  if (empty($r['title'])) $r['title'] = $r['category'] ?? null;
  return $r;
}
function staff_format(array $r): array {
  $r['salary'] = money($r['salary'] ?? 0);
  $r['permission'] = $r['permissions'] ?? null;
  $r['permissions_summary'] = $r['permissions'] ?? null;
  return $r;
}
/** Party due stored as positive magnitude; app sign: supplier negative. */
function party_format(array $r): array {
  $due = money($r['due_amount'] ?? 0);
  $r['due_amount'] = $due; $r['opening_due'] = money($r['opening_due'] ?? 0);
  $r['due_balance'] = ($r['type'] ?? '') === 'supplier' ? -$due : $due;
  $r['payable'] = ($r['type'] ?? '') === 'supplier' ? $due : 0.0;
  $r['receivable'] = ($r['type'] ?? '') === 'supplier' ? 0.0 : $due;
  $r['phone'] = $r['mobile'] ?? null;
  return $r;
}
/** Find own party by id, or auto-match by mobile+type. Returns row or null. */
function resolve_party(PDO $pdo, int $agentId, array $in, string $type, ?string $mobile): ?array {
  $pid = (int)($in['party_id'] ?? $in['customer_id'] ?? $in['supplier_id'] ?? 0);
  if ($pid > 0) {
    $st = $pdo->prepare("SELECT * FROM parties WHERE id=? AND agent_id=? AND status='active' FOR UPDATE");
    $st->execute([$pid, $agentId]); $p = $st->fetch();
    if (!$p) fail('Party not found', 404);
    return $p;
  }
  if ($mobile) {
    $st = $pdo->prepare("SELECT * FROM parties WHERE agent_id=? AND type=? AND mobile=? AND status='active' ORDER BY id LIMIT 1 FOR UPDATE");
    $st->execute([$agentId, $type, $mobile]); $p = $st->fetch();
    if ($p) return $p;
  }
  return null;
}
function party_due_delta(PDO $pdo, ?int $partyId, int $agentId, float $delta): void {
  if (!$partyId || $delta == 0.0) return;
  $pdo->prepare("UPDATE parties SET due_amount=GREATEST(due_amount+?,0) WHERE id=? AND agent_id=?")
    ->execute([money($delta), $partyId, $agentId]);
}
/**
 * Cash/bank/MFS balances = account opening balances
 * + cashbook (by account_type; order/purchase-linked rows excluded;
 *   party payments and return refunds DO count as real cash movement)
 * + order paid (non-cancelled) - purchase paid, bucketed by account_type.
 */
function balances(PDO $pdo, int $agentId): array {
  $b = ['cash' => 0.0, 'bank' => 0.0, 'mfs' => 0.0];
  $add = function ($type, $amt) use (&$b) {
    $t = norm_account_type($type);
    if (isset($b[$t])) $b[$t] += (float)$amt;
  };
  $st = $pdo->prepare("SELECT type, COALESCE(SUM(opening_balance),0) s FROM accounts
    WHERE agent_id=? AND status='active' GROUP BY type");
  $st->execute([$agentId]); foreach ($st->fetchAll() as $r) $add($r['type'], $r['s']);
  $st = $pdo->prepare("SELECT account_type,
      COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE -amount END),0) s
    FROM cashbook WHERE agent_id=?
      AND (ref_type IS NULL OR ref_type NOT IN ('order','purchase'))
    GROUP BY account_type");
  $st->execute([$agentId]); foreach ($st->fetchAll() as $r) $add($r['account_type'], $r['s']);
  $st = $pdo->prepare("SELECT account_type, COALESCE(SUM(paid),0) s FROM orders
    WHERE agent_id=? AND status<>'cancelled' GROUP BY account_type");
  $st->execute([$agentId]); foreach ($st->fetchAll() as $r) $add($r['account_type'], $r['s']);
  $st = $pdo->prepare("SELECT account_type, COALESCE(SUM(paid),0) s FROM purchases
    WHERE agent_id=? GROUP BY account_type");
  $st->execute([$agentId]); foreach ($st->fetchAll() as $r) $add($r['account_type'], -$r['s']);
  // Party-payment allocation raised order/purchase paid (counted above in
  // that bill's bucket) while the cash actually arrived in the payment
  // account (counted via cashbook). Offset the bill bucket per allocation.
  $st = $pdo->prepare("SELECT allocations FROM party_payments
    WHERE agent_id=? AND kind='payment' AND allocations IS NOT NULL");
  $st->execute([$agentId]);
  foreach ($st->fetchAll() as $r) {
    foreach (json_decode($r['allocations'], true) ?: [] as $al) {
      $add($al['account_type'] ?? 'cash', ($al['sign'] ?? -1) * (float)($al['amount'] ?? 0));
    }
  }
  foreach ($b as $k => $v) $b[$k] = money($v);
  $b['total'] = money($b['cash'] + $b['bank'] + $b['mfs']);
  return $b;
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
  // Parties (customer/supplier ledger). due_amount = positive magnitude.
  $pdo->exec("CREATE TABLE IF NOT EXISTS parties(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL,
    type ENUM('customer','supplier') NOT NULL DEFAULT 'customer',
    name VARCHAR(160) NOT NULL, mobile VARCHAR(30) NULL, email VARCHAR(190) NULL,
    address TEXT NULL, opening_due DECIMAL(12,2) NOT NULL DEFAULT 0,
    due_amount DECIMAL(12,2) NOT NULL DEFAULT 0, note TEXT NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_parties_agent(agent_id), INDEX idx_parties_mobile(agent_id, mobile),
    CONSTRAINT fk_party_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  $pdo->exec("CREATE TABLE IF NOT EXISTS party_payments(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL,
    party_id INT UNSIGNED NOT NULL,
    kind ENUM('payment','credit') NOT NULL DEFAULT 'payment',
    amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    account_id INT UNSIGNED NULL, account_type VARCHAR(20) NOT NULL DEFAULT 'cash',
    payment_method VARCHAR(30) NULL, cashbook_id INT UNSIGNED NULL,
    allocations TEXT NULL,
    note TEXT NULL, entry_date DATE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_pp_agent(agent_id), INDEX idx_pp_party(party_id),
    CONSTRAINT fk_pp_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE,
    CONSTRAINT fk_pp_party FOREIGN KEY(party_id) REFERENCES parties(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  // Payment accounts (cash/bank/mfs). Balance computed, opening stored.
  $pdo->exec("CREATE TABLE IF NOT EXISTS accounts(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL,
    name VARCHAR(160) NOT NULL, type ENUM('cash','bank','mfs') NOT NULL DEFAULT 'cash',
    provider VARCHAR(80) NULL, account_number VARCHAR(80) NULL,
    opening_balance DECIMAL(12,2) NOT NULL DEFAULT 0, note TEXT NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_accounts_agent(agent_id),
    CONSTRAINT fk_acc_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  $pdo->exec("CREATE TABLE IF NOT EXISTS product_returns(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL,
    type ENUM('sale','purchase') NOT NULL DEFAULT 'sale',
    order_id INT UNSIGNED NULL, purchase_id INT UNSIGNED NULL, party_id INT UNSIGNED NULL,
    product_id INT UNSIGNED NULL, product_name VARCHAR(190) NULL,
    qty DECIMAL(10,2) NOT NULL DEFAULT 1, rate DECIMAL(12,2) NOT NULL DEFAULT 0,
    amount DECIMAL(12,2) NOT NULL DEFAULT 0, refund_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    adjustment_mode VARCHAR(20) NOT NULL DEFAULT 'cash',
    account_id INT UNSIGNED NULL, account_type VARCHAR(20) NOT NULL DEFAULT 'cash',
    reason VARCHAR(190) NULL, note TEXT NULL, entry_date DATE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_ret_agent(agent_id), INDEX idx_ret_order(order_id), INDEX idx_ret_purchase(purchase_id),
    CONSTRAINT fk_ret_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  $pdo->exec("CREATE TABLE IF NOT EXISTS agent_invoice_settings(
    agent_id INT UNSIGNED PRIMARY KEY, data TEXT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_inv_agent FOREIGN KEY(agent_id) REFERENCES agents(id) ON DELETE CASCADE
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  // Per-size stock (garments M/L/XL/XXL). No FK here on purpose: runtime
  // CREATE must never fail on a live DB whose products table differs;
  // rows are always read joined by product_id. schema.sql has the FK.
  $pdo->exec("CREATE TABLE IF NOT EXISTS product_size_stock(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    product_id INT UNSIGNED NOT NULL, size VARCHAR(20) NOT NULL,
    stock DECIMAL(12,2) NOT NULL DEFAULT 0,
    UNIQUE KEY uq_pss_product_size(product_id, size),
    INDEX idx_pss_product(product_id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");

  // Columns to add if missing: table => [column => definition]
  $want = [
    'products'   => ['agent_id' => 'INT UNSIGNED NULL',
      'expiry_date' => 'DATE NULL', 'batch_no' => 'VARCHAR(80) NULL',
      'size' => 'VARCHAR(80) NULL', 'color' => 'VARCHAR(80) NULL',
      'brand' => 'VARCHAR(120) NULL', 'shade' => 'VARCHAR(80) NULL',
      'weight' => 'VARCHAR(80) NULL', 'barcode' => 'VARCHAR(80) NULL',
      'warranty' => 'VARCHAR(120) NULL'],
    'categories' => ['agent_id' => 'INT UNSIGNED NULL'],
    'purchases'  => ['agent_id' => 'INT UNSIGNED NULL', 'due' => 'DECIMAL(12,2) NOT NULL DEFAULT 0',
      'supplier_id' => 'INT UNSIGNED NULL', 'supplier_mobile' => 'VARCHAR(30) NULL',
      'payment_method' => "VARCHAR(30) NOT NULL DEFAULT 'cash'",
      'account_id' => 'INT UNSIGNED NULL',
      'account_type' => "VARCHAR(20) NOT NULL DEFAULT 'cash'",
      'entry_date' => 'DATE NULL', 'idempotency_key' => 'VARCHAR(120) NULL'],
    'orders'     => ['subtotal' => 'DECIMAL(12,2) NOT NULL DEFAULT 0',
      'discount' => 'DECIMAL(12,2) NOT NULL DEFAULT 0',
      'delivery_charge' => 'DECIMAL(12,2) NOT NULL DEFAULT 0',
      'vat' => 'DECIMAL(12,2) NOT NULL DEFAULT 0',
      'account_id' => 'INT UNSIGNED NULL',
      'account_type' => "VARCHAR(20) NOT NULL DEFAULT 'cash'",
      'party_id' => 'INT UNSIGNED NULL', 'customer_address' => 'TEXT NULL',
      'idempotency_key' => 'VARCHAR(120) NULL'],
    'cashbook'   => ['title' => 'VARCHAR(190) NULL', 'account_id' => 'INT UNSIGNED NULL',
      'account_type' => "VARCHAR(20) NOT NULL DEFAULT 'cash'",
      'payment_method' => 'VARCHAR(30) NULL', 'party_id' => 'INT UNSIGNED NULL',
      'party_name' => 'VARCHAR(160) NULL', 'ref_type' => 'VARCHAR(40) NULL',
      'ref_id' => 'INT UNSIGNED NULL'],
    'party_payments' => ['allocations' => 'TEXT NULL'],
    'staff'      => ['permissions' => 'TEXT NULL', 'email' => 'VARCHAR(190) NULL',
      'address' => 'TEXT NULL'],
    'order_items' => ['unit' => 'VARCHAR(40) NULL', 'size' => 'VARCHAR(20) NULL'],
    'purchase_items' => ['sell_price' => 'DECIMAL(12,2) NULL', 'unit' => 'VARCHAR(40) NULL',
      'size' => 'VARCHAR(20) NULL'],
    'product_returns' => ['size' => 'VARCHAR(20) NULL'],
  ];
  $tables = array_keys($want);
  $have = []; $colType = [];
  $q = $pdo->query("SELECT TABLE_NAME t, COLUMN_NAME c, COLUMN_TYPE ct FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN ('".implode("','", $tables)."')");
  foreach ($q->fetchAll() as $r) { $have[$r['t']][$r['c']] = true; $colType[$r['t']][$r['c']] = $r['ct']; }
  foreach ($want as $table => $cols) {
    foreach ($cols as $col => $def) {
      if (empty($have[$table][$col])) $pdo->exec("ALTER TABLE `$table` ADD COLUMN `$col` $def");
    }
  }
  // Orders payment_method must accept mfs/card/other (app sends accountType).
  if (isset($colType['orders']['payment_method'])
      && strpos($colType['orders']['payment_method'], "'mfs'") === false) {
    $pdo->exec("ALTER TABLE orders MODIFY payment_method
      ENUM('cash','bkash','nagad','rocket','bank','cod','mfs','card','other','ledger')
      NOT NULL DEFAULT 'cash'");
  }
  // Backfill account_type from payment_method for rows with no account link.
  $bucket = "CASE WHEN payment_method IN ('bkash','nagad','rocket','mfs') THEN 'mfs'
                  WHEN payment_method IN ('bank','card') THEN 'bank'
                  WHEN payment_method='ledger' THEN 'ledger' ELSE 'cash' END";
  $pdo->exec("UPDATE orders SET account_type=$bucket WHERE account_id IS NULL");
  $pdo->exec("UPDATE purchases SET account_type=$bucket WHERE account_id IS NULL");
  $pdo->exec("UPDATE cashbook SET account_type=$bucket
    WHERE account_id IS NULL AND payment_method IS NOT NULL");

  // Indexes for agent scoping / idempotency (add if missing).
  $idx = [];
  $q = $pdo->query("SELECT TABLE_NAME t, INDEX_NAME i, COLUMN_NAME c, NON_UNIQUE nu FROM information_schema.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN
    ('products','categories','purchases','orders','cashbook','staff','parties','accounts','product_returns')");
  foreach ($q->fetchAll() as $r) $idx[$r['t']][$r['i']][] = $r;
  $addIdx = [
    'products' => ['idx_products_agent' => '(agent_id)'],
    'categories' => ['idx_categories_agent' => '(agent_id)'],
    'purchases' => ['idx_purchases_agent' => '(agent_id)',
      'uq_pur_agent_idem' => '(agent_id, idempotency_key)'],
    'orders' => ['idx_orders_agent_created' => '(agent_id, created_at)',
      'uq_ord_agent_idem' => '(agent_id, idempotency_key)'],
    'cashbook' => ['idx_cashbook_agent_date' => '(agent_id, entry_date)'],
  ];
  foreach ($addIdx as $table => $list) {
    foreach ($list as $name => $cols) {
      if (empty($idx[$table][$name])) {
        $unique = strpos($name, 'uq_') === 0 ? 'UNIQUE ' : '';
        $pdo->exec("ALTER TABLE `$table` ADD {$unique}INDEX `$name` $cols");
      }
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

/** Canonical login type: account_type wins, legacy role column next,
 *  doctor specialty in shop_name last (old builds registered doctors
 *  as business). Never lets a doctor fall through to merchant. */
function pd_api_agent_type(array $a): string {
  $t = strtolower(trim((string)($a['account_type'] ?? '')));
  if (in_array($t, ['personal','doctor','tour','house_rent'], true)) return $t;
  $r = strtolower(trim((string)($a['role'] ?? '')));
  if (in_array($r, ['doctor','tour','house_rent'], true)) return $r;
  if ($r === 'user') return 'personal';
  if (function_exists('pd_is_doctor_specialty') && pd_is_doctor_specialty($a['shop_name'] ?? null)) return 'doctor';
  return 'business';
}
function pd_api_role(array $a): string {
  $t = pd_api_agent_type($a);
  return in_array($t, ['doctor','tour','house_rent'], true) ? $t
    : ($t === 'personal' ? 'user' : 'merchant');
}
function agent_auth(): array {
  $h = $_SERVER['HTTP_AUTHORIZATION'] ?? '';
  if (!preg_match('/Bearer\s+(.+)/i', $h, $m)) out(['ok'=>false,'error'=>'Token required'], 401);
  $st = db()->prepare("SELECT a.* FROM api_tokens t JOIN agents a ON a.id=t.agent_id
    WHERE t.token_hash=? AND a.status='active' AND (t.expires_at IS NULL OR t.expires_at>NOW()) LIMIT 1");
  $st->execute([hash('sha256', trim($m[1]))]); $a = $st->fetch();
  if (!$a) out(['ok'=>false,'error'=>'Invalid/expired token or account not approved'], 401);
  $a['id'] = (int)$a['id'];
  $a['account_type'] = pd_api_agent_type($a);
  $a['role'] = pd_api_role($a);
  unset($a['password_hash']); return $a;
}
function require_merchant(): array { $a=agent_auth(); if (($a['role']??'')!=='merchant') out(['ok'=>false,'error'=>'Merchant (Business) account required for this feature'],403); return $a; }
function fresh_agent(PDO $pdo, int $id): array {
  $st = $pdo->prepare("SELECT a.id,a.name,a.mobile,a.email,a.shop_name,a.address,a.status,
      a.account_type,a.business_category_id,a.created_at,a.updated_at,
      bc.name_bn bc_name_bn,bc.name_en bc_name_en,bc.slug bc_slug,bc.icon bc_icon,
      bc.features bc_features,bc.`sort` bc_sort,bc.status bc_status
    FROM agents a LEFT JOIN business_categories bc ON bc.id = a.business_category_id
    WHERE a.id=?");
  $st->execute([$id]); $a = $st->fetch(); $a['id'] = (int)$a['id'];
  try { $cs=$pdo->prepare("SELECT merchant_id,user_id,role FROM agents WHERE id=?"); $cs->execute([$id]); $cr=$cs->fetch()?:[]; }
  catch (Throwable $ex) {
    try { $cs=$pdo->prepare("SELECT merchant_id,user_id FROM agents WHERE id=?"); $cs->execute([$id]); $cr=$cs->fetch()?:[]; }
    catch (Throwable $ex2) { $cr=[]; }
  }
  $a['role'] = $cr['role'] ?? null;
  $a['account_type'] = pd_api_agent_type($a);
  $prefix = ['business'=>'PDM-','doctor'=>'PDD-','tour'=>'PDT-','house_rent'=>'PDH-'][$a['account_type']] ?? null;
  // Only a stored code carrying this type's own prefix is trusted;
  // stale PD0001 / Pdm0001 / PDM- on a doctor regenerate canonically.
  $storedMid = trim((string)($cr['merchant_id'] ?? ''));
  $a['merchant_id'] = $prefix
    ? (str_starts_with($storedMid, $prefix) ? $storedMid : $prefix.str_pad((string)$id,3,'0',STR_PAD_LEFT)) : null;
  $storedUid = trim((string)($cr['user_id'] ?? ''));
  $a['user_id'] = $a['account_type']==='personal'
    ? (str_starts_with($storedUid, 'PD-') ? $storedUid : 'PD-'.str_pad((string)$id,3,'0',STR_PAD_LEFT)) : null;
  $a['display_id'] = $a['merchant_id'] ?: $a['user_id'];
  $a['role'] = pd_api_role($a);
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
 * Agent account_type from request: 'personal' (ব্যক্তিগত, personal
 * accounting only, no business category), 'business'
 * (ব্যবসায়/প্রতিষ্ঠান) or 'doctor' (ডাক্তার, specialty in shop_name, no
 * business category). Missing/empty -> $default (old app builds that
 * do not send it register as business, as before).
 * NOTE: unrelated to orders/cashbook account_type (cash/bank/mfs).
 */
function norm_agent_account_type(array $in, string $default = 'business'): string {
  if (!array_key_exists('account_type', $in)
      || $in['account_type'] === null || trim((string)$in['account_type']) === '') {
    return $default;
  }
  $s = strtolower(trim((string)$in['account_type']));
  if ($s === 'individual') $s = 'personal';
  if (!in_array($s, ['personal', 'business', 'doctor', 'tour', 'house_rent'], true)) {
    fail('account_type must be personal, business, doctor, tour or house_rent');
  }
  return $s;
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
$route = str_replace('_', '-', $route); // invoice_settings == invoice-settings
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
    // Personal/doctor: no business category (stored NULL, picker not required).
    // Business (incl. old apps sending no account_type): category as before.
    $acctType = norm_agent_account_type($in);
    // Old app builds register doctors as 'business' with the specialty as
    // shop_name and no business_category_id — store them as doctor so the
    // admin Doctor Pending list and the app Doctor Dashboard both work.
    if ($acctType === 'business'
        && empty($in['business_category_id'])
        && pd_is_doctor_specialty($in['shop_name'] ?? null)) {
      $acctType = 'doctor';
    }
    $bcId = $acctType === 'business' ? resolve_business_category_id($pdo, $in) : null;
    $pdo->prepare("INSERT INTO agents(name,mobile,email,password_hash,shop_name,address,account_type,business_category_id,status) VALUES(?,?,?,?,?,?,?,?,'pending')")
      ->execute([$name, $mobile, $email, password_hash($pass, PASSWORD_DEFAULT),
                 trim($in['shop_name'] ?? '') ?: null, trim($in['address'] ?? '') ?: null,
                 $acctType, $bcId]);
    $agentId = (int)$pdo->lastInsertId();
    $merchantId = null; $userId = null;
    try {
      foreach (['merchant_id','user_id','role'] as $col) {
        $cols = $pdo->query("SHOW COLUMNS FROM agents LIKE '$col'")->fetchAll();
        if (!$cols) $pdo->exec("ALTER TABLE agents ADD COLUMN $col VARCHAR(20) NULL");
        try { $pdo->exec("ALTER TABLE agents ADD UNIQUE INDEX uq_agents_$col ($col)"); } catch (Throwable $ex) {}
      }
      if ($acctType !== 'personal') {
        $merchantId = (['business'=>'PDM-','doctor'=>'PDD-','tour'=>'PDT-','house_rent'=>'PDH-'][$acctType])
          . str_pad((string)$agentId, 3, '0', STR_PAD_LEFT);
        $pdo->prepare("UPDATE agents SET merchant_id=?, user_id=NULL, role=? WHERE id=?")
          ->execute([$merchantId, $acctType === 'business' ? 'merchant' : $acctType, $agentId]);
      } else {
        $userId = 'PD-' . str_pad((string)$agentId, 3, '0', STR_PAD_LEFT);
        $pdo->prepare("UPDATE agents SET user_id=?, merchant_id=NULL, role='user' WHERE id=?")->execute([$userId, $agentId]);
      }
    } catch (Throwable $ex) { $merchantId = null; $userId = null; }
    out(['ok'=>true,'message'=>'Registration received. Admin approval pending.','agent_id'=>$agentId,'merchant_id'=>$merchantId,'user_id'=>$userId,'display_id'=>$merchantId ?: $userId,
         'account_type'=>$acctType,
         'role'=>$acctType==='personal'?'user':($acctType==='business'?'merchant':$acctType),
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
    // account_type switch: -> personal clears the business category;
    // -> business accepts business_category_id (missing/empty = general,
    // same fallback as register). Category sent for a personal account
    // is ignored/cleared so personal always stores NULL.
    $curType = in_array($a['account_type'] ?? '', ['personal','doctor','tour','house_rent'], true)
      ? $a['account_type'] : 'business';
    $hasType = array_key_exists('account_type', $in)
      && $in['account_type'] !== null && trim((string)$in['account_type']) !== '';
    $newType = $hasType ? norm_agent_account_type($in, $curType) : $curType;
    // Old app builds send account_type='business' on every profile edit —
    // never let that downgrade a doctor/tour/house-rent login role.
    if (in_array($curType, ['doctor','tour','house_rent'], true)
        && in_array($newType, ['business','personal'], true)) {
      $newType = $curType; $hasType = false;
    }
    if ($hasType) {
      $sets[] = 'account_type=?'; $vals[] = $newType;
      try {
        $rc = $pdo->query("SHOW COLUMNS FROM agents LIKE 'role'")->fetchAll();
        if ($rc) { $sets[] = 'role=?';
          $vals[] = $newType==='personal' ? 'user'
            : ($newType==='business' ? 'merchant' : $newType); }
      } catch (Throwable $ex) {}
    }
    if ($newType !== 'business') {
      if ($hasType || array_key_exists('business_category_id', $in)) {
        $sets[] = 'business_category_id=?'; $vals[] = null;
      }
    } elseif (array_key_exists('business_category_id', $in) || ($hasType && $curType !== 'business')) {
      $sets[] = 'business_category_id=?'; $vals[] = resolve_business_category_id($pdo, $in);
    }
    if (!$sets) fail('Nothing to update');
    $vals[] = $a['id'];
    $pdo->prepare("UPDATE agents SET ".implode(',', $sets)." WHERE id=?")->execute($vals);
    // Keep display code canonical for the (possibly healed) type.
    try {
      $pfx = ['business'=>'PDM-','doctor'=>'PDD-','tour'=>'PDT-','house_rent'=>'PDH-'][$newType] ?? null;
      if ($pfx) $pdo->prepare("UPDATE agents SET merchant_id=?, user_id=NULL WHERE id=?")
        ->execute([$pfx.str_pad((string)$a['id'],3,'0',STR_PAD_LEFT), $a['id']]);
      elseif ($newType === 'personal') $pdo->prepare("UPDATE agents SET user_id=?, merchant_id=NULL WHERE id=?")
        ->execute(['PD-'.str_pad((string)$a['id'],3,'0',STR_PAD_LEFT), $a['id']]);
    } catch (Throwable $ex) {}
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

  /* ---------------- Public app settings (admin settings table) ---------------- */
  if (($route === 'settings' || $route === 'app-settings') && $method === 'GET') {
    $s = [];
    try {
      foreach ($pdo->query("SELECT skey,svalue FROM settings")->fetchAll() as $r) $s[$r['skey']] = $r['svalue'];
    } catch (Throwable $ex) { $s = []; }
    $pub = [
      'app_name' => $s['app_name'] ?? $s['site_name'] ?? 'PriyoDeal',
      'site_name' => $s['site_name'] ?? $s['app_name'] ?? 'PriyoDeal',
      'support_whatsapp' => $s['support_whatsapp'] ?? null,
      'support_email' => $s['support_email'] ?? null,
      'support_phone' => $s['support_phone'] ?? $s['support_whatsapp'] ?? null,
      'currency' => $s['currency'] ?? 'BDT',
    ];
    out(['ok'=>true,'settings'=>$pub] + $pub);
  }

  /* ---------------- Products (own + global catalog) ---------------- */
  // Extra per-business fields accepted + returned on create/update/list.
  $prodExtra = ['expiry_date','batch_no','size','color','brand','shade','weight','barcode','warranty'];
  if ($route === 'products' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $mine = !empty($_GET['mine']);
    $where = "p.status='active' AND ".($mine ? "p.agent_id=?" : "(p.agent_id=? OR p.agent_id IS NULL)");
    $st = $pdo->prepare("SELECT COUNT(*) FROM products p WHERE $where");
    $st->execute([$a['id']]); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT p.id,p.agent_id,p.category_id,c.name category_name,p.name,p.name_bn,p.sku,
              p.price,p.cost_price,p.stock,p.unit,p.image_url,p.status,
              p.expiry_date,p.batch_no,p.size,p.color,p.brand,p.shade,p.weight,p.barcode,p.warranty,
              (p.agent_id = ?) AS is_own
            FROM products p LEFT JOIN categories c ON c.id=p.category_id
            WHERE $where ORDER BY p.name LIMIT $limit OFFSET $offset");
    $st->execute([$a['id'], $a['id']]);
    out(['ok'=>true,'products'=>array_map('product_format', attach_size_stock($pdo, $st->fetchAll())),
         'total'=>$total,'limit'=>$limit,'offset'=>$offset]);
  }
  if (($route === 'products' || $route === 'products/update') && $method === 'POST') {
    $a = require_merchant();
    $isUpdate = $route === 'products/update' || !empty($in['id']);
    $id = (int)($in['id'] ?? 0);
    if ($isUpdate) {
      if (!$id) fail('id required');
      $st = $pdo->prepare("SELECT id FROM products WHERE id=? AND agent_id=?"); $st->execute([$id, $a['id']]);
      if (!$st->fetch()) fail('Product not found', 404); // own only; global catalog is read-only
    }
    // Per-size stock (garments): validate up front, before any write.
    // When sent it wins over stock/size fields (see apply_size_stock).
    $hasSizeStock = array_key_exists('size_stock', $in) && $in['size_stock'] !== null;
    $sizeStock = $hasSizeStock ? parse_size_stock($in['size_stock']) : null;
    // Category: explicit id wins; else category name matched own/global, created own if new.
    $catSet = false; $cat = null;
    if (array_key_exists('category_id', $in) && $in['category_id'] !== '' && $in['category_id'] !== null) {
      $cat = valid_category($pdo, $in['category_id'], $a['id']); $catSet = true;
    } elseif (!empty($in['category']) && is_string($in['category'])) {
      $cname = trim($in['category']);
      $st = $pdo->prepare("SELECT id FROM categories WHERE name=? AND status='active'
        AND (agent_id=? OR agent_id IS NULL) ORDER BY agent_id IS NULL LIMIT 1");
      $st->execute([$cname, $a['id']]); $row = $st->fetch();
      if ($row) { $cat = (int)$row['id']; }
      else {
        $pdo->prepare("INSERT INTO categories(agent_id,name,status) VALUES(?,?,'active')")
          ->execute([$a['id'], $cname]);
        $cat = (int)$pdo->lastInsertId();
      }
      $catSet = true;
    }
    $price = alias_num($in, ['sell_price','price','sale_price'], null);
    $cost  = alias_num($in, ['buy_price','cost_price','purchase_price'], null);
    if (!$isUpdate) {
      $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
      $cols = ['agent_id','category_id','name','name_bn','sku','price','cost_price','stock','unit','image_url'];
      $vals = [$a['id'], $cat, $name, trim((string)($in['name_bn'] ?? '')) ?: null,
               trim((string)($in['sku'] ?? '')) ?: null, money($price ?? 0), money($cost ?? 0),
               (float)alias_num($in, ['stock','qty','quantity']), trim((string)($in['unit'] ?? 'pcs')) ?: 'pcs',
               trim((string)($in['image_url'] ?? $in['image'] ?? '')) ?: null];
      foreach ($prodExtra as $f) {
        if (array_key_exists($f, $in)) {
          $cols[] = $f;
          $vals[] = $f === 'expiry_date' && $in[$f]
            ? valid_date(substr((string)$in[$f], 0, 10), 'expiry_date')
            : (trim((string)$in[$f]) ?: null);
        }
      }
      $pdo->prepare("INSERT INTO products(".implode(',', $cols).",status) VALUES("
        .implode(',', array_fill(0, count($cols), '?')).",'active')")->execute($vals);
      $id = (int)$pdo->lastInsertId();
    } else {
      $sets = []; $vals = [];
      if (array_key_exists('name', $in)) { $v = trim((string)$in['name']); if (!$v) fail('name required'); $sets[]='name=?'; $vals[]=$v; }
      if (array_key_exists('name_bn', $in)) { $sets[]='name_bn=?'; $vals[]=trim((string)$in['name_bn']) ?: null; }
      if (array_key_exists('sku', $in)) { $sets[]='sku=?'; $vals[]=trim((string)$in['sku']) ?: null; }
      if ($catSet) { $sets[]='category_id=?'; $vals[]=$cat; }
      if ($price !== null) { $sets[]='price=?'; $vals[]=money($price); }
      if ($cost !== null) { $sets[]='cost_price=?'; $vals[]=money($cost); }
      if (isset($in['stock']) || isset($in['qty'])) { $sets[]='stock=?'; $vals[]=(float)alias_num($in, ['stock','qty','quantity']); }
      if (array_key_exists('unit', $in)) { $sets[]='unit=?'; $vals[]=trim((string)$in['unit']) ?: 'pcs'; }
      if (array_key_exists('image_url', $in) || array_key_exists('image', $in)) {
        $sets[]='image_url=?'; $vals[]=trim((string)($in['image_url'] ?? $in['image'])) ?: null;
      }
      foreach ($prodExtra as $f) {
        if (array_key_exists($f, $in)) {
          $sets[] = "$f=?";
          $vals[] = $f === 'expiry_date' && $in[$f]
            ? valid_date(substr((string)$in[$f], 0, 10), 'expiry_date')
            : (trim((string)$in[$f]) ?: null);
        }
      }
      if (array_key_exists('status', $in)) {
        if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
        $sets[]='status=?'; $vals[]=$in['status'];
      }
      if (!$sets && !$hasSizeStock) fail('Nothing to update');
      if ($sets) {
        $vals[] = $id; $vals[] = $a['id'];
        $pdo->prepare("UPDATE products SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
      }
    }
    // size_stock sent: replace size rows; stock = sum, size = in-stock list.
    if ($hasSizeStock) apply_size_stock($pdo, $id, $sizeStock);
    $st = $pdo->prepare("SELECT p.*,c.name category_name,(p.agent_id=?) AS is_own
      FROM products p LEFT JOIN categories c ON c.id=p.category_id WHERE p.id=?");
    $st->execute([$a['id'], $id]);
    $prod = $st->fetch(); $prod['size_stock'] = size_stock_rows($pdo, $id);
    out(['ok'=>true,'id'=>$id,'product'=>product_format($prod),
         'message'=>$isUpdate ? 'Product updated' : 'Product added'], $isUpdate ? 200 : 201);
  }
  if ($route === 'products/delete' && $method === 'POST') {
    $a = require_merchant(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM products WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Product not found', 404);
    $pdo->prepare("UPDATE products SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Product deleted']);
  }

  /* ---------------- Categories (own + global) ---------------- */
  if ($route === 'categories' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $st = $pdo->prepare("SELECT COUNT(*) FROM categories
      WHERE status='active' AND (agent_id=? OR agent_id IS NULL)");
    $st->execute([$a['id']]); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT id,agent_id,name,name_bn,status,(agent_id=?) AS is_own FROM categories
      WHERE status='active' AND (agent_id=? OR agent_id IS NULL) ORDER BY name LIMIT $limit OFFSET $offset");
    $st->execute([$a['id'], $a['id']]); $rows = $st->fetchAll();
    foreach ($rows as &$r) { $r['is_own'] = (bool)$r['is_own']; }
    out(['ok'=>true,'categories'=>$rows,'total'=>$total,'limit'=>$limit,'offset'=>$offset]);
  }
  if (($route === 'categories' || $route === 'categories/update') && $method === 'POST') {
    $a = require_merchant();
    $isUpdate = $route === 'categories/update' || !empty($in['id']);
    $name = trim((string)($in['name'] ?? ''));
    if ($isUpdate) {
      $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
      $chk = $pdo->prepare("SELECT id FROM categories WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
      if (!$chk->fetch()) fail('Category not found', 404); // own only
      $sets = []; $vals = [];
      if (array_key_exists('name', $in)) { if (!$name) fail('name required'); $sets[]='name=?'; $vals[]=$name; }
      if (array_key_exists('name_bn', $in)) { $sets[]='name_bn=?'; $vals[]=trim((string)$in['name_bn']) ?: null; }
      if (array_key_exists('status', $in)) {
        if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
        $sets[]='status=?'; $vals[]=$in['status'];
      }
      if (!$sets) fail('Nothing to update');
      $vals[] = $id; $vals[] = $a['id'];
      $pdo->prepare("UPDATE categories SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
      out(['ok'=>true,'id'=>$id,'message'=>'Category updated']);
    }
    if (!$name) fail('name required');
    $pdo->prepare("INSERT INTO categories(agent_id,name,name_bn,status) VALUES(?,?,?,'active')")
      ->execute([$a['id'], $name, trim((string)($in['name_bn'] ?? '')) ?: null]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Category added'], 201);
  }
  if ($route === 'categories/delete' && $method === 'POST') {
    $a = require_merchant(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM categories WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Category not found', 404);
    $pdo->prepare("UPDATE categories SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Category deleted']);
  }

  /* ---------------- Purchases (own) ---------------- */
  if ($route === 'purchases' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $st = $pdo->prepare("SELECT COUNT(*) FROM purchases WHERE agent_id=?");
    $st->execute([$a['id']]); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM purchases WHERE agent_id=? ORDER BY id DESC LIMIT $limit OFFSET $offset");
    $st->execute([$a['id']]); $rows = $st->fetchAll();
    if ($rows) {
      $ids = array_map(fn($r) => (int)$r['id'], $rows);
      $q = $pdo->query("SELECT * FROM purchase_items WHERE purchase_id IN (".implode(',', $ids).") ORDER BY id");
      $byPur = [];
      foreach ($q->fetchAll() as $it) {
        $it['buy_price'] = money($it['cost']); $it['cost_price'] = money($it['cost']);
        $it['cost'] = money($it['cost']); $it['subtotal'] = money($it['subtotal']);
        $byPur[(int)$it['purchase_id']][] = $it;
      }
      foreach ($rows as &$r) {
        $r['items'] = $byPur[(int)$r['id']] ?? [];
        $r['total'] = money($r['total']); $r['paid'] = money($r['paid']); $r['due'] = money($r['due']);
        $r['payable'] = $r['due']; $r['date'] = $r['entry_date'] ?? substr((string)$r['created_at'], 0, 10);
      }
    }
    $st = $pdo->prepare("SELECT COALESCE(SUM(due),0) FROM purchases WHERE agent_id=?");
    $st->execute([$a['id']]); $payable = money($st->fetchColumn());
    out(['ok'=>true,'purchases'=>$rows,'total'=>$total,'limit'=>$limit,'offset'=>$offset,
         'summary'=>['payable'=>$payable,'due'=>$payable]]);
  }
  if ($route === 'purchases' && $method === 'POST') {
    $a = require_merchant();
    $paid = money(alias_num($in, ['paid','paid_amount']));
    $items = $in['items'] ?? [];
    if ($items !== [] && !is_array($items)) fail('items must be a list');
    $idem = alias_str($in, ['idempotency_key','client_ref']);
    if ($idem) {
      $st = $pdo->prepare("SELECT * FROM purchases WHERE agent_id=? AND idempotency_key=? LIMIT 1");
      $st->execute([$a['id'], $idem]); $ex = $st->fetch();
      if ($ex) out(['ok'=>true,'duplicate'=>true,'id'=>(int)$ex['id'],'total'=>money($ex['total']),
                     'paid'=>money($ex['paid']),'due'=>money($ex['due'])]);
    }
    [$accId, $accType, $pm] = resolve_account($pdo, $a['id'], $in);
    $supplierMobile = alias_str($in, ['supplier_mobile','supplier_phone','mobile']);
    $pdo->beginTransaction();
    $party = resolve_party($pdo, $a['id'], $in, 'supplier', $supplierMobile);
    $total = 0.0; $lines = [];
    foreach ($items as $it) {
      if (!is_array($it)) fail('Each item must be an object');
      $pid = (int)($it['product_id'] ?? $it['id'] ?? 0);
      $qty = req_num($it, 'qty'); if ($qty <= 0) fail('qty must be > 0');
      // App sends buy_price; API name cost/cost_price. All accepted.
      $cost = money(alias_num($it, ['buy_price','cost','cost_price','purchase_price']));
      $sell = alias_num($it, ['sell_price','price'], null);
      if ($pid > 0) {
        // Stock increases only for the agent's OWN products.
        $st = $pdo->prepare("SELECT * FROM products WHERE id=? AND agent_id=? FOR UPDATE");
        $st->execute([$pid, $a['id']]); $p = $st->fetch();
        if (!$p) fail('Own product not found: '.$pid, 404);
        if ($cost <= 0) $cost = money($p['cost_price']); // fall back to known buy price
      } elseif (!empty($it['name'])) {
        // Named item without product: create own product so stock is tracked.
        $pdo->prepare("INSERT INTO products(agent_id,name,price,cost_price,stock,unit,status)
                       VALUES(?,?,?,?,0,?,'active')")
          ->execute([$a['id'], trim((string)$it['name']), money($sell ?? 0), $cost,
                     trim((string)($it['unit'] ?? 'pcs')) ?: 'pcs']);
        $pid = (int)$pdo->lastInsertId();
        $st = $pdo->prepare("SELECT * FROM products WHERE id=? FOR UPDATE");
        $st->execute([$pid]); $p = $st->fetch();
      } else {
        fail('Each item needs product_id or name');
      }
      $sub = money($qty * $cost); $total += $sub;
      $lines[] = [$p, $qty, $cost, $sub, $sell, trim((string)($it['unit'] ?? '')) ?: null,
                  norm_size($it['size'] ?? null)];
    }
    if (!$lines) $total = money(alias_num($in, ['total','total_amount','amount']));
    $total = money($total); $due = money(max(0, $total - $paid)); $change = money(max(0, $paid - $total));
    $pdo->prepare("INSERT INTO purchases(agent_id,supplier_name,supplier_id,supplier_mobile,total,paid,due,
                     payment_method,account_id,account_type,entry_date,idempotency_key,note)
                   VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)")
      ->execute([$a['id'],
                 alias_str($in, ['supplier_name','supplier']) ?? ($party['name'] ?? null),
                 $party ? (int)$party['id'] : null, $supplierMobile,
                 $total, $paid, $due, $pm, $accId, $accType, entry_date_of($in), $idem,
                 trim((string)($in['note'] ?? '')) ?: null]);
    $purchaseId = (int)$pdo->lastInsertId();
    foreach ($lines as [$p, $qty, $cost, $sub, $sell, $unit, $size]) {
      $pdo->prepare("INSERT INTO purchase_items(purchase_id,product_id,product_name,qty,cost,sell_price,unit,size,subtotal)
                     VALUES(?,?,?,?,?,?,?,?,?)")
        ->execute([$purchaseId, $p['id'], $p['name'], $qty, $cost,
                   $sell === null ? null : money($sell), $unit, $size, $sub]);
      $sets = 'stock=stock+?'; $vals = [$qty];
      if ($cost > 0) { $sets .= ', cost_price=?'; $vals[] = $cost; }
      if ($sell !== null && $sell > 0) { $sets .= ', price=?'; $vals[] = money($sell); }
      $vals[] = $p['id']; $vals[] = $a['id'];
      $pdo->prepare("UPDATE products SET $sets WHERE id=? AND agent_id=?")->execute($vals);
      // Sized purchase: that size row grows too (created if new).
      if ($size !== null) adjust_size_stock($pdo, (int)$p['id'], $size, $qty, true);
    }
    if ($party) party_due_delta($pdo, (int)$party['id'], $a['id'], $due); // supplier payable
    $pdo->commit();
    out(['ok'=>true,'id'=>$purchaseId,'total'=>$total,'paid'=>$paid,'due'=>$due,'payable'=>$due,
         'change'=>$change,'party_id'=>$party ? (int)$party['id'] : null], 201);
  }

  /* ---------------- Staff (own) ---------------- */
  if ($route === 'staff' && $method === 'GET') {
    $a = require_merchant(); [$limit, $offset] = paging();
    $where = "agent_id=?".(empty($_GET['all']) ? " AND status='active'" : "");
    $st = $pdo->prepare("SELECT COUNT(*) FROM staff WHERE $where");
    $st->execute([$a['id']]); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM staff WHERE $where ORDER BY name LIMIT $limit OFFSET $offset");
    $st->execute([$a['id']]);
    out(['ok'=>true,'staff'=>array_map('staff_format', $st->fetchAll()),
         'total'=>$total,'limit'=>$limit,'offset'=>$offset]);
  }
  if (($route === 'staff' || $route === 'staff/update') && $method === 'POST') {
    $a = require_merchant();
    $isUpdate = $route === 'staff/update' || !empty($in['id']);
    $perm = $in['permissions'] ?? $in['permission'] ?? $in['permissions_summary'] ?? null;
    if (is_array($perm)) $perm = json_encode($perm, JSON_UNESCAPED_UNICODE);
    if ($isUpdate) {
      $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
      $chk = $pdo->prepare("SELECT id FROM staff WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
      if (!$chk->fetch()) fail('Staff not found', 404);
      $sets = []; $vals = [];
      if (array_key_exists('name', $in)) { $v=trim((string)$in['name']); if (!$v) fail('name required'); $sets[]='name=?'; $vals[]=$v; }
      if (array_key_exists('mobile', $in) || array_key_exists('phone', $in)) {
        $sets[]='mobile=?'; $vals[]=alias_str($in, ['mobile','phone']);
      }
      if (array_key_exists('role', $in)) { $sets[]='role=?'; $vals[]=trim((string)$in['role']) ?: null; }
      if (isset($in['salary'])) { $sets[]='salary=?'; $vals[]=money(alias_num($in, ['salary'])); }
      if ($perm !== null) { $sets[]='permissions=?'; $vals[]=trim((string)$perm) ?: null; }
      if (array_key_exists('email', $in)) { $sets[]='email=?'; $vals[]=trim((string)$in['email']) ?: null; }
      if (array_key_exists('address', $in)) { $sets[]='address=?'; $vals[]=trim((string)$in['address']) ?: null; }
      if (array_key_exists('status', $in)) {
        if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
        $sets[]='status=?'; $vals[]=$in['status'];
      }
      if (!$sets) fail('Nothing to update');
      $vals[] = $id; $vals[] = $a['id'];
      $pdo->prepare("UPDATE staff SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
      out(['ok'=>true,'id'=>$id,'message'=>'Staff updated']);
    }
    $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
    $pdo->prepare("INSERT INTO staff(agent_id,name,mobile,role,salary,permissions,email,address,status)
                   VALUES(?,?,?,?,?,?,?,?,'active')")
      ->execute([$a['id'], $name, alias_str($in, ['mobile','phone']),
                 trim((string)($in['role'] ?? '')) ?: null, money(alias_num($in, ['salary'])),
                 $perm === null ? null : (trim((string)$perm) ?: null),
                 trim((string)($in['email'] ?? '')) ?: null,
                 trim((string)($in['address'] ?? '')) ?: null]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Staff added'], 201);
  }
  if ($route === 'staff/delete' && $method === 'POST') {
    $a = require_merchant(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM staff WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Staff not found', 404);
    $pdo->prepare("UPDATE staff SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Staff deleted']);
  }

  /* ---------------- Dashboard (agent scoped, cancelled excluded) ---------------- */
  if ($route === 'dashboard' && $method === 'GET') {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT COUNT(*) orders, COALESCE(SUM(total),0) sales, COALESCE(SUM(due),0) due,
        COALESCE(SUM(CASE WHEN DATE_FORMAT(created_at,'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m') THEN total ELSE 0 END),0) monthly_sales,
        COALESCE(SUM(CASE WHEN DATE_FORMAT(created_at,'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m') THEN 1 ELSE 0 END),0) monthly_orders,
        COALESCE(SUM(CASE WHEN DATE(created_at)=CURDATE() THEN total ELSE 0 END),0) today_sales
      FROM orders WHERE agent_id=? AND status<>'cancelled'");
    $st->execute([$a['id']]); $s = $st->fetch();
    $st = $pdo->prepare("SELECT
        COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END),0) cash_income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) cash_expense,
        COALESCE(SUM(CASE WHEN type='income' AND DATE_FORMAT(entry_date,'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m') THEN amount ELSE 0 END),0) m_income,
        COALESCE(SUM(CASE WHEN type='expense' AND DATE_FORMAT(entry_date,'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m') THEN amount ELSE 0 END),0) m_expense
      FROM cashbook WHERE agent_id=?
        AND (ref_type IS NULL OR ref_type NOT IN ('order','purchase'))");
    $st->execute([$a['id']]); $c = $st->fetch();
    $st = $pdo->prepare("SELECT COALESCE(SUM(due),0) payable,
        COALESCE(SUM(CASE WHEN DATE_FORMAT(COALESCE(entry_date,created_at),'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m') THEN paid ELSE 0 END),0) m_paid
      FROM purchases WHERE agent_id=?");
    $st->execute([$a['id']]); $pur = $st->fetch();
    $st = $pdo->prepare("SELECT COALESCE(SUM(paid),0) FROM orders WHERE agent_id=?
      AND status<>'cancelled' AND DATE_FORMAT(created_at,'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m')");
    $st->execute([$a['id']]); $mOrderPaid = (float)$st->fetchColumn();
    // Allocated due collections already sit in cashbook income + order paid;
    // subtract once so monthly_income is cash actually received.
    $st = $pdo->prepare("SELECT allocations FROM party_payments WHERE agent_id=?
      AND kind='payment' AND allocations IS NOT NULL
      AND DATE_FORMAT(entry_date,'%Y-%m')=DATE_FORMAT(NOW(),'%Y-%m')");
    $st->execute([$a['id']]); $mAlloc = 0.0;
    foreach ($st->fetchAll() as $r) {
      foreach (json_decode($r['allocations'], true) ?: [] as $al) {
        if (($al['sign'] ?? -1) < 0) $mAlloc += (float)($al['amount'] ?? 0);
      }
    }
    $st = $pdo->prepare("SELECT COUNT(*) product_count,
        COALESCE(SUM(agent_id=?),0) own_product_count,
        COALESCE(SUM(agent_id=? AND stock<=5),0) low_stock_count
      FROM products WHERE status='active' AND (agent_id=? OR agent_id IS NULL)");
    $st->execute([$a['id'], $a['id'], $a['id']]); $p = $st->fetch();
    $st = $pdo->prepare("SELECT
        COALESCE(SUM(CASE WHEN type='customer' THEN due_amount ELSE 0 END),0) receivable,
        COALESCE(SUM(CASE WHEN type='supplier' THEN due_amount ELSE 0 END),0) party_payable
      FROM parties WHERE agent_id=? AND status='active'");
    $st->execute([$a['id']]); $pty = $st->fetch();
    $bal = balances($pdo, $a['id']);
    out(['ok'=>true,'summary'=>[
      'orders'=>(int)$s['orders'], 'sales'=>money($s['sales']), 'total_sales'=>money($s['sales']),
      'monthly_sales'=>money($s['monthly_sales']), 'monthly_orders'=>(int)$s['monthly_orders'],
      'today_sales'=>money($s['today_sales']), 'due'=>money($s['due']),
      'payable'=>money($pur['payable']),
      'receivable'=>money($pty['receivable']), 'party_payable'=>money($pty['party_payable']),
      'cash_income'=>money($c['cash_income']), 'cash_expense'=>money($c['cash_expense']),
      'monthly_income'=>money($mOrderPaid + $c['m_income'] - $mAlloc),
      'monthly_expenses'=>money($pur['m_paid'] + $c['m_expense']),
      'cash_balance'=>$bal['cash'], 'bank_balance'=>$bal['bank'], 'mfs_balance'=>$bal['mfs'],
      'total_balance'=>$bal['total'],
      'product_count'=>(int)$p['product_count'], 'own_product_count'=>(int)$p['own_product_count'],
      'low_stock_count'=>(int)$p['low_stock_count'],
    ]]);
  }

  /* ---------------- Orders (own; own/global products) ---------------- */
  if ($route === 'orders' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $where = "agent_id=?"; $args = [$a['id']];
    if (!empty($_GET['status'])) { $where .= " AND status=?"; $args[] = (string)$_GET['status']; }
    $st = $pdo->prepare("SELECT COUNT(*) FROM orders WHERE $where");
    $st->execute($args); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM orders WHERE $where ORDER BY id DESC LIMIT $limit OFFSET $offset");
    $st->execute($args); $rows = $st->fetchAll();
    if ($rows) {
      $ids = array_map(fn($r) => (int)$r['id'], $rows);
      $q = $pdo->query("SELECT * FROM order_items WHERE order_id IN (".implode(',', $ids).") ORDER BY id");
      $byOrd = [];
      foreach ($q->fetchAll() as $it) {
        $it['name'] = $it['product_name'];
        $it['price'] = money($it['price']); $it['sell_price'] = $it['price'];
        $it['subtotal'] = money($it['subtotal']); $it['qty'] = (float)$it['qty'];
        $byOrd[(int)$it['order_id']][] = $it;
      }
      foreach ($rows as &$r) {
        $r['items'] = $byOrd[(int)$r['id']] ?? [];
        foreach (['subtotal','discount','delivery_charge','vat','total','paid','due'] as $k) $r[$k] = money($r[$k] ?? 0);
        $r['vat_amount'] = $r['vat']; $r['invoice_no'] = 'INV-'.$r['id'];
        $r['date'] = substr((string)$r['created_at'], 0, 10);
        $r['account'] = $r['account_type'];
      }
    }
    out(['ok'=>true,'orders'=>$rows,'total'=>$total,'limit'=>$limit,'offset'=>$offset]);
  }
  if ($route === 'orders' && $method === 'POST') {
    $a = agent_auth(); $items = $in['items'] ?? [];
    if (!is_array($items) || !$items) fail('items required');
    $paid = money(alias_num($in, ['paid','paid_amount']));
    $discount = money(alias_num($in, ['discount']));
    $delivery = money(alias_num($in, ['delivery_charge','delivery']));
    $vat = money(alias_num($in, ['vat','vat_amount']));
    [$accId, $accType, $pm] = resolve_account($pdo, $a['id'], $in);
    $idem = alias_str($in, ['idempotency_key','client_ref']);
    if ($idem) {
      $st = $pdo->prepare("SELECT * FROM orders WHERE agent_id=? AND idempotency_key=? LIMIT 1");
      $st->execute([$a['id'], $idem]); $ex = $st->fetch();
      if ($ex) out(['ok'=>true,'duplicate'=>true,'order_id'=>(int)$ex['id'],'id'=>(int)$ex['id'],
        'invoice_no'=>'INV-'.$ex['id'],'subtotal'=>money($ex['subtotal']),'discount'=>money($ex['discount']),
        'delivery_charge'=>money($ex['delivery_charge']),'vat'=>money($ex['vat']),
        'total'=>money($ex['total']),'paid'=>money($ex['paid']),'due'=>money($ex['due']),'change'=>0.0]);
    }
    $custMobile = alias_str($in, ['customer_mobile','customer_phone','mobile','phone']);
    // P0: app Customer (PD-) link alada, party_id merchant buyer record alada.
    require_once dirname(__DIR__).'/includes/p0.php'; pd_p0_schema($pdo);
    $custUserId = (int)($in['customer_user_id'] ?? 0) ?: null;
    if (!$custUserId && $custMobile) {
      $st=$pdo->prepare("SELECT id FROM agents WHERE account_type='personal' AND mobile=? LIMIT 1");
      $st->execute([$custMobile]); $custUserId=(int)($st->fetchColumn()?:0)?:null;
    }
    $pdo->beginTransaction();
    $party = resolve_party($pdo, $a['id'], $in, 'customer', $custMobile);
    $subtotal = 0.0; $lines = [];
    $reserved = []; $reservedSize = []; // same product twice in one order
    foreach ($items as $it) {
      if (!is_array($it)) fail('Each item must be an object');
      $pid = (int)($it['product_id'] ?? $it['id'] ?? 0);
      $qty = req_num($it, 'qty'); if ($qty <= 0) fail('qty must be > 0');
      $st = $pdo->prepare("SELECT * FROM products WHERE id=? AND status='active'
        AND (agent_id=? OR agent_id IS NULL) FOR UPDATE");
      $st->execute([$pid, $a['id']]); $p = $st->fetch();
      if (!$p) fail('Product not found: '.$pid, 404);
      $size = norm_size($it['size'] ?? null);
      $sizeRows = size_stock_rows($pdo, $pid, true);
      if ($sizeRows) {
        // Size-tracked product: size is required so per-size stock stays true.
        if ($size === null) {
          fail('Size select korun / Please select size: '.$p['name']
            .' ('.implode(',', array_keys($sizeRows)).')');
        }
        if (!array_key_exists($size, $sizeRows)) {
          fail('Ei size nai / Size not available: '.$p['name'].' ('.$size.')');
        }
        if ($sizeRows[$size] - ($reservedSize[$pid][$size] ?? 0) < $qty) {
          fail('Stock kom: '.$p['name'].' ('.$size.')');
        }
        $reservedSize[$pid][$size] = ($reservedSize[$pid][$size] ?? 0) + $qty;
      }
      if ((float)$p['stock'] - ($reserved[$pid] ?? 0) < $qty) fail('Stock kom: '.$p['name']);
      $reserved[$pid] = ($reserved[$pid] ?? 0) + $qty;
      // Custom price per item (price/sell_price/unit_price) wins over catalog price.
      $unitPrice = alias_num($it, ['price','sell_price','unit_price'], null);
      $unitPrice = $unitPrice === null ? money($p['price']) : money($unitPrice);
      $sub = money($qty * $unitPrice); $subtotal += $sub;
      $lines[] = [$p, $qty, $unitPrice, $sub, $size, !empty($sizeRows)];
    }
    $subtotal = money($subtotal);
    if ($discount > $subtotal + $delivery + $vat) fail('discount cannot be more than subtotal+delivery+vat');
    $total = money(max(0, $subtotal - $discount + $delivery + $vat));
    $due = money(max(0, $total - $paid)); $change = money(max(0, $paid - $total));
    $status = (string)($in['status'] ?? 'pending');
    if (!in_array($status, ['pending','confirmed','delivered'], true)) fail('Invalid status');
    $createdAt = null;
    $dateIn = alias_str($in, ['order_date','date','entry_date']);
    if ($dateIn) $createdAt = valid_date(substr($dateIn, 0, 10)).' '.date('H:i:s');
    $pdo->prepare("INSERT INTO orders(agent_id,customer_user_id,customer_name,customer_mobile,customer_address,party_id,
                     subtotal,discount,delivery_charge,vat,total,paid,due,payment_method,
                     account_id,account_type,idempotency_key,status,note,created_at)
                   VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,COALESCE(?,NOW()))")
      ->execute([$a['id'], $custUserId, alias_str($in, ['customer_name','customer']) ?? ($party['name'] ?? null),
                 $custMobile, alias_str($in, ['customer_address','address']),
                 $party ? (int)$party['id'] : null,
                 $subtotal, $discount, $delivery, $vat, $total, $paid, $due, $pm,
                 $accId, $accType, $idem, $status,
                 trim((string)($in['note'] ?? '')) ?: null, $createdAt]);
    $oid = (int)$pdo->lastInsertId();
    foreach ($lines as [$p, $qty, $unitPrice, $sub, $size, $sizeTracked]) {
      $pdo->prepare("INSERT INTO order_items(order_id,product_id,product_name,qty,price,unit,size,subtotal)
                     VALUES(?,?,?,?,?,?,?,?)")
        ->execute([$oid, $p['id'], $p['name'], $qty, $unitPrice, $p['unit'] ?? null, $size, $sub]);
      $pdo->prepare("UPDATE products SET stock=stock-? WHERE id=? AND (agent_id=? OR agent_id IS NULL)")
        ->execute([$qty, $p['id'], $a['id']]);
      if ($sizeTracked && $size !== null) {
        adjust_size_stock($pdo, (int)$p['id'], $size, -$qty, false);
      }
    }
    if ($party) party_due_delta($pdo, (int)$party['id'], $a['id'], $due);
    $pdo->commit(); log_activity('agent', $a['id'], 'order_create', (string)$oid);
    $order = ['id'=>$oid,'invoice_no'=>'INV-'.$oid,'subtotal'=>$subtotal,'discount'=>$discount,
      'delivery_charge'=>$delivery,'vat'=>$vat,'vat_amount'=>$vat,'total'=>$total,
      'paid'=>$paid,'due'=>$due,'change'=>$change,'payment_method'=>$pm,'account_type'=>$accType,
      'account_id'=>$accId,'party_id'=>$party ? (int)$party['id'] : null,'status'=>$status];
    out(['ok'=>true,'order_id'=>$oid,'order'=>$order] + $order, 201);
  }
  if (($route === 'orders/update' || $route === 'orders/status' || $route === 'orders/cancel') && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? $in['order_id'] ?? 0); if (!$id) fail('id required');
    $pdo->beginTransaction();
    $st = $pdo->prepare("SELECT * FROM orders WHERE id=? AND agent_id=? FOR UPDATE");
    $st->execute([$id, $a['id']]); $o = $st->fetch();
    if (!$o) fail('Order not found', 404);
    $newStatus = $route === 'orders/cancel' ? 'cancelled' : (string)($in['status'] ?? $o['status']);
    if (!in_array($newStatus, ['pending','confirmed','delivered','cancelled'], true)) fail('Invalid status');
    if ($o['status'] === 'cancelled' && $newStatus !== 'cancelled') fail('Cancelled order cannot be reopened');
    $sets = []; $vals = [];
    if ($newStatus !== $o['status']) {
      $sets[] = 'status=?'; $vals[] = $newStatus;
      if ($newStatus === 'cancelled') {
        // Restock once (transition only) + drop party due by outstanding due.
        $q = $pdo->prepare("SELECT product_id,qty,size FROM order_items WHERE order_id=?");
        $q->execute([$id]);
        foreach ($q->fetchAll() as $it) {
          if ($it['product_id']) {
            $pdo->prepare("UPDATE products SET stock=stock+? WHERE id=? AND (agent_id=? OR agent_id IS NULL)")
              ->execute([$it['qty'], $it['product_id'], $a['id']]);
            restock_size_stock($pdo, (int)$it['product_id'],
              norm_size($it['size'] ?? null), (float)$it['qty']);
          }
        }
        if ($o['party_id']) party_due_delta($pdo, (int)$o['party_id'], $a['id'], -money($o['due']));
      }
    }
    if (isset($in['paid']) || isset($in['paid_amount'])) {
      if ($newStatus === 'cancelled') fail('Cannot take payment on cancelled order');
      $newPaid = money(alias_num($in, ['paid','paid_amount']));
      $newDue = money(max(0, money($o['total']) - $newPaid));
      if ($o['party_id']) party_due_delta($pdo, (int)$o['party_id'], $a['id'], $newDue - money($o['due']));
      $sets[] = 'paid=?'; $vals[] = $newPaid; $sets[] = 'due=?'; $vals[] = $newDue;
      $o['paid'] = $newPaid; $o['due'] = $newDue;
    }
    if (array_key_exists('note', $in)) { $sets[]='note=?'; $vals[]=trim((string)$in['note']) ?: null; }
    if ($sets) {
      $vals[] = $id; $vals[] = $a['id'];
      $pdo->prepare("UPDATE orders SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
    }
    $pdo->commit();
    out(['ok'=>true,'id'=>$id,'status'=>$newStatus,'paid'=>money($o['paid']),'due'=>money($o['due']),
         'message'=>'Order updated']);
  }

  /* ---------------- Cashbook (own) ---------------- */
  if ($route === 'cashbook' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $where = "agent_id=?"; $args = [$a['id']];
    if (!empty($_GET['type'])) {
      $t = strtolower((string)$_GET['type']);
      $where .= " AND type=?"; $args[] = in_array($t, ['in','income'], true) ? 'income' : 'expense';
    }
    if (!empty($_GET['account_type'])) { $where .= " AND account_type=?"; $args[] = norm_account_type($_GET['account_type']); }
    if (!empty($_GET['from'])) { $where .= " AND entry_date>=?"; $args[] = valid_date((string)$_GET['from'], 'from'); }
    if (!empty($_GET['to'])) { $where .= " AND entry_date<=?"; $args[] = valid_date((string)$_GET['to'], 'to'); }
    $st = $pdo->prepare("SELECT COUNT(*) FROM cashbook WHERE $where");
    $st->execute($args); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM cashbook WHERE $where ORDER BY entry_date DESC,id DESC LIMIT $limit OFFSET $offset");
    $st->execute($args); $rows = array_map('cashbook_format', $st->fetchAll());
    $st = $pdo->prepare("SELECT
        COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END),0) income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) expense
      FROM cashbook WHERE agent_id=?");
    $st->execute([$a['id']]); $s = $st->fetch();
    $bal = balances($pdo, $a['id']);
    out(['ok'=>true,'cashbook'=>$rows,'total'=>$total,'limit'=>$limit,'offset'=>$offset,
         'summary'=>[
           'income'=>money($s['income']), 'expense'=>money($s['expense']),
           'balance'=>$bal['total'], 'cash_balance'=>$bal['cash'],
           'bank_balance'=>$bal['bank'], 'mfs_balance'=>$bal['mfs'],
         ]]);
  }
  if (($route === 'cashbook' || $route === 'cashbook/update') && $method === 'POST') {
    $a = agent_auth();
    $isUpdate = $route === 'cashbook/update' || !empty($in['id']);
    // App sends in/out; API stores income/expense. Both accepted.
    $typeRaw = strtolower(trim((string)($in['type'] ?? $in['direction'] ?? '')));
    $typeMap = ['in'=>'income','income'=>'income','credit'=>'income','cashin'=>'income',
                'out'=>'expense','expense'=>'expense','debit'=>'expense','cashout'=>'expense','drawings'=>'expense'];
    $type = $typeMap[$typeRaw] ?? null;
    if (!$isUpdate && $type === null) fail('type must be in/out or income/expense');
    if ($isUpdate && $typeRaw !== '' && $type === null) fail('type must be in/out or income/expense');
    [$accId, $accType, $pm] = resolve_account($pdo, $a['id'], $in);
    $partyId = (int)($in['party_id'] ?? 0) ?: null;
    if ($partyId) {
      $chk = $pdo->prepare("SELECT id FROM parties WHERE id=? AND agent_id=?");
      $chk->execute([$partyId, $a['id']]); if (!$chk->fetch()) fail('Party not found', 404);
    }
    if ($isUpdate) {
      $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
      $chk = $pdo->prepare("SELECT id FROM cashbook WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
      if (!$chk->fetch()) fail('Cashbook entry not found', 404);
      $sets = []; $vals = [];
      if ($type !== null) { $sets[]='type=?'; $vals[]=$type; }
      if (isset($in['amount'])) {
        $amt = money(alias_num($in, ['amount'])); if ($amt <= 0) fail('amount must be > 0');
        $sets[]='amount=?'; $vals[]=$amt;
      }
      if (array_key_exists('title', $in)) { $sets[]='title=?'; $vals[]=trim((string)$in['title']) ?: null; }
      if (array_key_exists('category', $in)) { $sets[]='category=?'; $vals[]=trim((string)$in['category']) ?: null; }
      if (array_key_exists('note', $in)) { $sets[]='note=?'; $vals[]=trim((string)$in['note']) ?: null; }
      if (isset($in['entry_date']) || isset($in['date'])) { $sets[]='entry_date=?'; $vals[]=entry_date_of($in); }
      if (isset($in['account_id']) || isset($in['account']) || isset($in['account_type'])
          || isset($in['payment_method']) || isset($in['method'])) {
        $sets[]='account_id=?'; $vals[]=$accId;
        $sets[]='account_type=?'; $vals[]=$accType;
        $sets[]='payment_method=?'; $vals[]=$pm;
      }
      if (array_key_exists('party_id', $in)) { $sets[]='party_id=?'; $vals[]=$partyId; }
      if (array_key_exists('party_name', $in) || array_key_exists('party', $in)) {
        $sets[]='party_name=?'; $vals[]=alias_str($in, ['party_name','party']);
      }
      if (!$sets) fail('Nothing to update');
      $vals[] = $id; $vals[] = $a['id'];
      $pdo->prepare("UPDATE cashbook SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
      out(['ok'=>true,'id'=>$id,'message'=>'Cashbook updated']);
    }
    $amount = money(alias_num($in, ['amount'], null) ?? fail('amount required'));
    if ($amount <= 0) fail('amount must be > 0');
    $title = alias_str($in, ['title','name']);
    $category = alias_str($in, ['category']) ?? $title;
    $pdo->prepare("INSERT INTO cashbook(agent_id,type,title,category,amount,note,entry_date,
                     account_id,account_type,payment_method,party_id,party_name)
                   VALUES(?,?,?,?,?,?,?,?,?,?,?,?)")
      ->execute([$a['id'], $type, $title, $category, $amount,
                 trim((string)($in['note'] ?? '')) ?: null, entry_date_of($in),
                 $accId, $accType, $pm, $partyId, alias_str($in, ['party_name','party'])]);
    $cid = (int)$pdo->lastInsertId();
    $st = $pdo->prepare("SELECT * FROM cashbook WHERE id=?"); $st->execute([$cid]);
    out(['ok'=>true,'id'=>$cid,'entry'=>cashbook_format($st->fetch())], 201);
  }
  if ($route === 'cashbook/delete' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM cashbook WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Cashbook entry not found', 404);
    $pdo->prepare("DELETE FROM cashbook WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Cashbook entry deleted']);
  }

  /* ---------------- Parties (customer/supplier ledger, own) ---------------- */
  if ($route === 'parties' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $where = "agent_id=? AND status='active'"; $args = [$a['id']];
    if (!empty($_GET['type']) && in_array($_GET['type'], ['customer','supplier'], true)) {
      $where .= " AND type=?"; $args[] = $_GET['type'];
    }
    if (!empty($_GET['all'])) $where = "agent_id=?";
    $st = $pdo->prepare("SELECT COUNT(*) FROM parties WHERE $where");
    $st->execute($args); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM parties WHERE $where ORDER BY name LIMIT $limit OFFSET $offset");
    $st->execute($args);
    out(['ok'=>true,'parties'=>array_map('party_format', $st->fetchAll()),
         'total'=>$total,'limit'=>$limit,'offset'=>$offset]);
  }
  if (($route === 'parties' || $route === 'parties/update') && $method === 'POST') {
    $a = agent_auth();
    $isUpdate = $route === 'parties/update' || !empty($in['id']);
    if ($isUpdate) {
      $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
      $chk = $pdo->prepare("SELECT id FROM parties WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
      if (!$chk->fetch()) fail('Party not found', 404);
      $sets = []; $vals = [];
      if (array_key_exists('name', $in)) { $v=trim((string)$in['name']); if (!$v) fail('name required'); $sets[]='name=?'; $vals[]=$v; }
      if (array_key_exists('type', $in)) {
        if (!in_array($in['type'], ['customer','supplier'], true)) fail('type must be customer/supplier');
        $sets[]='type=?'; $vals[]=$in['type'];
      }
      if (isset($in['mobile']) || isset($in['phone'])) { $sets[]='mobile=?'; $vals[]=alias_str($in, ['mobile','phone']); }
      if (array_key_exists('email', $in)) { $sets[]='email=?'; $vals[]=trim((string)$in['email']) ?: null; }
      if (array_key_exists('address', $in)) { $sets[]='address=?'; $vals[]=trim((string)$in['address']) ?: null; }
      if (array_key_exists('note', $in)) { $sets[]='note=?'; $vals[]=trim((string)$in['note']) ?: null; }
      // Explicit due correction (app dueBalance sign: supplier negative).
      $dueIn = alias_num($in, ['due_amount','opening_due'], null);
      if ($dueIn === null && isset($in['due_balance']) && is_numeric($in['due_balance'])) {
        $dueIn = abs((float)$in['due_balance']);
      }
      if ($dueIn !== null) { $sets[]='due_amount=?'; $vals[]=money($dueIn); }
      if (array_key_exists('status', $in)) {
        if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
        $sets[]='status=?'; $vals[]=$in['status'];
      }
      if (!$sets) fail('Nothing to update');
      $vals[] = $id; $vals[] = $a['id'];
      $pdo->prepare("UPDATE parties SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
      $st = $pdo->prepare("SELECT * FROM parties WHERE id=?"); $st->execute([$id]);
      out(['ok'=>true,'id'=>$id,'party'=>party_format($st->fetch()),'message'=>'Party updated']);
    }
    $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
    $type = (string)($in['type'] ?? 'customer');
    if (!in_array($type, ['customer','supplier'], true)) fail('type must be customer/supplier');
    $opening = alias_num($in, ['opening_due','due_amount'], null);
    if ($opening === null && isset($in['due_balance']) && is_numeric($in['due_balance'])) {
      $opening = abs((float)$in['due_balance']);
    }
    $opening = money($opening ?? 0);
    $pdo->prepare("INSERT INTO parties(agent_id,type,name,mobile,email,address,opening_due,due_amount,note,status)
                   VALUES(?,?,?,?,?,?,?,?,?,'active')")
      ->execute([$a['id'], $type, $name, alias_str($in, ['mobile','phone']),
                 trim((string)($in['email'] ?? '')) ?: null,
                 trim((string)($in['address'] ?? '')) ?: null,
                 $opening, $opening, trim((string)($in['note'] ?? '')) ?: null]);
    $id = (int)$pdo->lastInsertId();
    $st = $pdo->prepare("SELECT * FROM parties WHERE id=?"); $st->execute([$id]);
    out(['ok'=>true,'id'=>$id,'party'=>party_format($st->fetch()),'message'=>'Party added'], 201);
  }
  if ($route === 'parties/delete' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM parties WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Party not found', 404);
    $pdo->prepare("UPDATE parties SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Party deleted']);
  }
  if (($route === 'parties/payment' || $route === 'parties/credit') && $method === 'POST') {
    $a = agent_auth();
    $isCredit = $route === 'parties/credit';
    $pid = (int)($in['party_id'] ?? $in['id'] ?? 0); if (!$pid) fail('party_id required');
    $amount = money(alias_num($in, ['amount'], null) ?? fail('amount required'));
    if ($amount <= 0) fail('amount must be > 0');
    [$accId, $accType, $pm] = resolve_account($pdo, $a['id'], $in);
    $date = entry_date_of($in);
    $pdo->beginTransaction();
    $st = $pdo->prepare("SELECT * FROM parties WHERE id=? AND agent_id=? AND status='active' FOR UPDATE");
    $st->execute([$pid, $a['id']]); $party = $st->fetch();
    if (!$party) fail('Party not found', 404);
    $isSupplier = $party['type'] === 'supplier';
    $cashbookId = null; $applied = $amount; $excess = 0.0; $allocations = [];
    if ($isCredit) {
      // New due (baki) without cash movement.
      $pdo->prepare("UPDATE parties SET due_amount=due_amount+? WHERE id=? AND agent_id=?")
        ->execute([$amount, $pid, $a['id']]);
    } else {
      $applied = money(min($amount, money($party['due_amount'])));
      $excess = money($amount - $applied);
      $pdo->prepare("UPDATE parties SET due_amount=GREATEST(due_amount-?,0) WHERE id=? AND agent_id=?")
        ->execute([$applied, $pid, $a['id']]);
      // Allocate to oldest open orders/purchases so dashboard due drops too.
      $left = $applied; $allocations = [];
      if ($left > 0 && !$isSupplier) {
        $q = $pdo->prepare("SELECT id,paid,due,account_id,account_type FROM orders WHERE agent_id=? AND status<>'cancelled'
          AND due>0 AND (party_id=? OR (? IS NOT NULL AND customer_mobile=?)) ORDER BY id FOR UPDATE");
        $q->execute([$a['id'], $pid, $party['mobile'], $party['mobile']]);
        foreach ($q->fetchAll() as $o) {
          if ($left <= 0) break;
          $pay = money(min($left, money($o['due'])));
          $pdo->prepare("UPDATE orders SET paid=paid+?, due=due-? WHERE id=? AND agent_id=?")
            ->execute([$pay, $pay, $o['id'], $a['id']]);
          $allocations[] = ['order_id'=>(int)$o['id'],'amount'=>$pay,'sign'=>-1,
            'account_id'=>$o['account_id'] ? (int)$o['account_id'] : null,
            'account_type'=>$o['account_type']];
          $left = money($left - $pay);
        }
      } elseif ($left > 0 && $isSupplier) {
        $q = $pdo->prepare("SELECT id,paid,due,account_id,account_type FROM purchases WHERE agent_id=? AND due>0
          AND (supplier_id=? OR (? IS NOT NULL AND supplier_mobile=?)) ORDER BY id FOR UPDATE");
        $q->execute([$a['id'], $pid, $party['mobile'], $party['mobile']]);
        foreach ($q->fetchAll() as $o) {
          if ($left <= 0) break;
          $pay = money(min($left, money($o['due'])));
          $pdo->prepare("UPDATE purchases SET paid=paid+?, due=due-? WHERE id=? AND agent_id=?")
            ->execute([$pay, $pay, $o['id'], $a['id']]);
          $allocations[] = ['purchase_id'=>(int)$o['id'],'amount'=>$pay,'sign'=>1,
            'account_id'=>$o['account_id'] ? (int)$o['account_id'] : null,
            'account_type'=>$o['account_type']];
          $left = money($left - $pay);
        }
      }
      // Real cash movement in the payment account (counted in balances;
      // allocations offset the bill bucket so nothing double counts).
      $pdo->prepare("INSERT INTO cashbook(agent_id,type,title,category,amount,note,entry_date,
                       account_id,account_type,payment_method,party_id,party_name,ref_type,ref_id)
                     VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)")
        ->execute([$a['id'], $isSupplier ? 'expense' : 'income',
                   $party['name'].($isSupplier ? ' (দিলাম/পরিশোধ)' : ' (পেলাম)'),
                   $isSupplier ? 'সাপ্লায়ার পরিশোধ' : 'বাকি আদায়',
                   $applied, trim((string)($in['note'] ?? '')) ?: null, $date,
                   $accId, $accType, $pm, $pid, $party['name'], 'party_payment', $pid]);
      $cashbookId = (int)$pdo->lastInsertId();
    }
    $pdo->prepare("INSERT INTO party_payments(agent_id,party_id,kind,amount,account_id,account_type,
                     payment_method,cashbook_id,allocations,note,entry_date) VALUES(?,?,?,?,?,?,?,?,?,?,?)")
      ->execute([$a['id'], $pid, $isCredit ? 'credit' : 'payment', $applied,
                 $accId, $accType, $pm, $cashbookId,
                 !empty($allocations) ? json_encode($allocations) : null,
                 trim((string)($in['note'] ?? '')) ?: null, $date]);
    $st = $pdo->prepare("SELECT * FROM parties WHERE id=?"); $st->execute([$pid]);
    $fresh = party_format($st->fetch());
    $pdo->commit();
    out(['ok'=>true,'party'=>$fresh,'due_amount'=>$fresh['due_amount'],
         'due_balance'=>$fresh['due_balance'],'applied'=>$applied,'excess'=>$excess,
         'cashbook_id'=>$cashbookId,'message'=>$isCredit ? 'Credit added' : 'Payment recorded'], 201);
  }

  /* ---------------- Returns (sale/purchase, own) ---------------- */
  if ($route === 'returns' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $where = "agent_id=?"; $args = [$a['id']];
    if (!empty($_GET['type']) && in_array($_GET['type'], ['sale','purchase'], true)) {
      $where .= " AND type=?"; $args[] = $_GET['type'];
    }
    $st = $pdo->prepare("SELECT COUNT(*) FROM product_returns WHERE $where");
    $st->execute($args); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM product_returns WHERE $where ORDER BY id DESC LIMIT $limit OFFSET $offset");
    $st->execute($args); $rows = $st->fetchAll();
    foreach ($rows as &$r) {
      foreach (['qty'] as $k) $r[$k] = (float)$r[$k];
      foreach (['rate','amount','refund_amount'] as $k) $r[$k] = money($r[$k]);
      $r['date'] = $r['entry_date'];
    }
    out(['ok'=>true,'returns'=>$rows,'total'=>$total,'limit'=>$limit,'offset'=>$offset]);
  }
  if ($route === 'returns' && $method === 'POST') {
    $a = agent_auth();
    $typeRaw = strtolower((string)($in['type'] ?? 'sale'));
    $type = in_array($typeRaw, ['purchase','supplier'], true) ? 'purchase' : 'sale';
    $orderId = (int)($in['order_id'] ?? 0) ?: null;
    $purchaseId = (int)($in['purchase_id'] ?? 0) ?: null;
    $mode = strtolower((string)($in['adjustment_mode'] ?? $in['adjustment'] ?? 'cash'));
    if (!in_array($mode, ['cash','due'], true)) $mode = 'cash';
    [$accId, $accType, $pm] = resolve_account($pdo, $a['id'], $in);
    $date = entry_date_of($in);
    $items = $in['items'] ?? null;
    if (!is_array($items) || !$items) {
      $items = [['product_id'=>$in['product_id'] ?? null,'qty'=>$in['qty'] ?? 1,
                 'size'=>$in['size'] ?? null,
                 'rate'=>$in['rate'] ?? $in['price'] ?? null,'name'=>$in['product_name'] ?? $in['name'] ?? null]];
    }
    $pdo->beginTransaction();
    $order = null; $purchase = null; $partyId = (int)($in['party_id'] ?? 0) ?: null;
    if ($type === 'sale' && $orderId) {
      $st = $pdo->prepare("SELECT * FROM orders WHERE id=? AND agent_id=? FOR UPDATE");
      $st->execute([$orderId, $a['id']]); $order = $st->fetch();
      if (!$order) fail('Order not found', 404);
      if ($order['status'] === 'cancelled') fail('Cancelled order cannot be returned');
      $partyId = $partyId ?: ($order['party_id'] ? (int)$order['party_id'] : null);
    }
    if ($type === 'purchase' && $purchaseId) {
      $st = $pdo->prepare("SELECT * FROM purchases WHERE id=? AND agent_id=? FOR UPDATE");
      $st->execute([$purchaseId, $a['id']]); $purchase = $st->fetch();
      if (!$purchase) fail('Purchase not found', 404);
      $partyId = $partyId ?: ($purchase['supplier_id'] ? (int)$purchase['supplier_id'] : null);
    }
    if ($partyId) {
      $chk = $pdo->prepare("SELECT id FROM parties WHERE id=? AND agent_id=?");
      $chk->execute([$partyId, $a['id']]); if (!$chk->fetch()) fail('Party not found', 404);
    }
    $totalReturn = 0.0; $returnIds = [];
    foreach ($items as $it) {
      if (!is_array($it)) fail('Each item must be an object');
      $pid = (int)($it['product_id'] ?? $it['id'] ?? 0);
      $qty = req_num($it, 'qty'); if ($qty <= 0) fail('qty must be > 0');
      $rate = alias_num($it, ['rate','price','sell_price','buy_price','cost'], null);
      $pname = alias_str($it, ['product_name','name']);
      $p = null;
      if ($pid > 0) {
        $st = $pdo->prepare("SELECT * FROM products WHERE id=? AND (agent_id=? OR agent_id IS NULL) FOR UPDATE");
        $st->execute([$pid, $a['id']]); $p = $st->fetch();
        if (!$p) fail('Product not found: '.$pid, 404);
        $pname = $pname ?? $p['name'];
        if ($rate === null) $rate = money($type === 'sale' ? $p['price'] : $p['cost_price']);
      }
      if ($rate === null) fail('rate required for return item');
      // Size: explicit in item, else derived from the order/purchase item
      // when that product was sold/bought in exactly one size. Several
      // sizes on the bill + no size sent = ambiguous, ask for the size.
      $size = norm_size($it['size'] ?? null);
      if ($size === null && $pid > 0 && (($type === 'sale' && $order) || ($type === 'purchase' && $purchase))) {
        $billTable = $type === 'sale' ? 'order_items' : 'purchase_items';
        $billCol = $type === 'sale' ? 'order_id' : 'purchase_id';
        $billId = $type === 'sale' ? $orderId : $purchaseId;
        $q = $pdo->prepare("SELECT DISTINCT size FROM $billTable
          WHERE $billCol=? AND product_id=? AND size IS NOT NULL AND size<>''");
        $q->execute([$billId, $pid]);
        $billSizes = array_map(fn($r) => norm_size($r['size']), $q->fetchAll());
        if (count($billSizes) === 1) $size = $billSizes[0];
        elseif (count($billSizes) > 1) {
          fail('Size select korun / Please select size for return: '
            .($pname ?? $pid).' ('.implode(',', $billSizes).')');
        }
      }
      // Cannot return more than sold/purchased (minus earlier returns).
      if ($type === 'sale' && $order && $pid > 0) {
        $q = $pdo->prepare("SELECT COALESCE(SUM(qty),0) FROM order_items WHERE order_id=? AND product_id=?");
        $q->execute([$orderId, $pid]); $sold = (float)$q->fetchColumn();
        $q = $pdo->prepare("SELECT COALESCE(SUM(qty),0) FROM product_returns
          WHERE agent_id=? AND type='sale' AND order_id=? AND product_id=?");
        $q->execute([$a['id'], $orderId, $pid]); $already = (float)$q->fetchColumn();
        if ($qty > $sold - $already) fail('Return qty more than sold qty: '.($pname ?? $pid));
      }
      if ($type === 'purchase' && $purchase && $pid > 0) {
        $q = $pdo->prepare("SELECT COALESCE(SUM(qty),0) FROM purchase_items WHERE purchase_id=? AND product_id=?");
        $q->execute([$purchaseId, $pid]); $bought = (float)$q->fetchColumn();
        $q = $pdo->prepare("SELECT COALESCE(SUM(qty),0) FROM product_returns
          WHERE agent_id=? AND type='purchase' AND purchase_id=? AND product_id=?");
        $q->execute([$a['id'], $purchaseId, $pid]); $already = (float)$q->fetchColumn();
        if ($qty > $bought - $already) fail('Return qty more than purchased qty: '.($pname ?? $pid));
      }
      // Per-size cap too, when the size is known and the bill recorded it.
      if ($size !== null && $pid > 0 && (($type === 'sale' && $order) || ($type === 'purchase' && $purchase))) {
        $billTable = $type === 'sale' ? 'order_items' : 'purchase_items';
        $billCol = $type === 'sale' ? 'order_id' : 'purchase_id';
        $billId = $type === 'sale' ? $orderId : $purchaseId;
        $q = $pdo->prepare("SELECT COALESCE(SUM(qty),0) FROM $billTable
          WHERE $billCol=? AND product_id=? AND size=?");
        $q->execute([$billId, $pid, $size]); $billQty = (float)$q->fetchColumn();
        if ($billQty > 0) {
          $q = $pdo->prepare("SELECT COALESCE(SUM(qty),0) FROM product_returns
            WHERE agent_id=? AND type=? AND $billCol=? AND product_id=? AND size=?");
          $q->execute([$a['id'], $type, $billId, $pid, $size]);
          if ($qty > $billQty - (float)$q->fetchColumn()) {
            fail('Return qty more than '.($type === 'sale' ? 'sold' : 'purchased')
              .' qty for size '.$size.': '.($pname ?? $pid));
          }
        }
      }
      $amount = money($qty * money($rate)); $totalReturn += $amount;
      // Restock: sale return adds back, purchase return takes out.
      // Size row moves with it when the product is size-tracked.
      if ($p) {
        if ($type === 'sale') {
          $pdo->prepare("UPDATE products SET stock=stock+? WHERE id=? AND (agent_id=? OR agent_id IS NULL)")
            ->execute([$qty, $pid, $a['id']]);
          restock_size_stock($pdo, $pid, $size, $qty);
        } else {
          $pdo->prepare("UPDATE products SET stock=GREATEST(stock-?,0) WHERE id=? AND (agent_id=? OR agent_id IS NULL)")
            ->execute([$qty, $pid, $a['id']]);
          if ($size !== null) {
            $pdo->prepare("UPDATE product_size_stock SET stock=GREATEST(stock-?,0)
              WHERE product_id=? AND size=?")->execute([$qty, $pid, $size]);
            sync_product_size_display($pdo, $pid);
          }
        }
      }
      $pdo->prepare("INSERT INTO product_returns(agent_id,type,order_id,purchase_id,party_id,
                       product_id,product_name,size,qty,rate,amount,refund_amount,adjustment_mode,
                       account_id,account_type,reason,note,entry_date)
                     VALUES(?,?,?,?,?,?,?,?,?,?,?,0,?,?,?,?,?,?)")
        ->execute([$a['id'], $type, $orderId, $purchaseId, $partyId,
                   $pid ?: null, $pname, $size, $qty, money($rate), $amount, $mode,
                   $accId, $accType, alias_str($in, ['reason']),
                   trim((string)($in['note'] ?? '')) ?: null, $date]);
      $returnIds[] = (int)$pdo->lastInsertId();
    }
    $totalReturn = money($totalReturn);
    // Shrink the bill: total drops, due recomputed, overpaid part refunded
    // in cash (cashbook, counted in balances; paid left unchanged).
    $refund = 0.0; $newTotal = null; $newDue = null;
    if ($type === 'sale' && $order) {
      $oldDue = money($order['due']);
      $newTotal = money(max(0, money($order['total']) - $totalReturn));
      $newDue = money(max(0, $newTotal - money($order['paid'])));
      $refund = $mode === 'cash' ? money(max(0, money($order['paid']) - $newTotal)) : 0.0;
      // Refund only the part created by this return, not pre-existing overpay.
      $prevRefundable = money(max(0, money($order['paid']) - money($order['total'])));
      $refund = money(max(0, $refund - $prevRefundable));
      $pdo->prepare("UPDATE orders SET total=?, due=? WHERE id=? AND agent_id=?")
        ->execute([$newTotal, $newDue, $orderId, $a['id']]);
      if ($partyId) party_due_delta($pdo, $partyId, $a['id'], -money($oldDue - $newDue));
    } elseif ($type === 'purchase' && $purchase) {
      $oldDue = money($purchase['due']);
      $newTotal = money(max(0, money($purchase['total']) - $totalReturn));
      $newDue = money(max(0, $newTotal - money($purchase['paid'])));
      $refund = $mode === 'cash' ? money(max(0, money($purchase['paid']) - $newTotal)) : 0.0;
      $prevRefundable = money(max(0, money($purchase['paid']) - money($purchase['total'])));
      $refund = money(max(0, $refund - $prevRefundable));
      $pdo->prepare("UPDATE purchases SET total=?, due=? WHERE id=? AND agent_id=?")
        ->execute([$newTotal, $newDue, $purchaseId, $a['id']]);
      if ($partyId) party_due_delta($pdo, $partyId, $a['id'], -money($oldDue - $newDue));
    } elseif ($mode === 'cash') {
      $refund = $totalReturn; // no bill linked: full cash refund/receipt
    }
    if ($refund > 0) {
      $pdo->prepare("INSERT INTO cashbook(agent_id,type,title,category,amount,note,entry_date,
                       account_id,account_type,payment_method,party_id,ref_type,ref_id)
                     VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)")
        ->execute([$a['id'], $type === 'sale' ? 'expense' : 'income',
                   $type === 'sale' ? 'বিক্রয় ফেরত (রিফান্ড)' : 'ক্রয় ফেরত (ফেরত পেলাম)',
                   'ফেরত', $refund, trim((string)($in['note'] ?? '')) ?: null, $date,
                   $accId, $accType, $pm, $partyId, 'return', $returnIds[0] ?? null]);
      $pdo->prepare("UPDATE product_returns SET refund_amount=? WHERE id=?")
        ->execute([$refund, $returnIds[0]]);
    }
    $pdo->commit();
    out(['ok'=>true,'id'=>$returnIds[0] ?? null,'return_ids'=>$returnIds,'type'=>$type,
         'amount'=>$totalReturn,'refund_amount'=>$refund,'adjustment_mode'=>$mode,
         'order_id'=>$orderId,'purchase_id'=>$purchaseId,
         'new_total'=>$newTotal,'new_due'=>$newDue,'message'=>'Return recorded'], 201);
  }

  /* ---------------- Accounts (cash/bank/mfs, own) ---------------- */
  if ($route === 'accounts' && $method === 'GET') {
    $a = agent_auth(); [$limit, $offset] = paging();
    $where = "agent_id=?".(empty($_GET['all']) ? " AND status='active'" : "");
    $st = $pdo->prepare("SELECT COUNT(*) FROM accounts WHERE $where");
    $st->execute([$a['id']]); $total = (int)$st->fetchColumn();
    $st = $pdo->prepare("SELECT * FROM accounts WHERE $where ORDER BY type,id LIMIT $limit OFFSET $offset");
    $st->execute([$a['id']]); $rows = $st->fetchAll();
    // Computed balance: opening + movements linked by account_id; unlinked
    // type-level movements go to the first active account of that type.
    $linked = []; $unlinked = ['cash'=>0.0,'bank'=>0.0,'mfs'=>0.0];
    $moveSql = [
      ["SELECT account_id, account_type, COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE -amount END),0) s
        FROM cashbook WHERE agent_id=? AND (ref_type IS NULL OR ref_type NOT IN ('order','purchase'))
        GROUP BY account_id, account_type", 1],
      ["SELECT account_id, account_type, COALESCE(SUM(paid),0) s FROM orders
        WHERE agent_id=? AND status<>'cancelled' GROUP BY account_id, account_type", 1],
      ["SELECT account_id, account_type, COALESCE(SUM(paid),0) s FROM purchases
        WHERE agent_id=? GROUP BY account_id, account_type", -1],
    ];
    foreach ($moveSql as [$sql, $sign]) {
      $st = $pdo->prepare($sql); $st->execute([$a['id']]);
      foreach ($st->fetchAll() as $r) {
        if ($r['account_id']) {
          $linked[(int)$r['account_id']] = ($linked[(int)$r['account_id']] ?? 0) + $sign * (float)$r['s'];
        } else {
          $t = norm_account_type($r['account_type']);
          if (isset($unlinked[$t])) $unlinked[$t] += $sign * (float)$r['s'];
        }
      }
    }
    $st = $pdo->prepare("SELECT allocations FROM party_payments
      WHERE agent_id=? AND kind='payment' AND allocations IS NOT NULL");
    $st->execute([$a['id']]);
    foreach ($st->fetchAll() as $r) {
      foreach (json_decode($r['allocations'], true) ?: [] as $al) {
        $amt = ($al['sign'] ?? -1) * (float)($al['amount'] ?? 0);
        if (!empty($al['account_id'])) {
          $linked[(int)$al['account_id']] = ($linked[(int)$al['account_id']] ?? 0) + $amt;
        } else {
          $t = norm_account_type($al['account_type'] ?? 'cash');
          if (isset($unlinked[$t])) $unlinked[$t] += $amt;
        }
      }
    }
    $firstOfType = [];
    foreach ($rows as $r) {
      if ($r['status'] === 'active' && !isset($firstOfType[$r['type']])) $firstOfType[$r['type']] = (int)$r['id'];
    }
    foreach ($rows as &$r) {
      $bal = money($r['opening_balance']) + ($linked[(int)$r['id']] ?? 0);
      if (($firstOfType[$r['type']] ?? null) === (int)$r['id']) $bal += $unlinked[$r['type']] ?? 0;
      $r['opening_balance'] = money($r['opening_balance']);
      $r['balance'] = money($bal);
    }
    $bal = balances($pdo, $a['id']);
    out(['ok'=>true,'accounts'=>$rows,'total'=>$total,'limit'=>$limit,'offset'=>$offset,
         'summary'=>['cash_balance'=>$bal['cash'],'bank_balance'=>$bal['bank'],
                     'mfs_balance'=>$bal['mfs'],'total_balance'=>$bal['total']]]);
  }
  if (($route === 'accounts' || $route === 'accounts/update') && $method === 'POST') {
    $a = agent_auth();
    $isUpdate = $route === 'accounts/update' || !empty($in['id']);
    $type = norm_account_type($in['type'] ?? $in['account_type'] ?? null);
    if ($type === 'ledger') fail('type must be cash/bank/mfs');
    $opening = alias_num($in, ['opening_balance','opening','balance'], null);
    if ($isUpdate) {
      $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
      $chk = $pdo->prepare("SELECT id FROM accounts WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
      if (!$chk->fetch()) fail('Account not found', 404);
      $sets = []; $vals = [];
      if (array_key_exists('name', $in)) { $v=trim((string)$in['name']); if (!$v) fail('name required'); $sets[]='name=?'; $vals[]=$v; }
      if (isset($in['type']) || isset($in['account_type'])) { $sets[]='type=?'; $vals[]=$type; }
      if (array_key_exists('provider', $in)) { $sets[]='provider=?'; $vals[]=trim((string)$in['provider']) ?: null; }
      if (isset($in['account_number']) || isset($in['number'])) {
        $sets[]='account_number=?'; $vals[]=alias_str($in, ['account_number','number']);
      }
      if ($opening !== null) { $sets[]='opening_balance=?'; $vals[]=money($opening); }
      if (array_key_exists('note', $in)) { $sets[]='note=?'; $vals[]=trim((string)$in['note']) ?: null; }
      if (array_key_exists('status', $in)) {
        if (!in_array($in['status'], ['active','inactive'], true)) fail('status must be active/inactive');
        $sets[]='status=?'; $vals[]=$in['status'];
      }
      if (!$sets) fail('Nothing to update');
      $vals[] = $id; $vals[] = $a['id'];
      $pdo->prepare("UPDATE accounts SET ".implode(',', $sets)." WHERE id=? AND agent_id=?")->execute($vals);
      out(['ok'=>true,'id'=>$id,'message'=>'Account updated']);
    }
    $name = trim((string)($in['name'] ?? '')); if (!$name) fail('name required');
    $pdo->prepare("INSERT INTO accounts(agent_id,name,type,provider,account_number,opening_balance,note,status)
                   VALUES(?,?,?,?,?,?,?,'active')")
      ->execute([$a['id'], $name, $type, alias_str($in, ['provider']),
                 alias_str($in, ['account_number','number']), money($opening ?? 0),
                 trim((string)($in['note'] ?? '')) ?: null]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Account added'], 201);
  }
  if ($route === 'accounts/delete' && $method === 'POST') {
    $a = agent_auth(); $id = (int)($in['id'] ?? 0); if (!$id) fail('id required');
    $chk = $pdo->prepare("SELECT id FROM accounts WHERE id=? AND agent_id=?"); $chk->execute([$id, $a['id']]);
    if (!$chk->fetch()) fail('Account not found', 404);
    $pdo->prepare("UPDATE accounts SET status='inactive' WHERE id=? AND agent_id=?")->execute([$id, $a['id']]);
    out(['ok'=>true,'message'=>'Account deleted']);
  }

  /* ---------------- Invoice settings (per agent) ---------------- */
  if ($route === 'invoice-settings' && ($method === 'GET' || $method === 'POST')) {
    $a = agent_auth();
    $st = $pdo->prepare("SELECT data FROM agent_invoice_settings WHERE agent_id=?");
    $st->execute([$a['id']]); $row = $st->fetch();
    $saved = $row && $row['data'] ? (json_decode($row['data'], true) ?: []) : [];
    if ($method === 'POST') {
      $src = isset($in['invoice_settings']) && is_array($in['invoice_settings']) ? $in['invoice_settings'] : $in;
      foreach ($src as $k => $v) {
        if (!is_string($k) || !preg_match('/^[A-Za-z0-9_]{1,60}$/', $k)) continue;
        if (is_scalar($v) || $v === null) $saved[$k] = is_string($v) ? trim($v) : $v;
      }
      $pdo->prepare("INSERT INTO agent_invoice_settings(agent_id,data) VALUES(?,?)
                     ON DUPLICATE KEY UPDATE data=VALUES(data)")
        ->execute([$a['id'], json_encode($saved, JSON_UNESCAPED_UNICODE)]);
    }
    $defaults = [
      'shop_name' => $a['shop_name'] ?? null, 'name' => $a['name'] ?? null,
      'phone' => $a['mobile'] ?? null, 'phone1' => $a['mobile'] ?? null,
      'email' => $a['email'] ?? null, 'address' => $a['address'] ?? null,
      'invoice_prefix' => 'INV', 'footer_note' => null, 'website' => null,
    ];
    $merged = array_merge($defaults, $saved);
    out(['ok'=>true,'invoice_settings'=>$merged] + $merged);
  }


  /* ---------------- Super Admin sync (admin <-> APK, same MySQL) ---------------- */
  if (in_array($route, ['banners','coupons','faqs','pages','properties','tour-packages','to-let','house-rent','doctors','bookings','bookings/create','referrals/me','commissions/me','support','support/create','reviews','reviews/create','notifications','partner-applications'], true)) {
    require_once dirname(__DIR__).'/includes/super.php';
    pd_super_schema($pdo);
    require_once dirname(__DIR__).'/includes/p0.php'; pd_p0_schema($pdo);
    $pub = ['banners'=>"SELECT * FROM banners WHERE status='active' ORDER BY `sort`,id",
            'coupons'=>"SELECT * FROM coupons WHERE status='active' ORDER BY id DESC",
            'faqs'=>"SELECT * FROM faqs WHERE status='active' ORDER BY `sort`,id",
            'pages'=>"SELECT * FROM cms_pages WHERE status='published' ORDER BY id",
            'properties'=>"SELECT * FROM properties WHERE status='approved' ORDER BY id DESC",
            'tour-packages'=>"SELECT * FROM tour_packages WHERE status='active' ORDER BY id DESC",
            'to-let'=>"SELECT * FROM to_let_listings WHERE status='approved' ORDER BY id DESC",
            'house-rent'=>"SELECT * FROM house_rent_listings WHERE status='approved' ORDER BY id DESC",
            'doctors'=>"SELECT * FROM doctors WHERE status='active' ORDER BY id DESC"];
    if (isset($pub[$route]) && $method === 'GET') out(['ok'=>true,'items'=>$pdo->query($pub[$route])->fetchAll()]);
    if ($route === 'bookings' && $method === 'GET') {
      $a = agent_auth();
      $st = $pdo->prepare("SELECT * FROM bookings WHERE agent_id=? ORDER BY id DESC LIMIT 200");
      $st->execute([$a['id']]); out(['ok'=>true,'items'=>$st->fetchAll()]);
    }
    if (($route === 'bookings' || $route === 'bookings/create') && $method === 'POST') {
      $a = agent_auth();
      $type = in_array($in['type'] ?? '', ['doctor','hotel','tour','vehicle','property','to_let','house_rent','event','service'], true) ? $in['type'] : 'service';
      $pdo->prepare("INSERT INTO bookings(type,agent_id,customer_user_id,customer_name,customer_mobile,title,slot_at,total,paid,note) VALUES(?,?,?,?,?,?,?,?,?,?)")
        ->execute([$type,$a['id'],(($a['account_type']??'')==='personal'?(int)$a['id']:null),alias_str($in,['customer_name','name']),alias_str($in,['customer_mobile','mobile']),
          alias_str($in,['title']),alias_str($in,['slot_at','date']),money($in['total'] ?? 0),money($in['paid'] ?? 0),alias_str($in,['note'])]);
      out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Booking created'], 201);
    }
    if ($route === 'referrals/me' && $method === 'GET') {
      $a = agent_auth();
      $st = $pdo->prepare("SELECT r.*, ag.name referred_name FROM referrals r LEFT JOIN agents ag ON ag.id=r.referred_agent_id WHERE r.agent_id=? ORDER BY r.level,r.id DESC");
      $st->execute([$a['id']]);
      out(['ok'=>true,'referral_code'=>'REF'.$a['id'],'items'=>$st->fetchAll()]);
    }
    if ($route === 'commissions/me' && $method === 'GET') {
      $a = agent_auth();
      $st = $pdo->prepare("SELECT * FROM commissions WHERE agent_id=? ORDER BY id DESC LIMIT 200");
      $st->execute([$a['id']]); out(['ok'=>true,'items'=>$st->fetchAll()]);
    }
    if ($route === 'support' && $method === 'GET') {
      $a = agent_auth();
      $st = $pdo->prepare("SELECT * FROM support_tickets WHERE agent_id=? ORDER BY id DESC LIMIT 200");
      $st->execute([$a['id']]); out(['ok'=>true,'items'=>$st->fetchAll()]);
    }
    if (($route === 'support' || $route === 'support/create') && $method === 'POST') {
      $a = agent_auth();
      $subject = alias_str($in, ['subject','title']); if (!$subject) fail('subject required');
      $pdo->prepare("INSERT INTO support_tickets(agent_id,customer_name,customer_mobile,subject,message,type) VALUES(?,?,?,?,?,?)")
        ->execute([$a['id'],$a['name'] ?? null,$a['mobile'] ?? null,$subject,alias_str($in,['message']),
          in_array($in['type'] ?? '', ['complaint','question','refund','dispute','merchant','feedback','other'], true) ? $in['type'] : 'other']);
      out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Ticket created'], 201);
    }
    if ($route === 'reviews' && $method === 'GET') {
      out(['ok'=>true,'items'=>$pdo->query("SELECT * FROM product_reviews WHERE status='approved' ORDER BY id DESC LIMIT 200")->fetchAll()]);
    }
    if (($route === 'reviews' || $route === 'reviews/create') && $method === 'POST') {
      $a = agent_auth();
      $pdo->prepare("INSERT INTO product_reviews(product_id,agent_id,customer_name,rating,review) VALUES(?,?,?,?,?)")
        ->execute([(int)($in['product_id'] ?? 0) ?: null,$a['id'],alias_str($in,['customer_name','name']),
          max(1,min(5,(int)($in['rating'] ?? 5))),alias_str($in,['review','message'])]);
      out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'message'=>'Review submitted'], 201);
    }
    if ($route === 'notifications' && $method === 'GET') {
      $a = agent_auth();
      $target = (($a['account_type']??'')==='personal') ? 'users' : 'merchants';
      $st = $pdo->prepare("SELECT id,title,message,channel,target,created_at FROM notifications WHERE status='sent' AND target IN ('all',?) ORDER BY id DESC LIMIT 100");
      $st->execute([$target]);
      $items = $st->fetchAll();
      out(['ok'=>true,'notifications'=>$items,'data'=>$items,'items'=>$items]);
    }
    if ($route === 'partner-applications' && $method === 'POST') {
      $a = agent_auth();
      $pdo->exec("CREATE TABLE IF NOT EXISTS partner_applications(id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        agent_id INT UNSIGNED NULL, business_name VARCHAR(190) NULL, business_type VARCHAR(120) NULL,
        owner_name VARCHAR(160) NULL, phone_1 VARCHAR(40) NULL, phone_2 VARCHAR(40) NULL, email VARCHAR(160) NULL,
        division VARCHAR(80) NULL, district VARCHAR(80) NULL, upazila VARCHAR(80) NULL, address TEXT NULL,
        website VARCHAR(190) NULL, bank_account VARCHAR(120) NULL, merchant_number VARCHAR(80) NULL,
        trade_license_no VARCHAR(80) NULL, tin_number VARCHAR(80) NULL, bin_number VARCHAR(80) NULL,
        description TEXT NULL, payload JSON NULL,
        status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB");
      $biz = alias_str($in,['business_name']); if (!$biz) fail('business_name required');
      $pdo->prepare("INSERT INTO partner_applications(agent_id,business_name,business_type,owner_name,phone_1,phone_2,email,division,district,upazila,address,website,bank_account,merchant_number,trade_license_no,tin_number,bin_number,description,payload) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)")
        ->execute([$a['id'],$biz,alias_str($in,['business_type']),alias_str($in,['owner_name']),
          alias_str($in,['phone_1','phone']),alias_str($in,['phone_2']),alias_str($in,['email']),
          alias_str($in,['division']),alias_str($in,['district']),alias_str($in,['upazila']),
          alias_str($in,['address']),alias_str($in,['website']),alias_str($in,['bank_account']),
          alias_str($in,['merchant_number']),alias_str($in,['trade_license_no']),alias_str($in,['tin_number']),
          alias_str($in,['bin_number']),alias_str($in,['description']),
          json_encode($in, JSON_UNESCAPED_UNICODE)]);
      out(['ok'=>true,'id'=>(int)$pdo->lastInsertId(),'status'=>'pending','message'=>'Partner application submitted'], 201);
    }
  }

  out(['ok'=>false,'error'=>'Route not found','routes'=>[
    'health','business-categories','settings','register','login','profile','profile/update','logout',
    'forgot/request','forgot/verify','forgot/reset',
    'products','products/update','products/delete',
    'categories','categories/update','categories/delete',
    'purchases','staff','staff/update','staff/delete',
    'dashboard','orders','orders/update','orders/status','orders/cancel',
    'cashbook','cashbook/update','cashbook/delete',
    'parties','parties/update','parties/delete','parties/payment','parties/credit',
    'returns','accounts','accounts/update','accounts/delete','invoice-settings',
    'banners','coupons','faqs','pages','properties','tour-packages','to-let','house-rent','doctors','bookings','referrals/me','commissions/me','support','reviews','notifications','partner-applications',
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
