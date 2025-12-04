# Tự động cập nhật tồn kho khi bán hàng

## Tổng quan tính năng

Khi phát sinh hóa đơn bán hàng, hệ thống **tự động trừ số lượng tồn kho** tương ứng từ bảng `products`.

## Luồng thực hiện

### 1. Frontend (SalesScreen)

#### Chuẩn bị
- **Display**: Dropdown hiển thị sản phẩm kèm tồn kho hiện tại
  - Ví dụ: "Ban chai - 10000 đ (Tồn: 50)"
- **Stock Info**: Sau khi chọn sản phẩm, hiển thị thêm "Tồn kho: 50 cái"

#### Validation
- **Quantity validation**: 
  - Kiểm tra `quantity ≤ stock` trước khi submit
  - Hiển thị lỗi: "Tồn kho không đủ (chỉ còn 50)"
  - Kiểm tra `quantity > 0`
  
- **Pre-submit check**: Double-check trước khi gửi request đến server

#### Submission
```
POST /api/sales {
  product_id: int,
  quantity: int,      // ≤ stock
  total: double,      // price × quantity
  created_at: DateTime
}
```

### 2. Backend (server.js - POST /api/sales)

#### Validation
```javascript
// 1. Kiểm tra sản phẩm tồn tại
SELECT stock FROM products WHERE id = $1

// 2. Kiểm tra đủ tồn kho
if (stock < quantity) {
  return 400: "Insufficient stock"
}
```

#### Insertion + Stock Deduction
```javascript
// 1. Thêm hóa đơn
INSERT INTO sales (product_id, quantity, total, created_at) 
VALUES ($1, $2, $3, $4) RETURNING *

// 2. Trừ tồn kho
UPDATE products 
SET stock = stock - $1 
WHERE id = $2
```

#### Response
```json
{
  "id": 5,
  "product_id": 1,
  "quantity": 10,
  "total": 100000,
  "created_at": "2025-11-27T10:38:00Z"
}
```

### 3. Frontend (Products List)

#### Auto-refresh
- Sau khi `addSale()` thành công, `SaleProvider` gọi `loadSales()`
- Đồng thời, khi user quay lại tab Tồn kho, `ProductsScreen` gọi `loadProducts()`
- UI cập nhật tức thì: stock mới = stock cũ - quantity đã bán

#### Display
```
Trước bán: Ban chai - Mã: 01 | Giá: 10000 đ | Tồn: 50
Bán 10 cái
Sau bán:  Ban chai - Mã: 01 | Giá: 10000 đ | Tồn: 40
```

## Database Schema

### Bảng `products`
```sql
CREATE TABLE products (
  id SERIAL PRIMARY KEY,
  name VARCHAR(255),
  sku VARCHAR(50),
  price DECIMAL(10,2),
  stock INT DEFAULT 0
);
```

### Bảng `sales`
```sql
CREATE TABLE sales (
  id SERIAL PRIMARY KEY,
  product_id INT REFERENCES products(id),
  quantity INT,
  total DECIMAL(10,2),
  created_at TIMESTAMP DEFAULT NOW()
);
```

## Test Cases

### Test 1: Bán hàng thành công với đủ tồn kho
```
Sản phẩm: Ban chai, Stock: 50
Bán: 10 cái
Kỳ vọng:
  1. Hóa đơn được tạo với id = 1, quantity = 10, total = 100000
  2. products.stock = 50 - 10 = 40
  3. Quay lại tab Tồn kho, hiển thị tồn = 40
```

### Test 2: Bán hàng vượt tồn kho (Frontend validation)
```
Sản phẩm: Ban chai, Stock: 50
Input: 60 cái
Kỳ vọng:
  1. Form validator hiển thị: "Tồn kho không đủ (chỉ còn 50)"
  2. Button "Lưu hóa đơn" disabled (do validator reject)
  3. Request không được gửi đi
```

### Test 3: Bán hàng vượt tồn kho (Backend validation)
```
Nếu somehow request vẫn được gửi với quantity > stock:
Kỳ vọng:
  1. Backend trả 400: "Insufficient stock"
  2. UI hiển thị lỗi trong Snackbar
  3. Hóa đơn không được tạo, stock không thay đổi
```

