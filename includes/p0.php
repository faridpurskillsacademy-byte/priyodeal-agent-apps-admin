<?php
/* P0 mixing fix: platform vs merchant hisab alada.
   Roles: Admin(web) / Merchant(business PDM-, app) / User(personal PD-, app)
          / Supplier(merchant record) / Courier(delivery partner).
   Agent role nai (PDF-e Agent=Merchant chilo, vul). No data delete:
   sob migration additive column/table + backfill. */
declare(strict_types=1);
if(!function_exists('pd_table_exists')){
  function pd_table_exists(PDO $pdo,string $t):bool{try{$st=$pdo->prepare("SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?");$st->execute([$t]);return (int)$st->fetchColumn()>0;}catch(Throwable $ex){return false;}}
}
if(!function_exists('pd_has_col')){
  function pd_has_col(PDO $pdo,string $t,string $c):bool{try{$st=$pdo->prepare("SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=?");$st->execute([$t,$c]);return (int)$st->fetchColumn()>0;}catch(Throwable $ex){return false;}}
}

function pd_p0_schema(PDO $pdo): void {
  static $done=false; if($done) return; $done=true;
  $add=function(string $t,string $c,string $def) use($pdo){
    if(pd_table_exists($pdo,$t) && !pd_has_col($pdo,$t,$c)){
      try{$pdo->exec("ALTER TABLE `$t` ADD COLUMN `$c` $def");}catch(Throwable $ex){}
    }
  };
  // Customer identity: app User (PD-) link, party_id (merchant buyer) alada thakbe.
  $add('orders','customer_user_id',"INT UNSIGNED NULL");
  $add('bookings','customer_user_id',"INT UNSIGNED NULL");
  $add('support_tickets','customer_user_id',"INT UNSIGNED NULL");
  // Payment payer/payee: customer|merchant|courier|admin|supplier + id.
  $add('payment_transactions','payer_type',"VARCHAR(20) NULL");
  $add('payment_transactions','payer_id',"INT UNSIGNED NULL");
  $add('payment_transactions','payee_type',"VARCHAR(20) NULL");
  $add('payment_transactions','payee_id',"INT UNSIGNED NULL");
  $add('payment_transactions','courier_id',"INT UNSIGNED NULL");
  // Cashbook scope: platform (PriyoDeal nijer) vs merchant (dokaner).
  $add('cashbook','scope',"ENUM('platform','merchant','user') NOT NULL DEFAULT 'merchant'");
  // Courier COD transaction table.
  try{$pdo->exec("CREATE TABLE IF NOT EXISTS courier_transactions(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    courier_id INT UNSIGNED NULL, merchant_id INT UNSIGNED NULL,
    order_id INT UNSIGNED NULL, customer_user_id INT UNSIGNED NULL,
    type ENUM('cod_collection','delivery_charge','courier_payment','merchant_settlement','refund') NOT NULL DEFAULT 'cod_collection',
    amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    method ENUM('cash','bkash','nagad','rocket','bank','cod','other') NOT NULL DEFAULT 'cod',
    status ENUM('pending','collected','settled','paid','failed') NOT NULL DEFAULT 'pending',
    trx_id VARCHAR(80) NULL, note TEXT NULL, entry_date DATE NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_ct_courier(courier_id,status), INDEX idx_ct_merchant(merchant_id),
    INDEX idx_ct_order(order_id)) ENGINE=InnoDB");}catch(Throwable $ex){}
  // Backfills (idempotent, data delete nai).
  try{
    if(pd_has_col($pdo,'cashbook','scope'))
      $pdo->exec("UPDATE cashbook SET scope='platform' WHERE agent_id IS NULL");
    if(pd_has_col($pdo,'orders','customer_user_id'))
      $pdo->exec("UPDATE orders o JOIN agents u ON u.account_type='personal'
        AND u.mobile=o.customer_mobile AND o.customer_mobile<>''
        SET o.customer_user_id=u.id WHERE o.customer_user_id IS NULL");
    if(pd_table_exists($pdo,'payment_transactions') && pd_has_col($pdo,'payment_transactions','payer_type')){
      $pdo->exec("UPDATE payment_transactions pt LEFT JOIN agents ag ON ag.id=pt.agent_id SET
        pt.payer_type=CASE pt.type WHEN 'customer_payment' THEN 'customer'
          WHEN 'merchant_payment' THEN 'merchant' WHEN 'settlement' THEN 'admin'
          WHEN 'withdrawal' THEN 'admin' WHEN 'refund' THEN 'admin' ELSE pt.payer_type END,
        pt.payer_id=CASE WHEN pt.type IN ('customer_payment','merchant_payment') THEN pt.agent_id ELSE pt.payer_id END,
        pt.payee_type=CASE pt.type WHEN 'customer_payment' THEN 'merchant'
          WHEN 'merchant_payment' THEN 'admin' WHEN 'settlement' THEN 'merchant'
          WHEN 'withdrawal' THEN 'merchant' WHEN 'refund' THEN 'customer' ELSE pt.payee_type END,
        pt.payee_id=CASE WHEN pt.type IN ('settlement','withdrawal') THEN pt.agent_id ELSE pt.payee_id END
        WHERE pt.payer_type IS NULL OR pt.payee_type IS NULL");
    }
  }catch(Throwable $ex){}
}

/** Tab bar: [key=>label], current key. URL ?id=&tab= */
function pd_profile_tabs(array $tabs,string $cur,int $id): void {
  echo '<p class="tabs" style="display:flex;flex-wrap:wrap;gap:6px">';
  foreach($tabs as $k=>$label)
    echo '<a class="btn '.($k===$cur?'':'ghost').'" href="profile.php?id='.$id.'&tab='.e($k).'">'.e($label).'</a>';
  echo '</p>';
}
function pd_txn_tabs(string $cur): void {
  echo '<p class="tabs" style="display:flex;flex-wrap:wrap;gap:6px">';
  foreach(['merchant'=>'Merchant Transactions','customer'=>'Customer Transactions','courier'=>'Courier Transactions'] as $k=>$label)
    echo '<a class="btn '.($k===$cur?'':'ghost').'" href="transactions.php?tab='.$k.'">'.e($label).'</a>';
  echo '</p>';
}
/** Generic read table: rows + [key=>label], money keys taka(). */
function pd_simple_table(array $rows,array $cols,array $money=[],string $empty='কোনো রেকর্ড নেই।'): void {
  echo '<div class="tbl"><table><tr>';
  foreach($cols as $label) echo '<th>'.e($label).'</th>';
  echo '</tr>';
  foreach($rows as $r){
    echo '<tr>';
    foreach($cols as $k=>$label){
      $v=$r[$k]??null;
      echo '<td>'.(in_array($k,$money,true)?taka($v??0):e($v===null||$v===''?'—':$v)).'</td>';
    }
    echo '</tr>';
  }
  if(!$rows) echo '<tr><td colspan="'.count($cols).'">'.e($empty).'</td></tr>';
  echo '</table></div>';
}
function pd_rows(PDO $pdo,string $sql,array $p=[]): array {
  try{$st=$pdo->prepare($sql);$st->execute($p);return $st->fetchAll();}
  catch(Throwable $ex){return [];}
}
function pd_scalar(PDO $pdo,string $sql,array $p=[]) {
  try{$st=$pdo->prepare($sql);$st->execute($p);return $st->fetchColumn()?:0;}
  catch(Throwable $ex){return 0;}
}
