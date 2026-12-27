<?php
declare(strict_types=1);
// Admin: পণ্যের ক্যাটাগরি (product categories) CRUD.
// agent_id NULL = global category (সব মার্চেন্ট দেখে); otherwise agent-scoped.
// Delete is soft (status=inactive) when products use the category.
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/upload.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

if (!pd_table_exists($pdo, 'categories')) {
  head('পণ্যের ক্যাটাগরি', 'product-categories'); flash();
  echo '<h1>পণ্যের ক্যাটাগরি <span class="orange">• Product Categories</span></h1>';
  pd_not_migrated('পণ্যের ক্যাটাগরি', 'categories');
  foot(); exit;
}
if (!pd_has_col($pdo,'categories','image_url')) { try{$pdo->exec("ALTER TABLE categories ADD COLUMN image_url VARCHAR(500) NULL");}catch(Throwable $ex){} }
$cols = pd_columns($pdo, 'categories');
$has = function (string $c) use ($cols): bool { return in_array($c, $cols, true); };
$hasAgent = $has('agent_id');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  csrf_check();
  $act = $_POST['action'] ?? '';
  try {
    if ($act === 'cat_save') {
      $id = (int)($_POST['id'] ?? 0);
      $name = trim((string)($_POST['name'] ?? ''));
      if (!$name) throw new RuntimeException('ক্যাটাগরির নাম (EN) লাগবে।');
      $data = ['name' => $name];
      if ($has('name_bn')) $data['name_bn'] = trim((string)($_POST['name_bn'] ?? '')) ?: null;
      if ($has('image_url')) { $exImg=null; if($id){$st=$pdo->prepare("SELECT image_url FROM categories WHERE id=?");$st->execute([$id]);$exImg=$st->fetchColumn()?:null;} $data['image_url']=pd_handle_image_upload('image_file','categories',$exImg); }
      if ($has('status')) {
        $data['status'] = ($_POST['status'] ?? 'active') === 'inactive' ? 'inactive' : 'active';
      }
      if ($hasAgent) {
        $agentId = (int)($_POST['agent_id'] ?? 0);
        if ($agentId > 0) {
          $st = $pdo->prepare("SELECT id FROM agents WHERE id=?");
          $st->execute([$agentId]);
          if (!$st->fetch()) throw new RuntimeException('মার্চেন্ট পাওয়া যায়নি।');
          $data['agent_id'] = $agentId;
        } else {
          $data['agent_id'] = null; // global
        }
      }
      $fields = array_keys($data);
      if ($id) {
        $set = implode(',', array_map(function ($f) { return "$f=?"; }, $fields));
        $pdo->prepare("UPDATE categories SET $set WHERE id=?")
            ->execute([...array_values($data), $id]);
        log_activity('admin', (int)$a['id'], 'product_category_update', $name);
        $_SESSION['ok'] = 'ক্যাটাগরি আপডেট হয়েছে।';
      } else {
        $marks = implode(',', array_fill(0, count($fields), '?'));
        $pdo->prepare("INSERT INTO categories(" . implode(',', $fields) . ") VALUES($marks)")
            ->execute(array_values($data));
        log_activity('admin', (int)$a['id'], 'product_category_create', $name);
        $_SESSION['ok'] = 'নতুন ক্যাটাগরি যোগ হয়েছে।';
      }
    } elseif ($act === 'cat_delete') {
      $id = (int)($_POST['id'] ?? 0);
      $st = $pdo->prepare("SELECT * FROM categories WHERE id=?");
      $st->execute([$id]); $row = $st->fetch();
      if (!$row) throw new RuntimeException('ক্যাটাগরি পাওয়া যায়নি।');
      $used = 0;
      if (pd_table_exists($pdo, 'products') && pd_has_col($pdo, 'products', 'category_id')) {
        $st = $pdo->prepare("SELECT COUNT(*) FROM products WHERE category_id=?");
        $st->execute([$id]); $used = (int)$st->fetchColumn();
      }
      if ($used > 0 && $has('status')) {
        $pdo->prepare("UPDATE categories SET status='inactive' WHERE id=?")->execute([$id]);
        log_activity('admin', (int)$a['id'], 'product_category_soft_delete', (string)$row['name']);
        $_SESSION['ok'] = $used . 'টি পণ্য এই ক্যাটাগরি ব্যবহার করছে — তাই মুছে না ফেলে Inactive করা হয়েছে।';
      } elseif ($used > 0) {
        throw new RuntimeException($used . 'টি পণ্য এই ক্যাটাগরি ব্যবহার করছে — আগে পণ্যগুলোর ক্যাটাগরি বদলান।');
      } else {
        $pdo->prepare("DELETE FROM categories WHERE id=?")->execute([$id]);
        log_activity('admin', (int)$a['id'], 'product_category_delete', (string)$row['name']);
        $_SESSION['ok'] = 'ক্যাটাগরি মুছে গেছে।';
      }
    }
  } catch (Throwable $ex) {
    $_SESSION['err'] = $ex->getMessage();
  }
  header('Location: product-categories.php'); exit;
}

