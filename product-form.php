<?php
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/business_categories.php';
require_once __DIR__.'/includes/product_attributes.php';
require_once __DIR__.'/includes/upload.php';
$a=require_admin(); $pdo=db(); pd_ensure_merchant_id($pdo); ensure_business_categories($pdo); pd_ensure_product_attributes($pdo);
if (!pd_has_col($pdo,'products','gallery_images')) { try{$pdo->exec("ALTER TABLE products ADD COLUMN gallery_images TEXT NULL");}catch(Throwable $ex){} }
$id=(int)($_GET['id']??$_POST['id']??0);
if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check();
  try {
    $name=trim($_POST['name']??''); if (!$name) throw new RuntimeException('পণ্যের নাম লাগবে।');
    $data=['name'=>$name,'name_bn'=>trim($_POST['name_bn']??'')?:null,'sku'=>trim($_POST['sku']??'')?:null,
      'price'=>(float)($_POST['price']??0),'cost_price'=>(float)($_POST['cost_price']??0),
      'stock'=>(int)($_POST['stock']??0),'unit'=>trim($_POST['unit']??'pcs')?:'pcs',
      'status'=>(($_POST['status']??'active')==='inactive'?'inactive':'active')];
    if (pd_has_col($pdo,'products','category_id')) {
      $cid=(int)($_POST['category_id']??0);
      if ($cid>0) { $st=$pdo->prepare("SELECT id FROM categories WHERE id=?"); $st->execute([$cid]);
        if (!$st->fetch()) throw new RuntimeException('ক্যাটাগরি পাওয়া যায়নি।'); $data['category_id']=$cid;
      } else $data['category_id']=null;
    }
    if (pd_has_col($pdo,'products','image_url')) { $ex=null; if($id){$st=$pdo->prepare("SELECT image_url FROM products WHERE id=?");$st->execute([$id]);$ex=$st->fetchColumn()?:null;} $data['image_url']=pd_handle_image_upload('image_file','products',$ex); }
    if (pd_has_col($pdo,'products','gallery_images')) { $exG=[]; if($id){$st=$pdo->prepare("SELECT gallery_images FROM products WHERE id=?");$st->execute([$id]);$gj=$st->fetchColumn();$exG=$gj?(json_decode($gj,true)?:[]):[];} $data['gallery_images']=json_encode(pd_handle_images_upload('gallery_files','products-gallery',$exG)); }
    foreach (['batch_no','size','color','brand','shade','weight','barcode'] as $f)
      if (pd_has_col($pdo,'products',$f)) $data[$f]=trim($_POST[$f]??'')?:null;
    if (pd_has_col($pdo,'products','expiry_date')) {
      $exp=trim($_POST['expiry_date']??'');
      $data['expiry_date']=($exp!=='' && preg_match('/^\d{4}-\d{2}-\d{2}$/',$exp))?$exp:null;
    }
    $fields=array_keys($data);
    if ($id) {
      $set=implode(',',array_map(function($f){return "$f=?";},$fields));
      $pdo->prepare("UPDATE products SET $set WHERE id=?")->execute([...array_values($data),$id]);
    } else {
      $marks=implode(',',array_fill(0,count($fields),'?'));
      $pdo->prepare("INSERT INTO products(".implode(',',$fields).") VALUES($marks)")->execute(array_values($data));
    }
    log_activity('admin',(int)$a['id'],'product_save',$name);
    $_SESSION['ok']='পণ্য সেভ হয়েছে।';
    header('Location: index.php?page=products'); exit;
  } catch (Throwable $ex) { $_SESSION['err']=$ex->getMessage(); header('Location: product-form.php'.($id?'?id='.$id:'')); exit; }
}
$edit=null;
if ($id) { $st=$pdo->prepare("SELECT * FROM products WHERE id=?"); $st->execute([$id]); $edit=$st->fetch()?:null; }
$pCols=pd_columns($pdo,'products');
$extraLabels=['expiry_date'=>'মেয়াদ শেষ (Expiry)','batch_no'=>'Batch No','color'=>'Color','shade'=>'Shade','barcode'=>'Barcode'];
$editAgent='Global';
if ($edit && !empty($edit['agent_id'])) {
  $st=$pdo->prepare("SELECT name FROM agents WHERE id=?"); $st->execute([(int)$edit['agent_id']]);
  $editAgent=$st->fetchColumn()?:('#'.$edit['agent_id']);
}
head($edit?'Edit Product':'Add New Product','products'); flash();
echo '<div style="display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap"><h1 style="margin:0">'.($edit?'পণ্য এডিট':'Add New Product').'</h1><a class="btn ghost" href="index.php?page=products">← Products</a></div>';
echo '<form class="card form-grid" method="post" enctype="multipart/form-data" style="margin-top:14px;width:100%">'.csrf_field().'<input type="hidden" name="id" value="'.e($edit['id']??'').'">';
if ($edit) echo '<p class="muted">মার্চেন্ট: <b>'.e($editAgent).'</b> (মার্চেন্ট বদলানো যাবে না)</p>';
echo '<label>নাম (EN)<input name="name" required value="'.e($edit['name']??'').'"></label><label>নাম (বাংলা)<input name="name_bn" value="'.e($edit['name_bn']??'').'"></label>';
if (in_array('category_id',$pCols,true) && pd_table_exists($pdo,'categories')) {
  echo '<label>ক্যাটাগরি<select name="category_id"><option value="0">— ক্যাটাগরি নেই —</option>';
  $catSql="SELECT c.id,c.name,".(pd_has_col($pdo,'categories','name_bn')?"c.name_bn":"NULL name_bn").(pd_has_col($pdo,'categories','agent_id')?",CONCAT(a.name,' (',CASE WHEN a.account_type='personal' THEN COALESCE(NULLIF(a.user_id,''),CONCAT('PD-',LPAD(a.id,3,'0'))) ELSE COALESCE(NULLIF(a.merchant_id,''),CONCAT('PDM-',LPAD(a.id,3,'0'))) END,')') agent_name":"")." FROM categories c"
    .(pd_has_col($pdo,'categories','agent_id')?" LEFT JOIN agents a ON a.id=c.agent_id":"")." ORDER BY c.name";
  foreach($pdo->query($catSql)->fetchAll() as $c)
    echo '<option value="'.e($c['id']).'"'.((int)($edit['category_id']??0)===(int)$c['id']?' selected':'').'>'
      .e(($c['name_bn']??$c['name']).' / '.$c['name'].(!empty($c['agent_name'])?' — '.$c['agent_name']:' (Global)')).'</option>';
  echo '</select></label>';
}
if (in_array('image_url',$pCols,true)) pd_image_field('image_file','পণ্যের ছবি',$edit['image_url']??null);
if (in_array('gallery_images',$pCols,true)) pd_images_field('gallery_files','পণ্যের গ্যালারি ছবি',!empty($edit['gallery_images'])?(json_decode($edit['gallery_images'],true)?:[]):[]);
echo '<label>SKU<input name="sku" value="'.e($edit['sku']??'').'"></label><label>দাম ৳<input type="number" step="0.01" name="price" required value="'.e($edit['price']??'').'"></label>';
echo '<label>কেনা দাম ৳<input type="number" step="0.01" name="cost_price" value="'.e($edit['cost_price']??'0').'"></label><label>স্টক<input type="number" name="stock" value="'.e($edit['stock']??'0').'"></label>';
echo '<label>Unit (Global)<select name="unit">'; pd_attr_options($pdo,'unit',$edit['unit']??'pcs'); echo '</select></label>';
foreach (['size'=>'Size','brand'=>'Brand','weight'=>'Weight'] as $af=>$al) {
  if (!in_array($af,$pCols,true)) continue;
  echo '<label>'.$al.' (Global)<select name="'.$af.'">'; pd_attr_options($pdo,$af,$edit[$af]??null); echo '</select></label>';
}
foreach ($extraLabels as $f=>$label) {
  if (!in_array($f,$pCols,true)) continue;
  echo '<label>'.e($label).'<input type="'.($f==='expiry_date'?'date':'text').'" name="'.$f.'" value="'.e($edit[$f]??'').'"></label>';
}
echo '<label>স্ট্যাটাস<select name="status"><option value="active">Active</option><option value="inactive"'.(($edit['status']??'')==='inactive'?' selected':'').'>Inactive</option></select></label>';
echo '<button class="btn">সেভ করুন</button> <a class="btn ghost" href="index.php?page=products">বাতিল</a></form>';
foot();

