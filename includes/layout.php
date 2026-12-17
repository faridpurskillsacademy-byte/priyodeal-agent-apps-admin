<?php
require_once __DIR__ . '/auth.php';
function head(string $title, string $page=''): void {
  $a = admin();
  $items=['dashboard'=>'ড্যাশবোর্ড','agents'=>'এজেন্ট','products'=>'পণ্য','orders'=>'অর্ডার','cashbook'=>'ক্যাশবুক','reports'=>'রিপোর্ট','settings'=>'সেটিংস'];
  // Standalone admin pages (own .php files), shown after the index.php sections.
  $pages=[
    'product-categories'=>['product-categories.php','পণ্যের ক্যাটাগরি'],
    'purchases'=>['purchases.php','ক্রয়'],
    'parties'=>['parties.php','দেনা-পাওনা'],
    'returns'=>['returns.php','রিটার্ন'],
    'accounts'=>['accounts.php','অ্যাকাউন্ট'],
    'staff'=>['staff.php','স্টাফ'],
    'activity-log'=>['activity-log.php','অ্যাক্টিভিটি লগ'],
  ];
  echo '<!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">';
  echo '<title>'.e($title).' | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css"></head><body>';
  echo '<header class="top"><div class="brand"><img src="assets/logo.jpg" alt="PriyoDeal"><span>PriyoDeal Admin<br><small>Agent Apps • MySQL Live</small></span></div>';
  if ($a) {
    echo '<nav class="nav">';
    foreach($items as $k=>$v) echo '<a class="'.($page===$k?'on':'').'" href="index.php?page='.$k.'">'.$v.'</a>';
    foreach($pages as $k=>$v) echo '<a class="'.($page===$k?'on':'').'" href="'.$v[0].'">'.$v[1].'</a>';
    echo '<a class="'.($page==='business-categories'?'on':'').'" href="business-categories.php">ব্যবসার ধরন</a>';
    echo '<a href="logout.php">লগআউট ('.e($a['name']).')</a></nav>';
  }
  echo '</header><main class="wrap">';
}
function foot(): void { echo '</main><footer>PriyoDeal • Shop • Book • Save More<br>Developed by Md. Rabby Islam</footer></body></html>'; }
function flash(): void { if(!empty($_SESSION['ok'])){echo '<p class="ok">'.e($_SESSION['ok']).'</p>';unset($_SESSION['ok']);} if(!empty($_SESSION['err'])){echo '<p class="err">'.e($_SESSION['err']).'</p>';unset($_SESSION['err']);} }

/* ---------- Defensive schema helpers ----------
   Newer tables/columns (parties, returns, accounts, invoice_settings,
   extra product fields, ...) may not be migrated yet on a given server.
   Admin pages check before querying and show a graceful empty state
   instead of crashing. Results are cached per request. */
function pd_table_exists(PDO $pdo, string $table): bool {
  static $cache = [];
  if (isset($cache[$table])) return $cache[$table];
  try {
    $st = $pdo->prepare("SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?");
    $st->execute([$table]);
    return $cache[$table] = ((int)$st->fetchColumn() > 0);
  } catch (Throwable $ex) { return $cache[$table] = false; }
}
function pd_columns(PDO $pdo, string $table): array {
  static $cache = [];
  if (isset($cache[$table])) return $cache[$table];
  try {
    $st = $pdo->prepare("SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?");
    $st->execute([$table]);
    return $cache[$table] = $st->fetchAll(PDO::FETCH_COLUMN) ?: [];
  } catch (Throwable $ex) { return $cache[$table] = []; }
}
function pd_has_col(PDO $pdo, string $table, string $col): bool {
  return in_array($col, pd_columns($pdo, $table), true);
}
/** First non-empty value among candidate column names (schema variants). */
function pd_first(array $row, array $keys, $default = null) {
  foreach ($keys as $k) {
    if (isset($row[$k]) && $row[$k] !== '' && $row[$k] !== null) return $row[$k];
  }
  return $default;
}
function pd_show(array $row, array $keys, string $default = '—'): string {
  $v = pd_first($row, $keys);
  return $v === null ? $default : e($v);
}
function pd_money_first(array $row, array $keys): string {
  $v = pd_first($row, $keys);
  return $v === null ? '—' : taka($v);
}
/** Graceful empty state for a not-yet-migrated table/feature. */
function pd_not_migrated(string $title, string $table): void {
  echo '<div class="card"><h2>'.e($title).'</h2>'
     . '<p class="muted">এই ফিচারের ডাটাবেজ টেবিল (<b>'.e($table).'</b>) এখনো তৈরি হয়নি / মাইগ্রেশন বাকি আছে। '
     . 'মাইগ্রেশন হয়ে গেলে এখানে ডেটা অটোমেটিক দেখাবে — নতুন করে কিছু করতে হবে না।</p></div>';
}
/** Agent <select> options for filter forms (value = agent id, 0 = all). */
function pd_agent_options(PDO $pdo, int $selected): void {
  echo '<option value="0">সব এজেন্ট</option>';
  if (!pd_table_exists($pdo, 'agents')) return;
  foreach ($pdo->query("SELECT id,name,shop_name FROM agents ORDER BY name")->fetchAll() as $r) {
    $label = $r['name'] . (!empty($r['shop_name']) ? ' ('.$r['shop_name'].')' : '');
    echo '<option value="'.e($r['id']).'"'.((int)$r['id'] === $selected ? ' selected' : '').'>'.e($label).'</option>';
  }
}
/** Escape a search term for LIKE ... ESCAPE '\\'. */
function pd_like(string $q): string {
  return '%' . addcslashes($q, '%_\\') . '%';
}
function pd_valid_date($v): ?string {
  $v = trim((string)$v);
  return preg_match('/^\d{4}-\d{2}-\d{2}$/', $v) ? $v : null;
}
