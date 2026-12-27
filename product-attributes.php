<?php
declare(strict_types=1);
// Global CRUD: Product Size / Unit / Brand / Weight (?type=size|unit|brand|weight)
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/product_attributes.php';
require_once __DIR__.'/includes/upload.php';
$a=require_admin(); $pdo=db(); pd_ensure_product_attributes($pdo);
$type=$_GET['type']??$_POST['type']??'size';
$defs=pd_attr_defs(); if (!isset($defs[$type])) $type='size';
$def=$defs[$type]; $t=$def['table']; $page='product-'.$type.'s';
if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check(); $act=$_POST['action']??'';
  try {
    if ($act==='attr_save') {
      $id=(int)($_POST['id']??0); $name=trim((string)($_POST['name']??''));
      if (!$name) throw new RuntimeException($def['label'].' নাম লাগবে।');
      $hasImg=!empty($def['image']); // Size/Unit/Weight: no image field (Brand only)
      $exImg=null; if($id){$st=$pdo->prepare("SELECT image_url FROM `$t` WHERE id=?");$st->execute([$id]);$exImg=$st->fetchColumn()?:null;}
      $data=['name'=>$name,'name_bn'=>trim((string)($_POST['name_bn']??''))?:null,'image_url'=>$hasImg?pd_handle_image_upload('image_file','product-'.$type.'s',$exImg):$exImg,
             'status'=>(($_POST['status']??'active')==='inactive'?'inactive':'active'),
             'sort'=>(int)($_POST['sort']??0)];
      $old=null;
      if ($id) { $st=$pdo->prepare("SELECT name FROM `$t` WHERE id=?"); $st->execute([$id]); $old=$st->fetchColumn()?:null; }
      if ($id) $pdo->prepare("UPDATE `$t` SET name=?,name_bn=?,status=?,sort=?,image_url=? WHERE id=?")
                   ->execute([$data['name'],$data['name_bn'],$data['status'],$data['sort'],$data['image_url'],$id]);
      else $pdo->prepare("INSERT INTO `$t`(name,name_bn,status,sort,image_url) VALUES(?,?,?,?,?)")
                   ->execute([$data['name'],$data['name_bn'],$data['status'],$data['sort'],$data['image_url']]);
      // Rename syncs to products using the old name (global list stays linked).
      if ($old && $old!==$name && pd_table_exists($pdo,'products') && pd_has_col($pdo,'products',$def['col']))
        $pdo->prepare("UPDATE products SET `{$def['col']}`=? WHERE `{$def['col']}`=?")->execute([$name,$old]);
      log_activity('admin',(int)$a['id'],'product_'.$type.'_save',$name);
      $_SESSION['ok']=$def['label'].' সেভ হয়েছে (Global)।';
    } elseif ($act==='attr_delete') {
      $id=(int)($_POST['id']??0);
      $st=$pdo->prepare("SELECT name FROM `$t` WHERE id=?"); $st->execute([$id]); $name=$st->fetchColumn();
      if (!$name) throw new RuntimeException('পাওয়া যায়নি।');
      $used=0;
      if (pd_table_exists($pdo,'products') && pd_has_col($pdo,'products',$def['col'])) {
        $st=$pdo->prepare("SELECT COUNT(*) FROM products WHERE `{$def['col']}`=?"); $st->execute([$name]);
        $used=(int)$st->fetchColumn();
      }
      if ($used>0) {
        $pdo->prepare("UPDATE `$t` SET status='inactive' WHERE id=?")->execute([$id]);
        $_SESSION['ok']=$used.'টি পণ্য ব্যবহার করছে — মুছে না ফেলে Inactive করা হয়েছে।';
      } else {
        $pdo->prepare("DELETE FROM `$t` WHERE id=?")->execute([$id]);
        $_SESSION['ok']=$def['label'].' মুছে গেছে।';
      }
      log_activity('admin',(int)$a['id'],'product_'.$type.'_delete',(string)$name);
    }
  } catch (Throwable $ex) { $_SESSION['err']=$ex->getMessage(); }
  header('Location: product-attributes.php?type='.$type); exit;
}
head('Product '.$def['label'].'s',$page); flash();
echo '<h1>'.$def['bn'].' <span class="orange">• Product '.$def['label'].'s (Global)</span></h1>';
echo '<p class="muted">Global list — সব মার্চেন্টের পণ্যে dropdown থেকে এই '.$def['label'].' বেছে নেওয়া যাবে। নাম বদলালে পণ্যেও আপডেট হবে।</p>';
$edit=null;
if (!empty($_GET['edit'])) { $st=$pdo->prepare("SELECT * FROM `$t` WHERE id=?"); $st->execute([(int)$_GET['edit']]); $edit=$st->fetch()?:null; }
echo '<p><a class="btn" href="product-attributes.php?type='.e($type).'&add=1">+ Add New '.e($def['label']).'</a></p>';
if ($edit || !empty($_GET['add'])) {
echo '<form class="card form-grid" method="post" enctype="multipart/form-data" style="width:100%">'.csrf_field()
   .'<input type="hidden" name="action" value="attr_save"><input type="hidden" name="type" value="'.e($type).'">'
   .'<input type="hidden" name="id" value="'.e($edit['id']??'').'">'
   .'<h2 style="grid-column:1/-1;margin:0">'.($edit?'Edit ':'নতুন ').e($def['label']).'</h2>'
   .'<label>নাম (EN)<input name="name" required value="'.e($edit['name']??'').'"></label>'
   .'<label>নাম (বাংলা)<input name="name_bn" value="'.e($edit['name_bn']??'').'"></label>'
   .'<label>Sort<input type="number" name="sort" value="'.e($edit['sort']??'0').'"></label>'
   .'<label>স্ট্যাটাস<select name="status"><option value="active">Active</option><option value="inactive"'.(($edit['status']??'')==='inactive'?' selected':'').'>Inactive</option></select></label>'
   .'<div>'; if (!empty($def['image'])) pd_image_field('image_file',$def['label'].' ছবি',$edit['image_url']??null); echo '<button class="btn">সেভ করুন</button> '.($edit?'<a class="btn ghost" href="product-attributes.php?type='.e($type).'">বাতিল</a>':'').'</div></form>'; }
