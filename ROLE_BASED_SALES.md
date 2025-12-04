# Role-Based Sales Management & Auto-Stock Update

## Overview

Implement role-based access control for sales management:
- **Owner (Admin)**: Can create, edit, and delete sales invoices
- **Cashier (Employee)**: Can only view and create new sales invoices, CANNOT edit or delete

When a sale is edited:
- Old invoice marked as "Đã thay thế" (Replaced)
- New invoice created as "active"
- Stock restored and re-deducted accordingly
- Revenue calculated only from "active" invoices

## Database Schema Changes

### Sales Table
```sql
ALTER TABLE sales ADD COLUMN status VARCHAR(50) NOT NULL DEFAULT 'active';
ALTER TABLE sales ADD COLUMN replaced_by INTEGER REFERENCES sales(id) ON DELETE SET NULL;
```

Values:
- `'active'`: Current, valid invoice
- `'replaced'`: Old invoice that was edited (read-only for display)

## Backend Implementation

### Endpoints

#### GET /api/sales
- **Access**: All authenticated users
- **Returns**: All sales (active and replaced), sorted by created_at DESC
- **Response**: Array of sales with status field

#### POST /api/sales
- **Access**: owner, cashier
- **Body**: `{ product_id, quantity, total, created_at? }`
- **Logic**:
  1. Validate product exists
  2. Check stock >= quantity
  3. Insert sale with `status = 'active'`
  4. Deduct stock: `UPDATE products SET stock = stock - quantity`
- **Response**: Created sale object (201)

#### PUT /api/sales/:id (NEW)
- **Access**: owner only ⭐
- **Body**: `{ product_id, quantity, total }`
- **Logic**:
  1. Check sale exists and is "active"
  2. Validate new product exists
  3. Calculate available stock (current + old quantity)
  4. Check available >= new quantity
  5. Create NEW sale with `status = 'active'`
  6. Mark old sale: `UPDATE sales SET status = 'replaced', replaced_by = new_sale_id WHERE id = :id`
  7. Update stock:
     - If same product: adjust by difference
     - If different product: restore old, deduct new
- **Response**: New sale object (200)
- **Error**: 400 if insufficient stock, 400 if sale not active, 403 if cashier tries

#### DELETE /api/sales/:id (NEW)
- **Access**: owner only ⭐
- **Logic**:
  1. Check sale exists and is "active"
  2. Mark as `'replaced'` instead of deleting (preserves audit trail)
  3. Restore stock: `UPDATE products SET stock = stock + quantity WHERE id = product_id`
- **Response**: 204 No Content
- **Error**: 400 if sale not active, 403 if cashier tries

## Frontend Implementation

### SaleProvider (lib/providers/sale_provider.dart)

```dart
double get todayRevenue {
  final now = DateTime.now();
  return _sales
    .where((s) =>
      s.status == 'active' &&  // ⭐ Only count active sales
      s.createdAt.year == now.year &&
      s.createdAt.month == now.month &&
      s.createdAt.day == now.day
    )
    .fold(0.0, (sum, s) => sum + s.total);
}

Future<void> updateSale(int saleId, Sale newSale) async {
  // Owner only - calls PUT /api/sales/:id
}

Future<void> deleteSale(int saleId) async {
  // Owner only - calls DELETE /api/sales/:id
}
```

### SalesScreen (lib/screens/sales_screen.dart)

**Display Logic**:
```dart
final isActive = s.status == 'active';
final isOwner = context.read<AuthProvider>().role == 'owner';

// Show status badge
Text('Hoá đơn #${s.id ?? ''} ${isActive ? '' : '(Đã thay thế)'}')

// Show delete button only if owner AND sale is active
if (isOwner && isActive)
  PopupMenuButton<String>(
    itemBuilder: (_) => [
      PopupMenuItem(value: 'delete', child: Text('Xoá'))
    ]
  )
else
  null  // No buttons for cashier or replaced invoices
```

## Sale Model (lib/models/sale.dart)

```dart
class Sale {
  final int? id;
  final int productId;
  final int quantity;
  final double total;
  final String status;  // 'active' or 'replaced'
  final DateTime createdAt;
  
  // ...
}
```

## Test Scenarios

