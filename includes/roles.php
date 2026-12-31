<?php
declare(strict_types=1);
// PriyoDeal canonical roles (27 Dec 2026):
//  user     = Personal account, app user, PD-###
//  merchant = Business account, app user, PDM-###
//  doctor   = Doctor account, app user, PDD-### (specialty in shop_name)
//  tour     = Tour & Travels account, app user, PDT-###
//  house_rent = House rent / To-let account, app user, PDH-###
//  admin    = Web admin only (admins table), all permission
//  supplier = Per-merchant record (parties type=supplier), no app login,
//             merchant purchase/stock/due hisab-er jonno
function pd_role_of(array $a): string {
  $t = $a['account_type'] ?? '';
  return in_array($t, ['doctor','tour','house_rent'], true) ? $t
    : ($t === 'personal' ? 'user' : 'merchant');
}
function pd_role_label(string $role): string {
  return ['user'=>'User (Personal)','merchant'=>'Merchant (Business)',
          'doctor'=>'Doctor','tour'=>'Tour & Travels','house_rent'=>'House Rent / To-let',
          'admin'=>'Admin (Web)','supplier'=>'Supplier'][$role] ?? $role;
}
function pd_role_matrix(): array {
  return [
    ['Admin','Web admin panel','All permission — user/merchant/supplier/product/order/report/settings'],
    ['Merchant','App (Business, PDM-)','Own shop: product, purchase, supplier, stock, order, cashbook, staff'],
    ['Doctor','App (Doctor, PDD-)','Chamber, serial queue, patient management — admin approve kore'],
    ['Tour','App (Tour, PDT-)','Tour packages, seat booking — business dashboard theke alada'],
    ['House Rent','App (House Rent, PDH-)','To-let listings, visit requests — business dashboard theke alada'],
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
    $pdo->exec("UPDATE agents SET role='tour' WHERE account_type='tour' AND (role IS NULL OR role<>'tour')");
    $pdo->exec("UPDATE agents SET role='house_rent' WHERE account_type='house_rent' AND (role IS NULL OR role<>'house_rent')");
  } catch (Throwable $ex) {}
}
