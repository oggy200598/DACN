// Explicit catalog image import; application startup never rewrites product data.
const fs = require('node:fs');
const path = require('node:path');
const { connect } = require('./postgres-connection.cjs');
require('dotenv').config({ quiet: true });

(async () => {
  if (!process.argv.includes('--apply')) throw new Error('Usage: node scripts/import-product-images.cjs --apply');
  const root = path.resolve(__dirname, '..');
  const images = JSON.parse(fs.readFileSync(path.join(root, 'public/product-images.json'), 'utf8'));
  for (const image of images) {
    if (!/^[1-9]\d*$/.test(image.id) || image.filename !== `product-${image.id}.webp` || !fs.existsSync(path.join(root, 'public/products', image.filename))) throw new Error('Invalid or missing product image');
  }
  const pool = connect();
  const transaction = await pool.connect();
  let committed = false;
  try {
    await transaction.query('BEGIN');
    const changed = [];
    for (const image of images) {
      await transaction.query('SELECT id FROM products WHERE id=$1 FOR UPDATE', [image.id]);
      const result = await transaction.query('SELECT p.name,i.id AS "imageId",i.image_url AS "imageUrl" FROM products p LEFT JOIN LATERAL (SELECT id,image_url FROM product_images WHERE product_id=p.id ORDER BY is_primary DESC,id LIMIT 1) i ON true WHERE p.id=$1', [image.id]);
      const current = result.rows[0];
      // Match the intended product and preserve any photo entered by the user.
      if (!current || current.name !== image.name || (current.imageUrl && !/^https:\/\/(?:placehold\.co|picsum\.photos)\//.test(current.imageUrl))) continue;
      const imageUrl = `/media/products/${image.filename}`;
      if (current.imageId == null) await transaction.query('INSERT INTO product_images(product_id,image_url,is_primary) VALUES($1,$2,true)', [image.id, imageUrl]);
      else await transaction.query('UPDATE product_images SET image_url=$1,is_primary=true WHERE id=$2', [imageUrl, current.imageId]);
      await transaction.query('UPDATE products SET updated_at=CURRENT_TIMESTAMP WHERE id=$1', [image.id]);
      await transaction.query("INSERT INTO audit_logs(action,entity_type,entity_id,old_data,new_data) VALUES('PRODUCT_IMAGES_IMPORTED','PRODUCT',$1,$2,$3)", [image.id, JSON.stringify({ imageUrl: current.imageUrl ?? null }), JSON.stringify({ imageUrl, source: image.source.page ?? image.source.url, match: image.match })]);
      changed.push(image.id);
    }
    await transaction.query('COMMIT'); committed = true;
    console.log(JSON.stringify({ updated: changed.length, unchanged: images.length - changed.length }));
  } finally {
    if (!committed) await transaction.query('ROLLBACK').catch(() => {});
    transaction.release(); await pool.end();
  }
})().catch(error => { console.error(error.message); process.exitCode = 1; });