### Scenario 1: Cashier Creates Sale
```
1. Login as cashier (role: 'cashier')
2. Tab Bán hàng → Tạo hoá đơn
3. Select product "Ban chai", quantity 5
4. Click "Lưu hoá đơn"
   Expected:
   - Sale created with id=1, status='active'
   - products.stock decreased by 5
   - revenue updated
5. Try to delete invoice #1
   Expected: NO delete button visible (cashier can't delete)
```

### Scenario 2: Owner Edits Sale
```
1. Login as admin (role: 'owner')
2. Tab Bán hàng → See invoice #1 (Hoá đơn #1)
3. Click menu → Delete button IS visible
4. Instead, want to edit: delete and recreate with quantity 8
   - Click Delete
   - See confirmation dialog
   - Click Xoá
   Expected:
   - Old invoice #1: status='replaced', shows "(Đã thay thế)"
   - Stock restored: stock += 5
   - No new sale yet (just deleted)
5. Tạo hoá đơn with quantity 8
   Expected:
   - New invoice created with id=2, status='active'
   - Stock deducted: stock -= 8
   - Total stock change: -8 (was +5-5, now +5-8)
6. Check revenue: should count only invoice #2 (active), not #1 (replaced)
```

### Scenario 3: Owner Changes Product in Sale
```
1. Have Sale: id=5, product=Ban chai(id=1), qty=10, status='active'
2. Edit Sale: change to Cai ca(id=2), qty=6
   Expected:
   - Create new sale id=6, product=Cai ca, qty=6, status='active'
   - Mark old sale #5 status='replaced'
   - Restore Ban chai stock += 10
   - Deduct Cai ca stock -= 6
3. Check revenue: only sale #6 counted (active)
```

### Scenario 4: Insufficient Stock on Edit
```
1. Product stock: 5
2. Sale id=3: qty=2, status='active'
3. Try to edit to qty=8
   Expected:
   - Available stock = 5 + 2 = 7
   - Error: "Insufficient stock. Available: 7"
   - No changes made
```

## Revenue Calculation

**Before (wrong)**:
```
All sales regardless of status → includes 'replaced' invoices
Daily Revenue = 100000 + 80000 = 180000 (counts both active and replaced)
```

**After (correct)**:
```
Only 'active' sales
Daily Revenue = 100000 (only counts active)
```

## File Changes Summary

| File | Change |
|------|--------|
| `backend/init.sql` | Add `status` and `replaced_by` columns to sales |
| `backend/init-db.js` | Add migration for new columns if missing |
| `backend/server.js` | Add PUT /api/sales/:id (edit) and enhance DELETE |
| `lib/models/sale.dart` | Add `status` field, default 'active' |
| `lib/providers/sale_provider.dart` | Add `updateSale()`, `deleteSale()`, filter revenue by status |
| `lib/services/api_service.dart` | Add `updateSale()`, `deleteSale()` methods |
| `lib/screens/sales_screen.dart` | Show status badge, hide buttons for cashier/replaced |

## Implementation Checklist

- [x] Database schema: add status, replaced_by columns
- [x] Backend: PUT /api/sales/:id endpoint (owner only)
- [x] Backend: Enhanced DELETE /api/sales/:id (mark as replaced)
- [x] Backend: Role-based authorization (owner only for PUT/DELETE)
- [x] Frontend: Sale model with status field
- [x] Frontend: SaleProvider methods for update/delete
- [x] Frontend: SalesScreen shows status and role-based buttons
- [x] Frontend: Revenue calculation filters by status='active'
- [ ] Run initialization script to add columns to existing DB
- [ ] Test all scenarios

## How to Run

1. **Reset database with new schema** (or init-db.js will add columns)
   ```bash
   cd backend
   npm run init  # or node init-db.js
   ```

2. **Start backend**
   ```bash
   npm start
   ```

3. **Start Flutter app**
   ```bash
   flutter run
   ```

4. **Test**
   - Login as admin first, create a sale
   - See it in sales list with no status badge (because status='active')
   - See delete button available
   - Delete it → see "(Đã thay thế)" badge appear but still visible

## Troubleshooting

| Issue | Cause | Solution |
|-------|-------|----------|
| "role 'cashier' cannot delete" error | Cashier trying to delete | Expected - only owner can delete |
| Status column not found | Old database | Run `node init-db.js` to add columns |
| Revenue includes replaced sales | Bug in calculation | Check SaleProvider.todayRevenue filters `status == 'active'` |
| Buttons not showing for owner | Auth not loaded | Wait for AuthProvider to load role |

