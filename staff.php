<?php
declare(strict_types=1);
// Admin: স্টাফ (staff) — list per agent; role/permission/salary shown when columns exist.
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

head('স্টাফ', 'staff'); flash();
echo '<h1>স্টাফ <span class="orange">• Staff</span></h1>';

if (!pd_table_exists($pdo, 'staff')) {
  pd_not_migrated('স্টাফ', 'staff');
  foot(); exit;
}
$cols = pd_columns($pdo, 'staff');
$has = function (string $c) use ($cols): bool { return in_array($c, $cols, true); };
$hasAgent = $has('agent_id');
$permCol = $has('permissions') ? 'permissions' : ($has('permission') ? 'permission' : null);

$q = trim((string)($_GET['q'] ?? ''));
$agentId = (int)($_GET['agent_id'] ?? 0);
$status = trim((string)($_GET['status'] ?? ''));

$where = []; $vals = [];
if ($hasAgent && $agentId > 0) { $where[] = 's.agent_id=?'; $vals[] = $agentId; }
if ($has('status') && in_array($status, ['active', 'inactive'], true)) {
  $where[] = 's.status=?'; $vals[] = $status;
}
if ($q !== '') {
  $like = pd_like($q); $parts = [];
  foreach (['name', 'mobile', 'role'] as $c) {
    if ($has($c)) { $parts[] = "s.$c LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  }
  if ($hasAgent) { $parts[] = "ag.name LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  if ($parts) $where[] = '(' . implode(' OR ', $parts) . ')';
}
$whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';
$joinSql = $hasAgent ? " LEFT JOIN agents ag ON ag.id=s.agent_id" : '';

echo '<form class="card filter-bar" method="get">';
echo '<label>খুঁজুন (নাম/মোবাইল/রোল)<input name="q" value="'.e($q).'"></label>';
if ($hasAgent) { echo '<label>মার্চেন্ট<select name="agent_id">'; pd_agent_options($pdo, $agentId); echo '</select></label>'; }
if ($has('status')) {
  echo '<label>স্ট্যাটাস<select name="status"><option value="">সব</option>'
     . '<option value="active"'.($status === 'active' ? ' selected' : '').'>Active</option>'
     . '<option value="inactive"'.($status === 'inactive' ? ' selected' : '').'>Inactive</option></select></label>';
}
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="staff.php">Clear</a></div></form>';

$st = $pdo->prepare("SELECT s.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, ag.shop_name agent_shop" : "")
  . " FROM staff s$joinSql$whereSql ORDER BY "
  . ($hasAgent ? "ag.name ASC, " : "") . "s.name ASC LIMIT 500");
$st->execute($vals); $rows = $st->fetchAll();

$salaryTotal = 0.0; $activeCount = 0;
foreach ($rows as $r) {
  $isActive = !$has('status') || ($r['status'] ?? 'active') === 'active';
  if ($isActive) { $activeCount++; $salaryTotal += (float)pd_first($r, ['salary'], 0); }
}
echo '<div class="grid" style="margin-bottom:14px">'
   . '<div class="card"><div class="muted">স্টাফ (দেখানো হচ্ছে)</div><div class="stat">'.count($rows).'</div></div>'
   . '<div class="card"><div class="muted">Active</div><div class="stat">'.$activeCount.'</div></div>';
if ($has('salary')) {
  echo '<div class="card"><div class="muted">Active বেতন মোট (মাসিক)</div><div class="stat">'.taka($salaryTotal).'</div></div>';
}
echo '</div>';

echo '<div class="tbl"><table><tr><th>নাম</th>'
   . ($hasAgent ? '<th>মার্চেন্ট / দোকান</th>' : '')
   . '<th>মোবাইল</th>'
   . ($has('role') ? '<th>রোল</th>' : '')
   . ($permCol ? '<th>পারমিশন</th>' : '')
   . ($has('salary') ? '<th>বেতন</th>' : '')
   . ($has('status') ? '<th>স্ট্যাটাস</th>' : '')
   . '<th>যোগদান</th></tr>';
foreach ($rows as $r) {
  echo '<tr><td><b>'.pd_show($r, ['name']).'</b></td>';
  if ($hasAgent) {
    echo '<td>' . (!empty($r['agent_id'])
      ? '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>'
        . (!empty($r['agent_shop']) ? '<br><small class="muted">'.e($r['agent_shop']).'</small>' : '')
      : '—') . '</td>';
  }
  echo '<td>'.pd_show($r, ['mobile', 'phone']).'</td>';
  if ($has('role')) echo '<td><span class="badge">'.pd_show($r, ['role']).'</span></td>';
  if ($permCol) {
    $perm = $r[$permCol] ?? null;
    $decoded = is_string($perm) ? json_decode($perm, true) : null;
    if (is_array($decoded)) {
      echo '<td>';
      foreach ($decoded as $k => $v) {
        if (is_bool($v)) { if ($v) echo '<span class="badge">'.e($k).'</span> '; }
        else echo '<span class="badge">'.e($v).'</span> ';
      }
      echo '</td>';
    } else {
      echo '<td>'.($perm === null || $perm === '' ? '—' : e($perm)).'</td>';
    }
  }
  if ($has('salary')) echo '<td>'.pd_money_first($r, ['salary']).'</td>';
  if ($has('status')) echo '<td><span class="badge">'.pd_show($r, ['status']).'</span></td>';
  echo '<td>'.pd_show($r, ['created_at', 'join_date', 'joined_at']).'</td></tr>';
}
if (!$rows) echo '<tr><td colspan="8">কোনো স্টাফ পাওয়া যায়নি।</td></tr>';
echo '</table></div>';
if (!$permCol) echo '<p class="muted">পারমিশন কলাম (permission/permissions) এখনো ডাটাবেজে নেই — মাইগ্রেশন হলে এখানে অটোমেটিক দেখাবে।</p>';
foot();

