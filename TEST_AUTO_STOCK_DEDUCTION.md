# Quick Test: Auto-Stock Deduction & Role-Based Sales Management

## Prerequisites
- Backend running: `npm start` in `/backend`
- Database initialized with status columns
- Flutter app running: `flutter run`

## Test 1: Owner Can Delete Sale

1. **Login as admin**
   - Username: `admin`
   - Password: `123456`

2. **Create a product**
   - Tab: Tồn kho → Thêm sản phẩm
   - Name: Ban chai, SKU: 01, Price: 10000, Stock: 100
   - Click: Lưu

3. **Create a sale**
   - Tab: Bán hàng → Tạo hoá đơn
   - Select: Ban chai
   - Quantity: 5
   - Click: Lưu hoá đơn
   - Expected: Sale appears as "Hoá đơn #1"

4. **Delete the sale**
   - Click menu (⋮) on the sale
   - Expected: Delete button is VISIBLE (owner can delete)
   - Click: Xoá → Confirm
   - Result: Sale shows "(Đã thay thế)", stock restored to 100

---

## Test 2: Cashier CANNOT Delete Sale

Assuming cashier account exists with role='cashier'

1. **Login as cashier**
2. **Create a sale** → Works fine
3. **Try to delete** → NO delete button visible
   - Only owner can delete

---

## Test 3: Revenue Only Counts Active Sales

1. **Create sale** qty=5 → Revenue increases
2. **Delete sale** → Revenue decreases (because deleted sales marked 'replaced', not counted)

---

## Test 4: Stock Adjustment

1. Product stock: 100
2. Create sale qty=5 → stock becomes 95
3. Delete sale → stock becomes 100 (restored)

---

## Full Flow
```
Login (admin)
  → Create product "Ban chai" stock=100
  → Create sale qty=5
    • Hoá đơn #1 created
    • Stock: 100 → 95
    • Revenue: 50000 đ
  → Delete Hoá đơn #1
    • Shows "(Đã thay thế)"
    • Stock: 95 → 100
    • Revenue: 0 đ (replaced not counted)
```