head('পণ্যের ক্যাটাগরি', 'product-categories'); flash();

$edit = null;
if (!empty($_GET['edit'])) {
  $st = $pdo->prepare("SELECT * FROM categories WHERE id=?");
  $st->execute([(int)$_GET['edit']]); $edit = $st->fetch() ?: null;
}
$q = trim((string)($_GET['q'] ?? ''));
$agentFilter = (int)($_GET['agent_id'] ?? 0); // 0=all, -1=global only, >0=agent

echo '<h1>পণ্যের ক্যাটাগরি <span class="orange">• Product Categories</span></h1>';
echo '<p class="muted">Global ক্যাটাগরি সব মার্চেন্ট দেখতে পায়। কোনো মার্চেন্ট বেছে দিলে ক্যাটাগরিটি শুধু ওই মার্চেন্টের জন্য থাকবে।</p>';
echo '<p><a class="btn" href="product-categories.php?add=1">+ Add New Category</a></p>';
$showForm = $edit || !empty($_GET['add']);
if ($showForm) {

// --- Add / edit form ---
echo '<form class="card form-grid" method="post" enctype="multipart/form-data" style="width:100%">'.csrf_field()
   . '<input type="hidden" name="action" value="cat_save">'
   . '<input type="hidden" name="id" value="'.e($edit['id'] ?? '').'">'.'<h2 style=\"grid-column:1/-1;margin:0\">'.($edit ? 'ক্যাটাগরি এডিট' : 'নতুন ক্যাটাগরি').'</h2>';
echo '<label>নাম (EN)<input name="name" required value="'.e($edit['name'] ?? '').'" placeholder="Cosmetics"></label>';
if ($has('name_bn')) {
  echo '<label>নাম (বাংলা)<input name="name_bn" value="'.e($edit['name_bn'] ?? '').'" placeholder="কসমেটিকস"></label>';
}
if ($hasAgent) {
  echo '<label>মার্চেন্ট (খালি = Global)<select name="agent_id"><option value="0">Global — সব মার্চেন্ট</option>';
  $sel = (int)($edit['agent_id'] ?? 0);
  foreach ($pdo->query("SELECT id,name,shop_name,merchant_id,user_id,account_type FROM agents ORDER BY name")->fetchAll() as $ag) {
    echo '<option value="'.e($ag['id']).'"'.((int)$ag['id'] === $sel ? ' selected' : '').'>'
       . e(pd_person_label($ag)) . '</option>';
  }
  echo '</select></label>';
}
if ($has('status')) {
  echo '<label>স্ট্যাটাস<select name="status"><option value="active">Active</option>'
     . '<option value="inactive"'.(($edit['status'] ?? '') === 'inactive' ? ' selected' : '').'>Inactive</option></select></label>';
}
if ($has('image_url')) pd_image_field('image_file','ক্যাটাগরির ছবি',$edit['image_url']??null);
echo '<button class="btn">সেভ করুন</button> ';
echo ' <a class="btn ghost" href="product-categories.php">বাতিল</a>';
echo '</form>'; } // end showForm

