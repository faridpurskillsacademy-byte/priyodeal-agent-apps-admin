<?php
declare(strict_types=1);
// PriyoDeal business categories (ব্যবসার ধরন) — shared by API + admin panel.
// Runtime migration is idempotent: safe to run on every request.

/** All feature keys an admin can toggle per business category. */
function bc_feature_keys(): array {
  return ['pos','inventory','purchase','cashbook','staff','online_store',
          'expiry','batch','size','color','brand','shade','weight',
          'barcode','supplier','reports'];
}

/** Bangla labels for the admin feature checkboxes. */
function bc_feature_labels(): array {
  return [
    'pos'=>'POS / বিক্রি', 'inventory'=>'ইনভেন্টরি / স্টক', 'purchase'=>'ক্রয় (Purchase)',
    'cashbook'=>'ক্যাশবুক', 'staff'=>'স্টাফ', 'online_store'=>'অনলাইন স্টোর',
    'expiry'=>'মেয়াদ (Expiry)', 'batch'=>'ব্যাচ (Batch)', 'size'=>'সাইজ (Size)',
    'color'=>'রং (Color)', 'brand'=>'ব্র্যান্ড (Brand)', 'shade'=>'শেড (Shade)',
    'weight'=>'ওজন (Weight)', 'barcode'=>'বারকোড', 'supplier'=>'সাপ্লায়ার',
    'reports'=>'রিপোর্ট',
  ];
}

/** Seed rows used when business_categories is empty. */
function bc_seeds(): array {
  return [
    // name_bn, name_en, slug, icon, extra features, sort
    ['কসমেটিকস', 'Cosmetics', 'cosmetics', '💄', ['brand','shade'], 1],
    ['মুদি দোকান', 'Grocery', 'grocery', '🛒', ['weight','expiry'], 2],
    ['গার্মেন্টস', 'Garments', 'garments', '👕', ['size','color'], 3],
    ['ওষুধের দোকান', 'Pharmacy', 'pharmacy', '💊', ['expiry','batch'], 4],
    ['সাধারণ/অন্যান্য', 'General', 'general', '🏪', [], 5],
  ];
}

/**
 * Create business_categories + agents.business_category_id if missing,
 * seed the 5 default categories if the table is empty, and default any
 * agent without a category to "general". Idempotent.
 */
function ensure_business_categories(PDO $pdo): void {
  $pdo->exec("CREATE TABLE IF NOT EXISTS business_categories(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name_bn VARCHAR(120) NOT NULL, name_en VARCHAR(120) NOT NULL,
    slug VARCHAR(80) NOT NULL UNIQUE, icon VARCHAR(64) NULL,
    features TEXT NULL, `sort` INT NOT NULL DEFAULT 0,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_bc_status_sort(status, `sort`)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");

  $st = $pdo->query("SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'agents'
      AND COLUMN_NAME = 'business_category_id'");
  if (!(int)$st->fetchColumn()) {
    $pdo->exec("ALTER TABLE agents ADD COLUMN business_category_id INT UNSIGNED NULL");
  }
  $st = $pdo->query("SELECT COUNT(*) FROM information_schema.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'agents'
      AND INDEX_NAME = 'idx_agents_business_category'");
  if (!(int)$st->fetchColumn()) {
    $pdo->exec("ALTER TABLE agents ADD INDEX idx_agents_business_category (business_category_id)");
  }

  if (!(int)$pdo->query("SELECT COUNT(*) FROM business_categories")->fetchColumn()) {
    $base = ['pos','inventory','purchase','cashbook','staff','online_store',
             'barcode','supplier','reports'];
    $ins = $pdo->prepare("INSERT IGNORE INTO business_categories
      (name_bn,name_en,slug,icon,features,`sort`,status) VALUES(?,?,?,?,?,?,'active')");
    foreach (bc_seeds() as [$bn, $en, $slug, $icon, $extra, $sort]) {
      $ins->execute([$bn, $en, $slug, $icon,
                     json_encode(array_merge($base, $extra), JSON_UNESCAPED_UNICODE), $sort]);
    }
  }

  // Existing agents (and any registered before categories existed) -> general.
  $pdo->exec("UPDATE agents SET business_category_id =
      (SELECT id FROM business_categories WHERE slug = 'general')
    WHERE business_category_id IS NULL");
}

/** Decode a features JSON/TEXT value into a clean list of known keys. */
function bc_decode_features($raw): array {
  $v = is_array($raw) ? $raw : json_decode((string)($raw ?? ''), true);
  if (!is_array($v)) return [];
  $v = array_filter($v, static fn($x) => is_string($x));
  return array_values(array_intersect($v, bc_feature_keys()));
}

/** Public shape of one business category row (API + nested in agent). */
function bc_format(array $r): array {
  return [
    'id' => (int)$r['id'],
    'name_bn' => $r['name_bn'],
    'name_en' => $r['name_en'],
    'slug' => $r['slug'],
    'icon' => $r['icon'] ?? null,
    'features' => bc_decode_features($r['features'] ?? null),
    'sort' => (int)($r['sort'] ?? 0),
    'status' => $r['status'] ?? 'active',
  ];
}

/** Id of the fallback "general" category, or null if admin removed it. */
function bc_general_id(PDO $pdo): ?int {
  $st = $pdo->prepare("SELECT id FROM business_categories WHERE slug='general' LIMIT 1");
  $st->execute(); $id = $st->fetchColumn();
  return $id === false ? null : (int)$id;
}
