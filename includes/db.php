<?php
declare(strict_types=1);
function cfg(): array {
  $f = dirname(__DIR__) . '/config.php';
  if (!is_file($f)) { http_response_code(503); exit('Setup incomplete: copy config.sample.php to config.php on server and fill MySQL details.'); }
  return require $f;
}
function db(): PDO {
  static $pdo = null;
  if ($pdo) return $pdo;
  $c = cfg(); date_default_timezone_set($c['timezone'] ?? 'Asia/Dhaka');
  $dsn = "mysql:host={$c['db_host']};dbname={$c['db_name']};charset=" . ($c['db_charset'] ?? 'utf8mb4');
  $pdo = new PDO($dsn, $c['db_user'], $c['db_pass'], [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    PDO::ATTR_EMULATE_PREPARES => false,
  ]);
  return $pdo;
}
function e($v): string { return htmlspecialchars((string)($v ?? ''), ENT_QUOTES, 'UTF-8'); }
function taka($v): string { return '৳' . number_format((float)$v, 2); }
function log_activity(string $type, ?int $id, string $action, string $details=''): void {
  try { db()->prepare("INSERT INTO activity_log(actor_type,actor_id,action,details,ip) VALUES(?,?,?,?,?)")
    ->execute([$type,$id,$action,$details,$_SERVER['REMOTE_ADDR'] ?? null]); } catch (Throwable $ex) {}
}