### Test 4: Bán hàng cuối cùng
```
Sản phẩm: Ban chai, Stock: 5
Bán: 5 cái
Kỳ vọng:
  1. Hóa đơn được tạo
  2. products.stock = 0
  3. Form validator sau bán: quantity > 0 không bán được (stock = 0)
```

### Test 5: Bán hàng đa sản phẩm
```
Sản phẩm A: Stock 100 → Bán 20 → Còn 80
Sản phẩm B: Stock 50 → Bán 10 → Còn 40
Sản phẩm C: Stock 30 → Bán 5 → Còn 25
Kỳ vọng:
  1. 3 hóa đơn được tạo
  2. 3 hàng products cập nhật stock tương ứng
```

## Code Changes

### Backend: `backend/server.js`
```javascript
app.post('/api/sales', authenticate, authorize(['owner', 'cashier']), async (req, res) => {
  try {
    const { product_id, quantity, total, created_at } = req.body;
    
    // Validate product exists and check stock
    const prod = await pool.query('SELECT stock FROM products WHERE id = $1', [product_id]);
    if (prod.rows.length === 0) return res.status(400).json({ message: 'Product not found' });
    
    const stock = prod.rows[0].stock;
    if (stock < quantity) return res.status(400).json({ message: 'Insufficient stock' });

    // Insert sale
    const result = await pool.query(
      'INSERT INTO sales (product_id, quantity, total, created_at) VALUES ($1, $2, $3, $4) RETURNING *',
      [product_id, quantity, total, created_at || new Date()]
    );
    
    // Deduct stock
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
```

### Frontend: `lib/screens/sales_screen.dart`
```dart
// 1. Dropdown menampilkan stock
DropdownMenuItem(
  value: p,
  child: Text('${p.name} - ${p.price.toStringAsFixed(0)} đ (Tồn: ${p.stock})'),
)

// 2. TextFormField validator
validator: (v) {
  if (v == null || int.tryParse(v) == null) return 'Nhập số';
  final qty = int.parse(v);
  if (_selectedProduct != null && qty > _selectedProduct!.stock) {
    return 'Tồn kho không đủ (chỉ còn ${_selectedProduct!.stock})';
  }
  if (qty <= 0) return 'Số lượng phải > 0';
  return null;
}

// 3. Double-check in _submit()
if (_quantity > product.stock) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Tồn kho không đủ! Chỉ còn ${product.stock} cái')),
  );
  return;
}
```

## How to Verify

1. **Run backend & database**
   ```bash
   npm start  # Chạy ở /backend
   ```

2. **Login và add products**
   - Login admin
   - Tab Tồn kho: Thêm sản phẩm "Ban chai", stock = 50

3. **Create sale**
   - Tab Bán hàng
   - Chọn "Ban chai" → Hiển thị "(Tồn: 50)"
   - Nhập số lượng: 10
   - Bấm "Lưu hóa đơn"

4. **Verify stock decreased**
   - Tab Tồn kho
   - Refresh (pull down) hoặc quay lại
   - Hiển thị "Tồn: 40"

5. **Check database**
   ```sql
   psql -U postgres -d mini_shop -c "SELECT id, name, stock FROM products WHERE id = 1;"
   psql -U postgres -d mini_shop -c "SELECT * FROM sales ORDER BY id DESC LIMIT 1;"
   ```
   Kỳ vọng: stock = 40, sale record quantity = 10

## Troubleshooting

| Vấn đề | Nguyên nhân | Giải pháp |
|--------|-----------|----------|
| "Tồn kho không đủ" hiện quá sớm | Quantity input chưa focus out | Bấm ngoài field hoặc tab sang field khác |
| Stock không giảm sau bán | Backend UPDATE fail | Kiểm tra database connection, logs server |
| Hiển thị stock cũ sau bán | Provider chưa reload | Quay lại rồi vào lại tab Tồn kho |
| Error "Insufficient stock" từ server | quantity > stock khi gửi | Xảy ra nếu race condition; validate frontend prevent |

## Future Improvements

1. **Real-time stock sync**: WebSocket để stock update ngay không cần refresh
2. **Low stock alert**: Popup cảnh báo khi stock < ngưỡng (ví dụ < 5)
3. **Partial sale**: Nếu stock không đủ, hiển thị "Bán được tối đa X cái?" với button auto-fill
4. **Sale history**: Lịch sử bán hàng per sản phẩm (trend, bestseller)
