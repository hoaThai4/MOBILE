import { pool } from './db.js';
import bcrypt from 'bcrypt';

async function setPassword(username, plain) {
  try {
    const hash = await bcrypt.hash(plain, 10);
    const res = await pool.query('UPDATE users SET password = $1 WHERE username = $2 RETURNING id, username', [hash, username]);
    if (res.rows.length === 0) {
      console.error('User not found:', username);
      process.exit(2);
    }
    console.log('Password updated for', res.rows[0].username);
    await pool.end();
    process.exit(0);
  } catch (err) {
    console.error('Error setting password:', err.message);
    process.exit(1);
  }
}

const args = process.argv.slice(2);
if (args.length < 2) {
  console.log('Usage: node set-password.js <username> <newpassword>');
  process.exit(1);
}

setPassword(args[0], args[1]);
