<?php
declare(strict_types=1);
require_once __DIR__ . '/db.php';
if (session_status() !== PHP_SESSION_ACTIVE) {
  session_set_cookie_params(['httponly'=>true,'samesite'=>'Lax','secure'=>!empty($_SERVER['HTTPS'])]);
  session_start();
}
function csrf(): string { return $_SESSION['csrf'] ??= bin2hex(random_bytes(32)); }
function csrf_field(): string { return '<input type="hidden" name="_csrf" value="'.e(csrf()).'">'; }
function csrf_check(): void {
  if (!hash_equals($_SESSION['csrf'] ?? '', $_POST['_csrf'] ?? '')) { http_response_code(419); exit('CSRF check failed. Reload and try again.'); }
}
function admin(): ?array { return $_SESSION['admin'] ?? null; }
function require_admin(): array {
  // Web admin only: session set only by login.php from admins table.
  // App User/Merchant/Supplier have no web admin access.
  $a = admin(); if (!$a || empty($a['id'])) { header('Location: login.php'); exit; } return $a;
}
