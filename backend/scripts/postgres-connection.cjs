const { Pool } = require('pg');
require('dotenv').config({ quiet: true });

function connect() {
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString || !/^postgres(?:ql)?:\/\//.test(connectionString))
    throw new Error('Configure DATABASE_URL with a PostgreSQL connection string.');
  return new Pool({ connectionString, connectionTimeoutMillis: 10000 });
}
module.exports = { connect };
