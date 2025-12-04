import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { pool } from './db.js';
import multer from 'multer';
import fs from 'fs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

dotenv.config({ path: path.resolve(__dirname, '.env') });
const app = express();
const port = process.env.PORT || 3000;

// Log env vars for debugging
console.log('DB Config:', {
  host: process.env.PGHOST,
  port: process.env.PGPORT,
  database: process.env.PGDATABASE,
  user: process.env.PGUSER,
});

app.use(cors());
app.use(express.json());

// Ensure uploads directory exists and serve it statically
const uploadsDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadsDir)) fs.mkdirSync(uploadsDir, { recursive: true });
app.use('/uploads', express.static(uploadsDir));

// Multer setup
const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    cb(null, uploadsDir);
  },
  filename: function (req, file, cb) {
    const safe = Date.now() + '-' + file.originalname.replace(/[^a-zA-Z0-9_.-]/g, '_');
    cb(null, safe);
  }
});
const upload = multer({ storage });

// Simple logging
app.use((req, res, next) => {
  console.log(req.method, req.url, req.body);
  next();
});

// Auth: login with bcrypt + JWT
const JWT_SECRET = process.env.JWT_SECRET || 'replace-this-secret';

app.post('/api/login', async (req, res) => {
  const { username, password } = req.body;
  try {
    const result = await pool.query('SELECT id, username, password, role FROM users WHERE username = $1', [username]);
    if (result.rows.length === 0) return res.status(401).json({ message: 'Invalid credentials' });
    const user = result.rows[0];
    const match = await bcrypt.compare(password, user.password);
    if (!match) return res.status(401).json({ message: 'Invalid credentials' });
    const token = jwt.sign({ id: user.id, username: user.username, role: user.role }, JWT_SECRET, { expiresIn: '8h' });
    res.json({ token, user: { id: user.id, username: user.username, role: user.role } });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Auth middleware
function authenticate(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader) return res.status(401).json({ message: 'Missing Authorization header' });
  const parts = authHeader.split(' ');
  if (parts.length !== 2 || parts[0] !== 'Bearer') return res.status(401).json({ message: 'Invalid Authorization header' });
  const token = parts[1];
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    req.user = payload;
    next();
  } catch (err) {
    console.error('JWT verify error:', err.message);
    return res.status(401).json({ message: 'Invalid token' });
  }
}

function authorize(allowedRoles = []) {
  return (req, res, next) => {
    const role = req.user?.role;
    if (!role) return res.status(403).json({ message: 'Forbidden: no role' });
    if (allowedRoles.length === 0 || allowedRoles.includes(role)) return next();
    return res.status(403).json({ message: `Forbidden: requires one of ${allowedRoles.join(', ')}` });
  };
}

// Products CRUD
app.get('/api/products', async (req, res) => {
  try {
    const result = await pool.query('SELECT * FROM products ORDER BY id DESC');
    res.json(result.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

app.post('/api/products', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const { name, sku, price, stock } = req.body;
    if (!name || price === undefined || stock === undefined) {
      return res.status(400).json({ message: 'Missing required fields' });
    }

    // If client didn't provide SKU, auto-generate one based on current count
    let skuToUse = sku;
    if (!skuToUse || skuToUse.toString().trim() === '') {
      const cntRes = await pool.query('SELECT COUNT(*) as cnt FROM products');
      const cnt = Number(cntRes.rows[0].cnt) || 0;
      const next = cnt + 1;
      // format with leading zero if less than 10 (e.g., 04)
      skuToUse = String(next).padStart(2, '0');
    }

    const result = await pool.query(
      'INSERT INTO products (name, sku, price, stock) VALUES ($1, $2, $3, $4) RETURNING *',
      [name, skuToUse, price, stock]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Upload product image (owner only)
app.post('/api/products/:id/image', authenticate, authorize(['owner']), upload.single('image'), async (req, res) => {
  try {
    const id = Number(req.params.id);
    if (!req.file) return res.status(400).json({ message: 'No file uploaded' });
    const urlPath = `/uploads/${req.file.filename}`;
    const result = await pool.query('UPDATE products SET image_url=$1 WHERE id=$2 RETURNING *', [urlPath, id]);
    if (result.rows.length === 0) return res.status(404).json({ message: 'Product not found' });
    res.json(result.rows[0]);
  } catch (err) {
    console.error('Error uploading product image:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

app.put('/api/products/:id', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const id = Number(req.params.id);
    const { name, sku, price, stock } = req.body;
    const result = await pool.query(
      'UPDATE products SET name=$1, sku=$2, price=$3, stock=$4 WHERE id=$5 RETURNING *',
      [name, sku, price, stock, id]
    );
    if (result.rows.length === 0) return res.status(404).json({ message: 'Product not found' });
    res.json(result.rows[0]);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

app.delete('/api/products/:id', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const id = Number(req.params.id);
    await pool.query('DELETE FROM products WHERE id=$1', [id]);
    res.status(204).send();
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Staff CRUD
app.get('/api/staff', async (req, res) => {
  try {
    // Return staff rows with linked username when available
    const result = await pool.query(
      `SELECT s.*, u.id AS user_id, u.username
       FROM staff s
       LEFT JOIN users u ON s.user_id = u.id
       ORDER BY s.id DESC`
    );
    res.json(result.rows.map(r => ({
      id: r.id,
      name: r.name,
      role: r.role,
      phone: r.phone,
      user_id: r.user_id,
      username: r.username
    })));
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

app.post('/api/staff', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const { name, role, phone, username, password } = req.body;
    if (!name || !role || !phone) {
      return res.status(400).json({ message: 'Missing required fields' });
    }

    // Use transaction: create staff, and optionally create a user account
    await pool.query('BEGIN');
    const staffRes = await pool.query(
      'INSERT INTO staff (name, role, phone) VALUES ($1, $2, $3) RETURNING *',
      [name, role, phone]
    );

    let createdUser = null;
    if (username && password) {
      // ensure username not taken
      const exists = await pool.query('SELECT id FROM users WHERE username = $1', [username]);
      if (exists.rows.length > 0) {
        await pool.query('ROLLBACK');
        return res.status(400).json({ message: 'Username already exists' });
      }
      const hash = await bcrypt.hash(password, 10);
      const userRes = await pool.query(
        'INSERT INTO users (username, password, role) VALUES ($1, $2, $3) RETURNING id, username, role',
        [username, hash, role === 'owner' ? 'owner' : 'cashier']
      );
      createdUser = userRes.rows[0];
      // link staff to created user
      await pool.query('UPDATE staff SET user_id = $1 WHERE id = $2', [createdUser.id, staffRes.rows[0].id]);
    }

    await pool.query('COMMIT');
    const staff = staffRes.rows[0];
    res.status(201).json({ staff, user: createdUser });
  } catch (err) {
    console.error('Error creating staff:', err);
    try { await pool.query('ROLLBACK'); } catch (_) {}
    res.status(500).json({ message: 'Server error' });
  }
});

app.put('/api/staff/:id', authenticate, async (req, res) => {
  try {
    const id = Number(req.params.id);
    const { name, role, phone, username, password } = req.body;

    // fetch existing staff
    const staffQ = await pool.query('SELECT * FROM staff WHERE id = $1', [id]);
    if (staffQ.rows.length === 0) return res.status(404).json({ message: 'Staff not found' });
    const existing = staffQ.rows[0];

    // Authorization: owners can update anyone; other users can only update their own staff record
    const requester = req.user || {};
    const isOwner = requester.role === 'owner';
    if (!isOwner) {
      // allow if linked user_id matches requester's id
      if (!existing.user_id || existing.user_id !== requester.id) {
        return res.status(403).json({ message: 'Forbidden' });
      }
    }

    if (!isOwner) {
      // Non-owners may only update personal fields (name, phone). Ignore role/username/password.
      const result = await pool.query(
        'UPDATE staff SET name=$1, phone=$2 WHERE id=$3 RETURNING *',
        [name || existing.name, phone || existing.phone, id]
      );
      return res.json({ staff: result.rows[0], user: null });
    }

    // Owner flow: allow full update and optional user upsert
    await pool.query('BEGIN');
    const result = await pool.query(
      'UPDATE staff SET name=$1, role=$2, phone=$3 WHERE id=$4 RETURNING *',
      [name || existing.name, role || existing.role, phone || existing.phone, id]
    );

    // If username/password provided, upsert into users table and link to staff
    let userRes = null;
    if (username) {
      const users = await pool.query('SELECT id FROM users WHERE username = $1', [username]);
      if (users.rows.length === 0) {
        if (!password) {
          await pool.query('ROLLBACK');
          return res.status(400).json({ message: 'Password required for new user' });
        }
        const hash = await bcrypt.hash(password, 10);
        const r = await pool.query(
          'INSERT INTO users (username, password, role) VALUES ($1, $2, $3) RETURNING id, username, role',
          [username, hash, role === 'owner' ? 'owner' : 'cashier']
        );
        userRes = r.rows[0];
        await pool.query('UPDATE staff SET user_id = $1 WHERE id = $2', [userRes.id, id]);
      } else {
        if (password) {
          const hash = await bcrypt.hash(password, 10);
          const r = await pool.query('UPDATE users SET password=$1, role=$2 WHERE username=$3 RETURNING id, username, role', [hash, role === 'owner' ? 'owner' : 'cashier', username]);
          userRes = r.rows[0];
        } else {
          const r = await pool.query('UPDATE users SET role=$1 WHERE username=$2 RETURNING id, username, role', [role === 'owner' ? 'owner' : 'cashier', username]);
          userRes = r.rows[0];
        }
        await pool.query('UPDATE staff SET user_id = $1 WHERE id = $2', [userRes.id, id]);
      }
    }

    await pool.query('COMMIT');
    res.json({ staff: result.rows[0], user: userRes });
  } catch (err) {
    console.error('Error updating staff:', err);
    try { await pool.query('ROLLBACK'); } catch (_) {}
    res.status(500).json({ message: 'Server error' });
  }
});

app.delete('/api/staff/:id', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const id = Number(req.params.id);
    await pool.query('DELETE FROM staff WHERE id=$1', [id]);
    res.status(204).send();
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Sales
app.get('/api/sales', async (req, res) => {
  try {
    const result = await pool.query('SELECT * FROM sales ORDER BY created_at DESC');
    res.json(result.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

app.post('/api/sales', authenticate, authorize(['owner', 'cashier']), async (req, res) => {
  try {
    const { product_id, quantity, total, created_at } = req.body;
    const staffId = req.user.id; // Get staff ID from JWT token
    
    // check stock
    const prod = await pool.query('SELECT stock FROM products WHERE id = $1', [product_id]);
    if (prod.rows.length === 0) return res.status(400).json({ message: 'Product not found' });
    const stock = prod.rows[0].stock;
    if (stock < quantity) return res.status(400).json({ message: 'Insufficient stock' });

    const result = await pool.query(
      'INSERT INTO sales (product_id, quantity, total, status, payment_status, created_at, staff_id) VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *',
      [product_id, quantity, total, 'active', 'pending', created_at || new Date(), staffId]
    );
    // reduce stock
    await pool.query(
      'UPDATE products SET stock = stock - $1 WHERE id = $2',
      [quantity, product_id]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Edit sale (only owner can edit) - mark old as 'replaced' and create new
app.put('/api/sales/:id', authenticate, authorize(['owner', 'cashier']), async (req, res) => {
  try {
    const saleId = Number(req.params.id);
    const { product_id, quantity, total } = req.body;

    // Check old sale exists and is active
    const oldSale = await pool.query('SELECT * FROM sales WHERE id = $1', [saleId]);
    if (oldSale.rows.length === 0) return res.status(404).json({ message: 'Sale not found' });
    if (oldSale.rows[0].status !== 'active') {
      return res.status(400).json({ message: 'Can only edit active sales' });
    }

    const oldSaleData = oldSale.rows[0];

    // Check new product stock (need to account for old quantity restored)
    const prod = await pool.query('SELECT stock FROM products WHERE id = $1', [product_id]);
    if (prod.rows.length === 0) return res.status(400).json({ message: 'Product not found' });
    
    const currentStock = prod.rows[0].stock;
    const availableStock = currentStock + oldSaleData.quantity; // restore old quantity
    
    if (availableStock < quantity) {
      return res.status(400).json({ 
        message: `Insufficient stock. Available: ${availableStock}` 
      });
    }

    // Create new sale with status 'active'
    const newSale = await pool.query(
      'INSERT INTO sales (product_id, quantity, total, status, created_at) VALUES ($1, $2, $3, $4, NOW()) RETURNING *',
      [product_id, quantity, total, 'active']
    );

    // Mark old sale as 'replaced'
    await pool.query(
      'UPDATE sales SET status = $1, replaced_by = $2 WHERE id = $3',
      ['replaced', newSale.rows[0].id, saleId]
    );

    // Update product stock
    if (oldSaleData.product_id === product_id) {
      // Same product: adjust by difference
      const diff = quantity - oldSaleData.quantity;
      await pool.query(
        'UPDATE products SET stock = stock - $1 WHERE id = $2',
        [diff, product_id]
      );
    } else {
      // Different product: restore old quantity, deduct new quantity
      await pool.query(
        'UPDATE products SET stock = stock + $1 WHERE id = $2',
        [oldSaleData.quantity, oldSaleData.product_id]
      );
      await pool.query(
        'UPDATE products SET stock = stock - $1 WHERE id = $2',
        [quantity, product_id]
      );
    }

    res.json(newSale.rows[0]);
  } catch (err) {
    console.error('Error updating sale:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Delete sale (only owner can delete) - mark as 'replaced'
app.delete('/api/sales/:id', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const saleId = Number(req.params.id);

    // Check sale exists and is active
    const sale = await pool.query('SELECT * FROM sales WHERE id = $1', [saleId]);
    if (sale.rows.length === 0) return res.status(404).json({ message: 'Sale not found' });
    if (sale.rows[0].status !== 'active') {
      return res.status(400).json({ message: 'Can only delete active sales' });
    }

    const saleData = sale.rows[0];

    // Mark as 'replaced' instead of deleting
    await pool.query(
      'UPDATE sales SET status = $1 WHERE id = $2',
      ['replaced', saleId]
    );

    // Restore stock
    await pool.query(
      'UPDATE products SET stock = stock + $1 WHERE id = $2',
      [saleData.quantity, saleData.product_id]
    );

    res.status(204).send();
  } catch (err) {
    console.error('Error deleting sale:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Pay for invoice
app.post('/api/sales/:id/pay', authenticate, authorize(['owner', 'cashier']), async (req, res) => {
  try {
    const saleId = Number(req.params.id);
    const staffId = req.user.id; // Get staff ID from JWT token

    // Check sale exists and is active
    const sale = await pool.query('SELECT * FROM sales WHERE id = $1', [saleId]);
    if (sale.rows.length === 0) return res.status(404).json({ message: 'Sale not found' });
    if (sale.rows[0].status !== 'active') {
      return res.status(400).json({ message: 'Can only pay for active sales' });
    }

    // Update sale to mark as paid
    const result = await pool.query(
      'UPDATE sales SET payment_status = $1, paid_at = NOW(), staff_id = $2 WHERE id = $3 RETURNING *',
      ['paid', staffId, saleId]
    );

    res.json(result.rows[0]);
  } catch (err) {
    console.error('Error paying for sale:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

// Dev helper: create or update a user (only available in non-production)
app.post('/api/dev/create-user', async (req, res) => {
  if (process.env.NODE_ENV === 'production') return res.status(404).send();
  const { username, password, role = 'cashier' } = req.body;
  if (!username || !password) return res.status(400).json({ message: 'Missing username or password' });
  try {
    const hash = await bcrypt.hash(password, 10);
    const result = await pool.query(
      `INSERT INTO users (username, password, role) VALUES ($1, $2, $3)
       ON CONFLICT (username) DO UPDATE SET password = EXCLUDED.password, role = EXCLUDED.role
       RETURNING id, username, role`,
      [username, hash, role]
    );
    res.json({ user: result.rows[0] });
  } catch (err) {
    console.error('Error creating user:', err);
    res.status(500).json({ message: 'Server error' });
  }
});


app.listen(port, () => {
  console.log(`API server listening on port ${port}`);
});

// Reports (admin only)
app.get('/api/reports/daily-revenue', authenticate, authorize(['owner']), async (req, res) => {
  try {
    // return last 14 days revenue
    const result = await pool.query(
      `SELECT date_trunc('day', created_at) AS day, SUM(total) AS revenue, COUNT(*) AS orders
       FROM sales
       WHERE status = 'active'
       GROUP BY day
       ORDER BY day DESC
       LIMIT 30`
    );
    res.json(result.rows.map(r => ({ day: r.day, revenue: Number(r.revenue || 0), orders: Number(r.orders || 0) })));
  } catch (err) {
    console.error('Error fetching daily revenue:', err);
    res.status(500).json({ message: 'Server error' });
  }
});

app.get('/api/reports/top-products', authenticate, authorize(['owner']), async (req, res) => {
  try {
    const limit = Number(req.query.limit) || 10;
    const result = await pool.query(
      `SELECT p.id as product_id, p.name, SUM(s.quantity) AS total_qty, SUM(s.total) AS total_revenue
       FROM sales s
       JOIN products p ON s.product_id = p.id
       WHERE s.status = 'active'
       GROUP BY p.id, p.name
       ORDER BY total_qty DESC
       LIMIT $1`,
      [limit]
    );
    res.json(result.rows.map(r => ({ product_id: r.product_id, name: r.name, total_qty: Number(r.total_qty || 0), total_revenue: Number(r.total_revenue || 0) })));
  } catch (err) {
    console.error('Error fetching top products:', err);
    res.status(500).json({ message: 'Server error' });
  }
});
