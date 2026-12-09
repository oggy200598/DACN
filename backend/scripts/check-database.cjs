const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { connect } = require('./postgres-connection.cjs');

async function probe() {
  const pool = connect();
  try { await pool.query('SELECT 1'); }
  finally { await pool.end(); }
}

async function check() {
  try { await probe(); }
  catch (error) {
    const url = new URL(process.env.DATABASE_URL);
    const localCluster = process.platform === 'win32'
      && ['127.0.0.1', 'localhost'].includes(url.hostname)
      && url.port === '55432'
      && url.pathname === '/ecommerce_risk_postgres'
      && fs.existsSync(path.join(process.env.LOCALAPPDATA || '', 'RiskMind', 'PostgreSQL17', 'PG_VERSION'));
    if (!localCluster || error.code !== 'ECONNREFUSED') throw error;
    console.log('Đang bật PostgreSQL local của dự án...');
    const result = spawnSync(process.execPath, [path.join(__dirname, 'local-postgres.cjs'), 'start'], {
      windowsHide: true, stdio: 'inherit',
    });
    if (result.error || result.status !== 0) throw new Error('LOCAL_DATABASE_START_FAILED');
    await probe();
  }
  console.log('Kết nối PostgreSQL thành công.');
}

check().catch(error => {
  // Never print a connection URL, password or raw driver configuration.
  console.error(`Không kết nối được PostgreSQL (${error.code || 'DATABASE_UNAVAILABLE'}). Kiểm tra máy chủ và DATABASE_URL trong backend/.env.`);
  process.exitCode = 1;
});
