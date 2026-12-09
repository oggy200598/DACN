// Explicit operator command; bootstrap never creates or changes credentials.
const { connect } = require('./postgres-connection.cjs');
const bcrypt = require('bcryptjs');
const readline = require('node:readline');
require('dotenv').config({ quiet: true });

function hiddenPassword() {
  if (!process.stdin.isTTY) throw new Error('Use an interactive terminal or provide NEW_PASSWORD');
  process.stdout.write('New password (hidden): ');
  readline.emitKeypressEvents(process.stdin);
  process.stdin.setRawMode(true);
  process.stdin.resume();
  return new Promise((resolve, reject) => {
    let password = '';
    const finish = () => { process.stdin.removeListener('keypress', onKey); process.stdin.setRawMode(false); process.stdin.pause(); process.stdout.write('\n'); };
    const onKey = (text, key) => {
      if (key?.ctrl && key.name === 'c') { finish(); reject(new Error('Cancelled')); }
      else if (key?.name === 'return') { finish(); resolve(password); }
      else if (key?.name === 'backspace') password = password.slice(0, -1);
      else if (text && !/[\x00-\x1f\x7f]/.test(text)) password += text;
    };
    process.stdin.on('keypress', onKey);
  });
}

(async () => {
  const email = process.argv[2]?.trim().toLowerCase();
  if (!email || !email.includes('@')) throw new Error('Usage: npm run user:password -- user@example.com');
  const password = process.env.NEW_PASSWORD || await hiddenPassword();
  if (password.length < 12 || Buffer.byteLength(password, 'utf8') > 72) throw new Error('Use at least 12 characters and at most 72 UTF-8 bytes');
  const pool = connect();
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await client.query('UPDATE users SET password_hash=$1,auth_version=auth_version+1,updated_at=CURRENT_TIMESTAMP WHERE lower(email)=$2 RETURNING id', [await bcrypt.hash(password, 12), email]);
    if (result.rowCount !== 1) throw new Error('Account not found');
    const id = result.rows[0].id;
    await client.query("UPDATE password_reset_tokens SET used_at=CURRENT_TIMESTAMP,mail_payload=NULL,mail_state='CANCELLED' WHERE user_id=$1 AND used_at IS NULL", [id]);
    await client.query("INSERT INTO audit_logs(user_id,action,entity_type,new_data) VALUES($1,'OPERATOR_PASSWORD_RESET','USER',$2)", [id, JSON.stringify({ sessionsRevoked:true,source:'local_cli' })]);
    await client.query('COMMIT');
    console.log('Password updated. Existing sessions and recovery links were revoked; roles/status preserved.');
  } catch(error) { await client.query('ROLLBACK'); throw error; }
  finally { client.release(); await pool.end(); }
})().catch(error => { console.error(error.message); process.exitCode = 1; });
