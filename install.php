<?php
// Fresh install: runs schema.sql (all tables incl. parties/accounts/returns/
// invoice settings). Existing live DBs do NOT need this file re-run —
// api/index.php ensure_migrations() adds new tables/columns idempotently.
require_once __DIR__.'/includes/auth.php';
$lock=__DIR__.'/install.lock'; $msg=''; $err='';
try {
  $count=(int)db()->query("SELECT COUNT(*) FROM admins")->fetchColumn();
} catch (Throwable $ex) { $count=-1; $err='MySQL connect hoyni ba table nai. Age config.php boshan, tarpor schema.sql import korun (ba niche Install chaple schema auto-run hobe jodi config thik thake).'; }
if (is_file($lock) || $count>0) { $err='Install already complete / locked. Admin already ache. Security-r jonno install.php delete kore din.'; }
if ($_SERVER['REQUEST_METHOD']==='POST' && !$err) {
  csrf_check();
  try {
    $sql=file_get_contents(__DIR__.'/schema.sql');
    foreach (array_filter(array_map('trim', explode(';', $sql))) as $q) db()->exec($q);
    $name=trim($_POST['name']??''); $email=trim($_POST['email']??''); $pass=$_POST['password']??'';
    if (!$name || !filter_var($email,FILTER_VALIDATE_EMAIL) || strlen($pass)<8) throw new Exception('Name, valid email, kompokkhe 8 character password din.');
    db()->prepare("INSERT INTO admins(name,email,password_hash,role) VALUES(?,?,?,'super_admin')")
      ->execute([$name,$email,password_hash($pass,PASSWORD_DEFAULT)]);
    file_put_contents($lock, date('c'));
    $msg='Admin toiri hoise. Ekhon login korun, ar install.php file delete kore din.';
  } catch (Throwable $ex) { $err=$ex->getMessage(); }
}
?><!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Install | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css"></head><body>
<div class="login"><form class="card" method="post"><?=csrf_field()?>
<img class="logo" src="assets/logo.jpg" alt="PriyoDeal"><h1 style="color:#0047AB;text-align:center">PriyoDeal Install</h1>
<p class="muted">একবারই চলবে। MySQL table তৈরি + প্রথম Admin তৈরি হবে। কোনো default password নেই।</p>
<?php if($msg):?><p class="ok"><?=e($msg)?> <a href="login.php">Login</a></p><?php endif;?>
<?php if($err):?><p class="err"><?=e($err)?></p><?php endif;?>
<label>আপনার নাম<input name="name" value="Md. Rabby Islam" required></label>
<label>Admin ইমেইল<input type="email" name="email" required></label>
<label>Admin পাসওয়ার্ড (নিজে ঠিক করুন)<input type="password" name="password" required minlength="8" autocomplete="new-password"></label>
<button class="btn" style="width:100%">Install করুন</button></form></div></body></html>
