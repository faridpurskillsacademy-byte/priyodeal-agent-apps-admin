<?php
declare(strict_types=1);
// Admin: ব্যবসার ধরন (business categories) CRUD.
// Delete is soft (status=inactive) when agents use the category,
// hard delete only when no agent uses it.
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/business_categories.php';
$a = require_admin();
$pdo = db();
ensure_business_categories($pdo);

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  csrf_check();
  $act = $_POST['action'] ?? '';
  try {
    if ($act === 'bc_save') {
      $id = (int)($_POST['id'] ?? 0);
      $nameBn = trim((string)($_POST['name_bn'] ?? ''));
      $nameEn = trim((string)($_POST['name_en'] ?? ''));
      $slug = strtolower(trim((string)($_POST['slug'] ?? '')));
      $icon = trim((string)($_POST['icon'] ?? '')) ?: null;
      $sort = (int)($_POST['sort'] ?? 0);
      $status = ($_POST['status'] ?? 'active') === 'inactive' ? 'inactive' : 'active';
      $features = bc_decode_features($_POST['features'] ?? []);
      if (!$nameBn || !$nameEn) throw new RuntimeException('নাম (বাংলা) ও নাম (EN) দুটোই লাগবে।');
      if (!preg_match('/^[a-z0-9]+(-[a-z0-9]+)*$/', $slug)) {
        throw new RuntimeException('Slug শুধু ছোট হাতের ইংরেজি অক্ষর, সংখ্যা ও হাইফেন (-) হতে পারবে। যেমন: cosmetics');
      }
      $st = $pdo->prepare("SELECT id FROM business_categories WHERE slug=? AND id<>?");
      $st->execute([$slug, $id]);
      if ($st->fetch()) throw new RuntimeException('এই slug আগেই আছে: '.$slug);
      $vals = [$nameBn, $nameEn, $slug, $icon,
               json_encode($features, JSON_UNESCAPED_UNICODE), $sort, $status];
      if ($id) {
        $pdo->prepare("UPDATE business_categories
          SET name_bn=?,name_en=?,slug=?,icon=?,features=?,`sort`=?,status=? WHERE id=?")
          ->execute([...$vals, $id]);
        log_activity('admin', (int)$a['id'], 'business_category_update', $slug);
        $_SESSION['ok'] = 'ব্যবসার ধরন আপডেট হয়েছে (MySQL)।';
      } else {
        $pdo->prepare("INSERT INTO business_categories(name_bn,name_en,slug,icon,features,`sort`,status)
          VALUES(?,?,?,?,?,?,?)")->execute($vals);
        log_activity('admin', (int)$a['id'], 'business_category_create', $slug);
        $_SESSION['ok'] = 'নতুন ব্যবসার ধরন যোগ হয়েছে (MySQL)।';
      }
    } elseif ($act === 'bc_delete') {
      $id = (int)($_POST['id'] ?? 0);
      $st = $pdo->prepare("SELECT slug FROM business_categories WHERE id=?");
      $st->execute([$id]); $row = $st->fetch();
      if (!$row) throw new RuntimeException('ব্যবসার ধরন পাওয়া যায়নি।');
      $st = $pdo->prepare("SELECT COUNT(*) FROM agents WHERE business_category_id=?");
      $st->execute([$id]); $used = (int)$st->fetchColumn();
      if ($used > 0) {
        // Agents use it: soft delete only, so their category/features stay intact.
        $pdo->prepare("UPDATE business_categories SET status='inactive' WHERE id=?")->execute([$id]);
        log_activity('admin', (int)$a['id'], 'business_category_soft_delete', $row['slug']);
        $_SESSION['ok'] = $used.' জন এজেন্ট এই ধরন ব্যবহার করছে — তাই মুছে না ফেলে Inactive করা হয়েছে। নতুন রেজিস্ট্রেশনে আর দেখাবে না।';
      } else {
        $pdo->prepare("DELETE FROM business_categories WHERE id=?")->execute([$id]);
        log_activity('admin', (int)$a['id'], 'business_category_delete', $row['slug']);
        $_SESSION['ok'] = 'ব্যবসার ধরন মুছে গেছে।';
      }
    }
  } catch (Throwable $ex) {
    $_SESSION['err'] = ($ex instanceof PDOException && (string)$ex->getCode() === '23000')
      ? 'এই slug আগেই আছে। অন্য slug দিন।' : $ex->getMessage();
  }
  header('Location: business-categories.php'); exit;
}

head('ব্যবসার ধরন', 'business-categories'); flash();

$edit = null;
if (!empty($_GET['edit'])) {
  $st = $pdo->prepare("SELECT * FROM business_categories WHERE id=?");
  $st->execute([(int)$_GET['edit']]); $edit = $st->fetch() ?: null;
}
$editFeatures = $edit ? bc_decode_features($edit['features']) : bc_decode_features(
  json_encode(['pos','inventory','purchase','cashbook','staff','online_store','barcode','supplier','reports']));

echo '<h1>ব্যবসার ধরন <span class="orange">• Business Categories</span></h1>';
echo '<p class="muted">অ্যাপে রেজিস্ট্রেশনের সময় এজেন্ট এই তালিকা থেকে নিজের ব্যবসার ধরন বেছে নেয়। '
   . 'কোন ধরনে কোন ফিচার (POS, স্টক, মেয়াদ ইত্যাদি) দেখাবে, তা এখান থেকে ঠিক করা যায়।</p>';
echo '<p><a class="btn" href="business-categories.php?add=1">+ Add New Business Category</a></p>';
$showForm = $edit || !empty($_GET['add']);
if ($showForm) {

// --- Add / edit form ---
echo '<form class="card form-grid" method="post" style="width:100%">'.csrf_field()
   . '<input type="hidden" name="action" value="bc_save">'
   . '<input type="hidden" name="id" value="'.e($edit['id'] ?? '').'">'.'<h2 style=\"grid-column:1/-1;margin:0\">'.($edit ? 'ব্যবসার ধরন এডিট' : 'নতুন ব্যবসার ধরন').'</h2>';
echo '<label>নাম (বাংলা)<input name="name_bn" required value="'.e($edit['name_bn'] ?? '').'" placeholder="কসমেটিকস"></label>';
echo '<label>নাম (EN)<input name="name_en" required value="'.e($edit['name_en'] ?? '').'" placeholder="Cosmetics"></label>';
echo '<label>Slug<input name="slug" required pattern="[a-z0-9]+(-[a-z0-9]+)*" value="'.e($edit['slug'] ?? '').'" placeholder="cosmetics"></label>';
echo '<label>Icon (emoji / text)<input name="icon" maxlength="64" value="'.e($edit['icon'] ?? '').'" placeholder="💄"></label>';
echo '<label>ক্রম (Sort — ছোট সংখ্যা আগে)<input type="number" name="sort" value="'.e($edit['sort'] ?? '0').'"></label>';
echo '<label>স্ট্যাটাস<select name="status"><option value="active">Active</option>'
   . '<option value="inactive"'.(($edit['status'] ?? '') === 'inactive' ? ' selected' : '').'>Inactive</option></select></label>';
echo '<fieldset class="checks"><legend>ফিচার (Features)</legend>';
foreach (bc_feature_labels() as $key => $label) {
  echo '<label><input type="checkbox" name="features[]" value="'.e($key).'"'
     . (in_array($key, $editFeatures, true) ? ' checked' : '').'> '.e($label)
     . ' <small class="muted">'.e($key).'</small></label>';
}
echo '</fieldset>';
echo '<button class="btn">সেভ করুন</button> ';
echo ' <a class="btn ghost" href="business-categories.php">বাতিল</a>';
echo '</form>'; } // end showForm

// --- List ---
pd_filter_form('business-categories.php',[],[['q','খুঁজুন (নাম/slug)','search'],['status','স্ট্যাটাস','select',[''=>'সব','active'=>'Active','inactive'=>'Inactive']]],'business-categories.php');
$where=['1=1'];$pp=[];
if(!empty($_GET['q'])){$where[]='(bc.name_bn LIKE ? OR bc.name_en LIKE ? OR bc.slug LIKE ?)';array_push($pp,pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']));}
if(in_array($_GET['status']??'',['active','inactive'],true)){$where[]='bc.status=?';$pp[]=$_GET['status'];}
$st=$pdo->prepare("SELECT bc.*, COUNT(a.id) agents_count FROM business_categories bc LEFT JOIN agents a ON a.business_category_id = bc.id WHERE ".implode(' AND ',$where)." GROUP BY bc.id ORDER BY bc.`sort` ASC, bc.id ASC");
$st->execute($pp); $rows=$st->fetchAll();
pd_result_count(count($rows));
echo '<div class="tbl"><table><tr><th>ব্যবসার ধরন</th><th>ফিচার</th><th>এজেন্ট</th><th></th></tr>';
foreach ($rows as $r) {
  echo '<tr><td><b>'.e($r['icon']).' '.e($r['name_bn']).'</b><br>'.e($r['name_en'])
     . ' <small class="muted">'.e($r['slug']).'</small>'
     . '<br><span class="badge">'.e($r['status']).'</span> <small class="muted">sort '.e($r['sort']).'</small></td><td>';
  foreach (bc_decode_features($r['features']) as $f) echo '<span class="badge">'.e($f).'</span> ';
  echo '</td><td>'.e($r['agents_count']).'</td><td>'
     . '<a class="btn ghost" href="business-categories.php?edit='.e($r['id']).'">Edit</a> '
     . '<form method="post" style="display:inline" onsubmit="return confirm(\'Delete / Inactive করবেন?\')">'
     . csrf_field().'<input type="hidden" name="action" value="bc_delete">'
     . '<input type="hidden" name="id" value="'.e($r['id']).'">'
     . '<button class="btn ghost">Delete</button></form></td></tr>';
}
if (!$rows) echo '<tr><td colspan="4">এখনো কোনো ব্যবসার ধরন নেই।</td></tr>';
echo '</table></div>';
foot();

