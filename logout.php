<?php
require_once __DIR__.'/includes/auth.php';
if(admin()) log_activity('admin',(int)admin()['id'],'logout');
$_SESSION=[]; session_destroy(); header('Location: login.php');
