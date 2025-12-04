import { pool } from './db.js';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import bcrypt from 'bcrypt';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

async function initDB() {
  try {
    console.log('Testing database connection...');
    const result = await pool.query('SELECT NOW()');
    console.log('✓ Connected to PostgreSQL:', result.rows[0]);

    console.log('Reading init.sql...');
    const initSql = fs.readFileSync(path.resolve(__dirname, 'init.sql'), 'utf-8');
    
    console.log('Executing init.sql...');
    await pool.query(initSql);
    console.log('✓ Database initialized successfully');
    
    // Ensure sales table has 'status' column (in case init.sql didn't run for existing DB)
    const statusColCheck = await pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name='sales' AND column_name='status'"
    );
    if (statusColCheck.rows.length === 0) {
      console.log("Adding 'status' column to sales table...");
      await pool.query("ALTER TABLE sales ADD COLUMN status VARCHAR(50) NOT NULL DEFAULT 'active'");
      await pool.query("ALTER TABLE sales ADD COLUMN replaced_by INTEGER REFERENCES sales(id) ON DELETE SET NULL");
      console.log("✓ 'status' and 'replaced_by' columns added to sales");
    }
    
    // Ensure users table has 'role' column (in case init.sql didn't run for existing DB)
    const colCheck = await pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name='users' AND column_name='role'"
    );
    if (colCheck.rows.length === 0) {
      console.log("Adding 'role' column to users table...");
      await pool.query("ALTER TABLE users ADD COLUMN role VARCHAR(50) NOT NULL DEFAULT 'cashier'");
      console.log("✓ 'role' column added");
    }
    // Ensure staff table has 'user_id' column linking to users
    const staffUserCol = await pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name='staff' AND column_name='user_id'"
    );
    if (staffUserCol.rows.length === 0) {
      console.log("Adding 'user_id' column to staff table...");
      await pool.query("ALTER TABLE staff ADD COLUMN user_id INTEGER REFERENCES users(id) ON DELETE SET NULL");
      console.log("✓ 'user_id' column added to staff");
    }
    // Ensure products table has 'image_url' column
    const prodImgCol = await pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name='products' AND column_name='image_url'"
    );
    if (prodImgCol.rows.length === 0) {
      console.log("Adding 'image_url' column to products table...");
      await pool.query("ALTER TABLE products ADD COLUMN image_url TEXT");
      console.log("✓ 'image_url' column added to products");
    }
    // Ensure sales table has payment tracking columns
    const payStatusCol = await pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name='sales' AND column_name='payment_status'"
    );
    if (payStatusCol.rows.length === 0) {
      console.log("Adding payment tracking columns to sales table...");
      await pool.query("ALTER TABLE sales ADD COLUMN payment_status VARCHAR(50) NOT NULL DEFAULT 'pending'");
      await pool.query("ALTER TABLE sales ADD COLUMN paid_at TIMESTAMP");
      await pool.query("ALTER TABLE sales ADD COLUMN staff_id INTEGER REFERENCES users(id) ON DELETE SET NULL");
      console.log("✓ Payment tracking columns added to sales");
    }
    // Ensure admin user exists with hashed password and role 'owner'
    const adminUser = await pool.query("SELECT * FROM users WHERE username = $1", ['admin']);
    if (adminUser.rows.length === 0) {
      const plain = '123456';
      const hash = await bcrypt.hash(plain, 10);
      await pool.query(
        'INSERT INTO users (username, password, role) VALUES ($1, $2, $3)',
        ['admin', hash, 'owner']
      );
      console.log('✓ Admin user created (username=admin, password=123456)');
    } else {
      // If existing admin password is not hashed, replace with bcrypt hash
      const existing = adminUser.rows[0];
      const pwd = existing.password || '';
      if (!pwd.startsWith('$2')) {
        const newHash = await bcrypt.hash('123456', 10);
        await pool.query('UPDATE users SET password = $1, role = $2 WHERE username = $3', [newHash, 'owner', 'admin']);
        console.log('✓ Admin password was plain-text and has been hashed; role set to owner');
      } else {
        // ensure role is owner
        if (existing.role !== 'owner') {
          await pool.query('UPDATE users SET role = $1 WHERE username = $2', ['owner', 'admin']);
          console.log('✓ Admin role updated to owner');
        } else {
          console.log('✓ Admin user already exists');
        }
      }
    }
    
    await pool.end();
    console.log('✓ Connection closed');
  } catch (err) {
    console.error('✗ Error:', err.message);
    process.exit(1);
  }
}

initDB();
