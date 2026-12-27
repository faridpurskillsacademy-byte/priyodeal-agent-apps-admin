<?php
// Image upload helper: replaces image-URL text fields in admin.
// Small preview beside field + remove (x) at preview top corner.
// Multiple upload helper for product gallery etc.
function pd_save_uploaded_image(array $f, string $subdir): string {
  if (($f['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_OK) throw new RuntimeException('ছবি আপলোড ব্যর্থ (error '.($f['error']??'?').')।');
  if (($f['size']??0) > 5*1024*1024) throw new RuntimeException('ছবি সর্বোচ্চ 5MB হতে পারবে।');
  $info=@getimagesize($f['tmp_name']);
  $map=[IMAGETYPE_JPEG=>'jpg',IMAGETYPE_PNG=>'png',IMAGETYPE_WEBP=>'webp',IMAGETYPE_GIF=>'gif'];
  if (!$info || !isset($map[$info[2]])) throw new RuntimeException('শুধু JPG, PNG, WEBP বা GIF ছবি দেওয়া যাবে।');
  $subdir=preg_replace('/[^a-z0-9_-]/i','',$subdir)?:'general';
  $rel='uploads/'.$subdir.'/'.date('Y/m');
  $dir=dirname(__DIR__).'/'.$rel;
  if (!is_dir($dir) && !mkdir($dir,0755,true)) throw new RuntimeException('Upload folder তৈরি করা যায়নি।');
  $name=date('YmdHis').'-'.bin2hex(random_bytes(6)).'.'.$map[$info[2]];
  if (!move_uploaded_file($f['tmp_name'],$dir.'/'.$name)) throw new RuntimeException('ছবি সেভ করা যায়নি।');
  $host=$_SERVER['HTTP_HOST']??'priyodeal.smrabby.com';
  if (!preg_match('/^[a-z0-9.-]+(:\d+)?$/i',$host)) $host='priyodeal.smrabby.com';
  return 'https://'.$host.'/'.$rel.'/'.$name;
}
function pd_delete_local_image(?string $url): void {
  if (!$url) return;
  $path=parse_url($url,PHP_URL_PATH);
  if ($path && str_contains($path,'/uploads/')) {
    $file=dirname(__DIR__).'/'.ltrim(substr($path,strpos($path,'/uploads/')),'/');
    if (is_file($file)) @unlink($file);
  }
}
function pd_handle_image_upload(string $field, string $subdir, ?string $existing=null): ?string {
  $removed = !empty($_POST[$field.'_remove']);
  if (empty($_FILES[$field]) || ($_FILES[$field]['error']??UPLOAD_ERR_NO_FILE)===UPLOAD_ERR_NO_FILE) {
    if ($removed) { pd_delete_local_image($existing); return null; }
    return $existing;
  }
  $url=pd_save_uploaded_image($_FILES[$field],$subdir);
  if ($existing && $existing!==$url) pd_delete_local_image($existing);
  return $url;
}
// Multiple: field name without [] in PHP call, form uses field[]; existing = array of urls.
// Removed existing urls come in $_POST[field_remove_existing] (array).
function pd_handle_images_upload(string $field, string $subdir, array $existing=[]): array {
  $remove = $_POST[$field.'_remove_existing'] ?? [];
  if (!is_array($remove)) $remove=[$remove];
  $keep=[];
  foreach ($existing as $u) {
    if (in_array($u,$remove,true)) pd_delete_local_image($u); else $keep[]=$u;
  }
  if (!empty($_FILES[$field]) && is_array($_FILES[$field]['name']??null)) {
    $n=count($_FILES[$field]['name']);
    for ($i=0;$i<$n;$i++) {
      if (($_FILES[$field]['error'][$i]??UPLOAD_ERR_NO_FILE)===UPLOAD_ERR_NO_FILE) continue;
      $keep[]=pd_save_uploaded_image([
        'name'=>$_FILES[$field]['name'][$i],'type'=>$_FILES[$field]['type'][$i]??'',
        'tmp_name'=>$_FILES[$field]['tmp_name'][$i],'error'=>$_FILES[$field]['error'][$i],
        'size'=>$_FILES[$field]['size'][$i]??0],$subdir);
    }
  }
  return array_values(array_unique($keep));
}
function pd_image_field(string $field, string $label, ?string $existing=null): void {
  $uid='img_'.preg_replace('/[^a-z0-9_]/i','_',$field).'_'.bin2hex(random_bytes(3));
  echo '<label>'.e($label).' (Upload)<span class="pd-img-field">'
    .'<input type="file" id="'.e($uid).'" name="'.e($field).'" accept="image/jpeg,image/png,image/webp,image/gif">'
    .'<span class="pd-img-preview"'.($existing?'':' style="display:none"').'><img src="'.e($existing??'').'" alt="">'
    .'<button type="button" class="pd-img-remove" title="ছবি সরান" aria-label="Remove image">&times;</button></span></span>'
    .'<input type="hidden" name="'.e($field).'_remove" value="0" class="pd-img-remove-flag">'
    .'<small class="muted">JPG/PNG/WEBP/GIF, সর্বোচ্চ 5MB. নতুন ছবি না দিলে আগেরটাই থাকবে, × দিলে সরবে।</small></label>';
}
function pd_images_field(string $field, string $label, array $existing=[]): void {
  echo '<label>'.e($label).' (Multiple Upload)<span class="pd-img-field">'
    .'<input type="file" name="'.e($field).'[]" multiple accept="image/jpeg,image/png,image/webp,image/gif" class="pd-multi-input" data-field="'.e($field).'">'
    .'<span class="pd-img-previews">';
  foreach ($existing as $u) {
    echo '<span class="pd-img-preview"><img src="'.e($u).'" alt="">'
      .'<button type="button" class="pd-img-remove" title="ছবি সরান" aria-label="Remove image">&times;</button>'
      .'<input type="hidden" name="'.e($field).'_remove_existing[]" value="" data-url="'.e($u).'" disabled></span>';
  }
  echo '</span></span><small class="muted">একসাথে অনেক ছবি সিলেক্ট করা যাবে। JPG/PNG/WEBP/GIF, প্রতিটি সর্বোচ্চ 5MB. × দিলে ওই ছবি সরবে।</small></label>';
}