// --- Filter + list ---
$where = []; $vals = [];
if ($q !== '') {
  $like = pd_like($q);
  $parts = ["c.name LIKE ? ESCAPE '\\\\'"]; $vals[] = $like;
  if ($has('name_bn')) { $parts[] = "c.name_bn LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  $where[] = '(' . implode(' OR ', $parts) . ')';
}
if ($hasAgent && $agentFilter === -1) $where[] = 'c.agent_id IS NULL';
if ($hasAgent && $agentFilter > 0) { $where[] = 'c.agent_id=?'; $vals[] = $agentFilter; }
$whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';
$hasProducts = pd_table_exists($pdo, 'products') && pd_has_col($pdo, 'products', 'category_id');

echo '<form class="card filter-bar" method="get">';
echo '<label>খুঁজুন<input name="q" value="'.e($q).'"></label>';
if ($hasAgent) {
  echo '<label>স্কোপ<select name="agent_id">'
     . '<option value="0"'.($agentFilter === 0 ? ' selected' : '').'>সব</option>'
     . '<option value="-1"'.($agentFilter === -1 ? ' selected' : '').'>শুধু Global</option>';
  foreach ($pdo->query("SELECT id,name,merchant_id,user_id,account_type FROM agents ORDER BY name")->fetchAll() as $ag) {
    echo '<option value="'.e($ag['id']).'"'.((int)$ag['id'] === $agentFilter ? ' selected' : '').'>'.e(pd_person_label($ag)).'</option>';
  }
  echo '</select></label>';
}
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="product-categories.php">Clear</a></div></form>';

$st = $pdo->prepare("SELECT c.*"
  . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
  . ($hasProducts ? ", (SELECT COUNT(*) FROM products p WHERE p.category_id=c.id) products_count" : ", 0 products_count")
  . " FROM categories c"
  . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=c.agent_id" : "")
  . $whereSql . " ORDER BY c.name ASC LIMIT 500");
$st->execute($vals); $rows = $st->fetchAll();

echo '<div class="tbl"><table><tr><th>ক্যাটাগরি</th><th>স্কোপ / মার্চেন্ট</th><th>পণ্য</th><th></th></tr>';
foreach ($rows as $r) {
  $confirm = 'Delete / Inactive করবেন? ক্যাটাগরি: ' . ($r['name_bn'] ?? $r['name']);
  echo '<tr><td>'.(!empty($r['image_url'])?'<img src="'.e($r['image_url']).'" alt="" style="width:36px;height:36px;object-fit:cover;border-radius:8px;vertical-align:middle;margin-right:6px">':'').'<b>'.e($r['name_bn'] ?? $r['name']).'</b><br>'.e($r['name'])
     . ($has('status') ? '<br><span class="badge">'.e($r['status']).'</span>' : '')
     . '</td><td>';
  if ($hasAgent && !empty($r['agent_id'])) {
    echo '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>';
  } else {
    echo '<span class="badge">Global</span>';
  }
  echo '</td><td>'.e($r['products_count']).'</td><td>'
     . '<a class="btn ghost" href="product-categories.php?edit='.e($r['id']).'">Edit</a> '
     . '<form method="post" style="display:inline" onsubmit="return confirm('.e(json_encode($confirm, JSON_UNESCAPED_UNICODE) ?: '""').')">'
     . csrf_field().'<input type="hidden" name="action" value="cat_delete">'
     . '<input type="hidden" name="id" value="'.e($r['id']).'">'
     . '<button class="btn ghost">Delete</button></form></td></tr>';
}
if (!$rows) echo '<tr><td colspan="4">কোনো ক্যাটাগরি পাওয়া যায়নি।</td></tr>';
echo '</table></div>';
foot();

