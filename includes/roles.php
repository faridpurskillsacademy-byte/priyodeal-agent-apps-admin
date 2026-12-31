<?php
declare(strict_types=1);
// PriyoDeal canonical roles (27 Dec 2026):
//  user     = Personal account, app user, PD-###
//  merchant = Business account, app user, PDM-###
//  doctor   = Doctor account, app user, PDD-### (specialty in shop_name)
//  admin    = Web admin only (admins table), all permission
//  supplier = Per-merchant record (parties type=supplier), no app login,
//             merchant purchase/stock/due hisab-er jonno
function pd_role_of(array $a): string {
  $t = $a['account_type'] ?? '';
  return $t === 'personal' ? 'user' : ($t === 'doctor' ? 'doctor' : 'merchant');
}
function pd_role_label(string $role): string {
  return ['user'=>'User (Personal)','merchant'=>'Merchant (Business)',
          'doctor'=>'Doctor','admin'=>'Admin (Web)','supplier'=>'Supplier'][$role] ?? $role;
}
function pd_role_matrix(): array {
  return [
    ['Admin','Web admin panel','All permission — user/merchant/supplier/product/order/report/settings'],
    ['Merchant','App (Business, PDM-)','Own shop: product, purchase, supplier, stock, order, cashbook, staff'],
    ['Doctor','App (Doctor, PDD-)','Chamber, serial queue, patient management — admin approve kore'],
    ['User','App (Personal, PD-)','Personal account hisab, order/booking, profile'],
    ['Supplier','No app login','Merchant-er record only: purchase source, due/payable hisab'],
  ];
}
function pd_ensure_role(PDO $pdo): void {
  try {
    if (!pd_table_exists($pdo,'agents')) return;
    if (!pd_has_col($pdo,'agents','role'))
      $pdo->exec("ALTER TABLE agents ADD COLUMN role VARCHAR(20) NULL");
    $pdo->exec("UPDATE agents SET role='user' WHERE account_type='personal' AND (role IS NULL OR role<>'user')");
    $pdo->exec("UPDATE agents SET role='merchant' WHERE account_type='business' AND (role IS NULL OR role<>'merchant')");
    $pdo->exec("UPDATE agents SET role='doctor' WHERE account_type='doctor' AND (role IS NULL OR role<>'doctor')");
  } catch (Throwable $ex) {}
}
