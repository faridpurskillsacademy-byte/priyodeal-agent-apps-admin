<?php
require_once __DIR__ . '/includes/auth.php';
if (admin()) { header('Location: index.php'); exit; }
$err='';
if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check();
  try {
    $st=db()->prepare("SELECT * FROM admins WHERE email=? AND status='active' LIMIT 1");
    $st->execute([trim($_POST['email']??'')]); $u=$st->fetch();
    if ($u && password_verify($_POST['password']??'', $u['password_hash'])) {
      session_regenerate_id(true);
      $_SESSION['admin']=['id'=>(int)$u['id'],'name'=>$u['name'],'email'=>$u['email'],'role'=>$u['role']];
      log_activity('admin',(int)$u['id'],'login'); header('Location: index.php'); exit;
    } $err='ইমেইল বা পাসওয়ার্ড ভুল।';
  } catch (Throwable $ex) { $err='MySQL setup baki / database connect hoyni. config.php check korun.'; }
}
?><!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Login | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css"></head><body>
<div class="login"><form class="card" method="post"><?=csrf_field()?>
<img class="logo" src="assets/logo.jpg" alt="PriyoDeal">
<h1 style="text-align:center;color:#0047AB">PriyoDeal Admin</h1>
<p class="muted" style="text-align:center">সব ডেটা MySQL থেকে আসবে — ব্রাউজারে কোনো ডেটা থাকবে না।</p>
<?php if($err):?><p class="err"><?=e($err)?></p><?php endif;?>
<label>ইমেইল<input type="email" name="email" required autocomplete="username"></label>
<label>পাসওয়ার্ড<input type="password" name="password" required autocomplete="current-password"></label>
<button class="btn" style="width:100%">লগইন করুন</button>
<p class="muted" style="text-align:center">প্রথমবার? <a href="install.php">Install / Admin তৈরি</a></p>
</form></div></body></html>