$q=trim((string)($_GET['q']??'')); $status=$_GET['status']??'';
pd_filter_form('product-attributes.php',['type'=>$type],
  [['q','খুঁজুন','search','Search...'],['status','স্ট্যাটাস','select',[''=>'সব','active'=>'Active','inactive'=>'Inactive']]],
  'product-attributes.php?type='.$type);
$where=[];$vals=[];
if ($q!==''){$where[]='(name LIKE ? OR name_bn LIKE ?)';array_push($vals,pd_like($q),pd_like($q));}
if (in_array($status,['active','inactive'],true)){$where[]='status=?';$vals[]=$status;}
$hasProd=pd_table_exists($pdo,'products') && pd_has_col($pdo,'products',$def['col']);
$sql="SELECT *".($hasProd?",(SELECT COUNT(*) FROM products p WHERE p.`{$def['col']}`=`$t`.name) used_count":",0 used_count")
    ." FROM `$t`".($where?' WHERE '.implode(' AND ',$where):'')." ORDER BY sort,name LIMIT 500";
$st=$pdo->prepare($sql); $st->execute($vals); $rows=$st->fetchAll();
pd_result_count(count($rows));
echo '<div class="tbl"><table><tr><th>'.e($def['label']).'</th><th>বাংলা</th><th>স্ট্যাটাস</th><th>পণ্যে ব্যবহৃত</th><th></th></tr>';
foreach ($rows as $r) {
  echo '<tr><td>'.(!empty($def['image']) && !empty($r['image_url'])?'<img src="'.e($r['image_url']).'" alt="" style="width:36px;height:36px;object-fit:cover;border-radius:8px;vertical-align:middle;margin-right:6px">':'').'<b>'.e($r['name']).'</b></td><td>'.e($r['name_bn']??'—').'</td>'
     .'<td><span class="badge">'.e($r['status']).'</span></td><td>'.e($r['used_count']).'</td><td>'
     .'<a class="btn ghost" href="product-attributes.php?type='.e($type).'&edit='.e($r['id']).'">Edit</a> '
     .'<form method="post" style="display:inline" onsubmit="return confirm(\'Delete / Inactive করবেন?\')">'.csrf_field()
     .'<input type="hidden" name="action" value="attr_delete"><input type="hidden" name="type" value="'.e($type).'">'
     .'<input type="hidden" name="id" value="'.e($r['id']).'"><button class="btn ghost">Delete</button></form></td></tr>';
}
if (!$rows) echo '<tr><td colspan="5">কিছু পাওয়া যায়নি।</td></tr>';
echo '</table></div>'; foot();
