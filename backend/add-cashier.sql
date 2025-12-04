-- Create cashier account for testing
DELETE FROM users WHERE username = 'nv_banhang';
INSERT INTO users (username, password, role) VALUES 
('nv_banhang', '$2b$10$YIjlrJ.Kh5X4Wq8N9Z7b8u9w0k1l2m3n4o5p6q7r8s9t0u1v2w3x4y5', 'cashier');
