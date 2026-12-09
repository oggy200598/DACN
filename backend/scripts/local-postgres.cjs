// Manage only the isolated local cluster created for this project on Windows.
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const action = process.argv[2] || 'status';
if (process.platform !== 'win32' || !['start', 'stop', 'status'].includes(action))
  throw new Error('Usage on Windows: node scripts/local-postgres.cjs start|stop|status');
const data = path.join(process.env.LOCALAPPDATA, 'RiskMind', 'PostgreSQL17');
if (!fs.existsSync(path.join(data, 'PG_VERSION')))
  throw new Error('Local project cluster is not installed. Use your PostgreSQL server and configure DATABASE_URL.');
const executable = path.join(process.env.PGBIN || 'C:/Program Files/PostgreSQL/17/bin', 'pg_ctl.exe');
const args = ['-D', data];
// Keep the live log outside PGDATA: Windows recovery must be able to fsync
// every file in PGDATA without conflicting with an open log handle.
if (action === 'start') args.push('-l', path.join(path.dirname(data), 'postgresql17.log'), '-o', '-h 127.0.0.1 -p 55432 -c timezone=UTC');
args.push(action);
// Do not leave a captured pipe inherited by the background PostgreSQL process.
const result = spawnSync(executable, args, { windowsHide: true, stdio: 'ignore' });
if (result.error) throw result.error;
if (result.status !== 0 && action !== 'start') {
  console.error('The project PostgreSQL cluster is not running.'); process.exitCode = result.status;
} else if (result.status !== 0) {
  const status = spawnSync(executable, ['-D', data, 'status'], { windowsHide: true, stdio: 'ignore' });
  if (status.status !== 0) { console.error('Could not start PostgreSQL. See %LOCALAPPDATA%/RiskMind/postgresql17.log.'); process.exitCode = 1; }
  else console.log('Project PostgreSQL is already running on port 55432.');
} else console.log(`Project PostgreSQL ${action}: completed (port 55432).`);
