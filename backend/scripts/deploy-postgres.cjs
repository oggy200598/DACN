const path = require('node:path');
const fs = require('node:fs');
const { spawnSync } = require('node:child_process');
const { connect } = require('./postgres-connection.cjs');

async function deploy() {
  const backend = path.resolve(__dirname, '..');
  const result = spawnSync(process.execPath, [path.join(backend, 'node_modules/prisma/build/index.js'), 'migrate', 'deploy'], {
    cwd: backend, env: process.env, stdio: 'inherit',
  });
  if (result.error || result.status !== 0) throw new Error('PostgreSQL migration failed.');
  const pool = connect();
  try { await pool.query(fs.readFileSync(path.join(backend, 'prisma/default-policy.sql'), 'utf8')); }
  finally { await pool.end(); }
}
module.exports = { deploy };
if (require.main === module) deploy().then(() => console.log('PostgreSQL schema is up to date.')).catch(error => {
  console.error(error.message); process.exitCode = 1;
});
