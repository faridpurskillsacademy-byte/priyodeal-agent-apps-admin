<?php
declare(strict_types=1);
// AJAX searchable-dropdown options: live data search, whitelisted sources only.
// GET ajax-options.php?source=agent_id&q=rahim  ->  [{value,label},...]
require_once __DIR__ . '/includes/layout.php';
require_admin();
$pdo0 = db(); pd_ensure_merchant_id($pdo0);
header('Content-Type: application/json; charset=utf-8');
$pdo = db();
$source = (string)($_GET['source'] ?? '');
$q = trim((string)($_GET['q'] ?? ''));

// source => [table, label columns (joined), search columns, extra WHERE]
$defs = [
  'agent_id'            => ['agents', ['name','merchant_id','user_id','account_type'], ['name','shop_name','mobile','merchant_id','user_id'], "account_type='business'"],
  'merchant_id'         => ['agents', ['name','merchant_id','user_id','account_type'], ['name','shop_name','mobile','merchant_id','user_id'], "account_type='business'"],
  'user_id'             => ['agents', ['name','merchant_id','user_id','account_type'], ['name','shop_name','mobile','merchant_id','user_id'], "account_type='personal'"],
  'customer_id'         => ['agents', ['name','merchant_id','user_id','account_type'], ['name','shop_name','mobile','merchant_id','user_id'], "account_type='personal'"],
  'category_id'         => ['categories', ['name','name_bn'], ['name','name_bn'], ''],
  'product_category_id' => ['categories', ['name','name_bn'], ['name','name_bn'], ''],
  'business_category_id'=> ['business_categories', ['name_bn','name_en'], ['name_bn','name_en','slug'], ''],
  'product_id'          => ['products', ['name','sku'], ['name','name_bn','sku'], ''],
  'staff_id'            => ['staff', ['name','mobile'], ['name','mobile','role'], ''],
  'party_id'            => ['parties', ['name','mobile'], ['name','mobile','email'], ''],
  'account_id'          => ['accounts', ['name','provider'], ['name','provider','account_number'], ''],
  'order_id'            => ['orders', ['id','customer_name','customer_mobile'], ['customer_name','customer_mobile'], ''],
  'size_id'             => ['product_sizes', ['name'], ['name','name_bn'], ''],
  'unit_id'             => ['product_units', ['name'], ['name','name_bn'], ''],
  'brand_id'            => ['product_brands', ['name'], ['name','name_bn'], ''],
  'weight_id'           => ['product_weights', ['name'], ['name','name_bn'], ''],
];
if (!isset($defs[$source])) { http_response_code(404); echo '[]'; exit; }
[$table, $labelCols, $searchCols, $extra] = $defs[$source];
if (!pd_table_exists($pdo, $table)) { echo '[]'; exit; }
$cols = pd_columns($pdo, $table);
$labelCols  = array_values(array_intersect($labelCols, $cols));
$searchCols = array_values(array_intersect($searchCols, $cols));
if (!$labelCols) $labelCols = ['id'];
$select = array_unique(array_merge(['id'], $labelCols));
$where = []; $vals = [];
if ($extra) $where[] = $extra;
if ($q !== '' && $searchCols) {
  $ors = [];
  foreach ($searchCols as $c) { $ors[] = "`$c` LIKE ? ESCAPE '\\\\'"; $vals[] = pd_like($q); }
  if (ctype_digit($q)) { $ors[] = 'id = ?'; $vals[] = (int)$q; }
  $where[] = '(' . implode(' OR ', $ors) . ')';
}
$sql = 'SELECT ' . implode(',', array_map(fn($c) => "`$c`", $select)) . " FROM `$table`"
     . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
     . ' ORDER BY id DESC LIMIT 50';
try {
  $st = $pdo->prepare($sql); $st->execute($vals); $rows = $st->fetchAll(PDO::FETCH_ASSOC);
} catch (Throwable $ex) { $rows = []; }
$out = [];
foreach ($rows as $r) {
  if ($table === 'agents') { $out[] = ['value'=>(string)$r['id'],'label'=>pd_person_label($r)]; continue; }
  $parts = [];
  foreach ($labelCols as $c) {
    $v = trim((string)($r[$c] ?? ''));
    if ($v !== '' && !in_array($v, $parts, true)) $parts[] = ($c === 'id' ? '#' . $v : $v);
  }
  $out[] = ['value' => (string)$r['id'], 'label' => implode(' — ', $parts) ?: ('#' . $r['id'])];
}
echo json_encode($out, JSON_UNESCAPED_UNICODE);
