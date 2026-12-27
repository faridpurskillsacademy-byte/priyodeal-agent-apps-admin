<?php
// Global product attributes: Size / Unit / Brand / Weight.
// One global list for all agents. Products keep the chosen NAME in
// products.size/unit/brand/weight (existing API/app unchanged),
// dropdowns are fed from these tables.
function pd_attr_defs(): array {
  return [
    'size'   => ['table'=>'product_sizes',   'col'=>'size',   'label'=>'Size',   'bn'=>'সাইজ',   'image'=>false,   'seed'=>['S','M','L','XL','XXL','Free Size']],
    'unit'   => ['table'=>'product_units',   'col'=>'unit',   'label'=>'Unit',   'bn'=>'ইউনিট',  'image'=>false,  'seed'=>['pcs','kg','g','litre','ml','box','packet','dozen','pair','set']],
    'brand'  => ['table'=>'product_brands',  'col'=>'brand',  'label'=>'Brand',  'bn'=>'ব্র্যান্ড','image'=>true,'seed'=>[]],
    'weight' => ['table'=>'product_weights', 'col'=>'weight', 'label'=>'Weight', 'bn'=>'ওজন',    'image'=>false,    'seed'=>['100g','250g','500g','1kg','2kg','5kg']],
  ];
}
function pd_ensure_product_attributes(PDO $pdo): void {
  static $done=false; if ($done) return; $done=true;
  foreach (pd_attr_defs() as $def) {
    $t=$def['table'];
    try {
      $pdo->exec("CREATE TABLE IF NOT EXISTS `$t`(
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        name VARCHAR(120) NOT NULL, name_bn VARCHAR(120) NULL,
        status ENUM('active','inactive') NOT NULL DEFAULT 'active',
        sort INT NOT NULL DEFAULT 0, image_url VARCHAR(500) NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE KEY uq_name(name), INDEX idx_status_sort(status,sort)
      ) ENGINE=InnoDB");
      if (!pd_has_col($pdo,$t,'image_url')) { try{$pdo->exec("ALTER TABLE `$t` ADD COLUMN image_url VARCHAR(500) NULL");}catch(Throwable $ex){} }
      // Migrate existing product values into the global list (safe, no data loss).
      if (pd_table_exists($pdo,'products') && pd_has_col($pdo,'products',$def['col'])) {
        $col=$def['col'];
        $pdo->exec("INSERT IGNORE INTO `$t`(name) SELECT DISTINCT TRIM(`$col`) FROM products WHERE `$col` IS NOT NULL AND TRIM(`$col`)<>''");
      }
      $st=$pdo->prepare("INSERT IGNORE INTO `$t`(name,sort) VALUES(?,?)");
      foreach ($def['seed'] as $i=>$n) $st->execute([$n,$i]);
    } catch (Throwable $ex) { /* graceful: page shows empty state */ }
  }
}
function pd_attr_options(PDO $pdo, string $type, ?string $current): void {
  $def=pd_attr_defs()[$type] ?? null; if (!$def) return;
  $seen=[];
  echo '<option value="">— '.e($def['label']).' নেই —</option>';
  if (pd_table_exists($pdo,$def['table'])) {
    foreach ($pdo->query("SELECT name,name_bn,status FROM `{$def['table']}` ORDER BY sort,name")->fetchAll() as $r) {
      if ($r['status']!=='active' && $r['name']!==$current) continue;
      $seen[$r['name']]=1;
      echo '<option value="'.e($r['name']).'"'.($current===$r['name']?' selected':'').'>'
         .e($r['name'].(!empty($r['name_bn'])?' / '.$r['name_bn']:'').($r['status']!=='active'?' (Inactive)':'')).'</option>';
    }
  }
  if ($current && !isset($seen[$current]))
    echo '<option value="'.e($current).'" selected>'.e($current).' (আগের মান)</option>';
}
