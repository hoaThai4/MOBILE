# Mini Shop Manager

A Flutter application for managing small shop inventory, sales, and staff using a Node.js backend with PostgreSQL.

## Features

- **Secure Authentication**: Bcrypt password hashing and JWT tokens
- **Dashboard**: View today's revenue at a glance
- **Inventory Management**: Add, edit, delete products; track stock
- **Sales Management**: Create invoices, automatically update stock
- **Staff Management**: Manage employee records
- **Role-Based Access Control**: Owner, Cashier, Stock Manager roles

## Quick Start

### Backend

```bash
npm install
node backend/init-db.js
npm start
```

Backend runs on `http://localhost:3000/api`

### Frontend

```bash
flutter pub get
flutter run
```

### Default Login

- Username: `admin`
- Password: `123456`
- Role: `owner`

## Architecture

- **Frontend**: Flutter + Provider state management
- **Backend**: Node.js + Express + PostgreSQL
- **Security**: bcrypt hashing, JWT auth, role-based authorization

## Database

- **users**: Authentication + roles
- **products**: Inventory (name, SKU, price, stock)
- **staff**: Employee records
- **sales**: Transactions (auto-decrement stock)

## API Endpoints

Protected with JWT. Include `Authorization: Bearer <token>` header.

- `POST /api/login` - Login
- `GET /api/products` - List products
- `POST /api/products` - Create (owner, stock)
- `PUT /api/products/:id` - Update (owner, stock)
- `DELETE /api/products/:id` - Delete (owner, stock)
- `GET /api/sales` - List sales
- `POST /api/sales` - Create sale (owner, cashier)
- `GET /api/staff` - List staff
- `POST /api/staff` - Create staff (owner)
- `PUT /api/staff/:id` - Update staff (owner)
- `DELETE /api/staff/:id` - Delete staff (owner)

## Troubleshooting

**Backend won't connect**: Ensure PostgreSQL is running and `.env` is correct
**Login fails**: Run `node backend/init-db.js` to reset admin user
**App can't reach backend**: Use `10.0.2.2` for Android emulator or your PC IP for physical device
