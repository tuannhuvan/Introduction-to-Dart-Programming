# Hệ Thống Quản Lý Đơn Hàng (Dart Order Management System)

Ứng dụng web quản lý đơn hàng (**My Order**) được xây dựng bằng **Dart 3.x** theo kiến trúc phân lớp.

## Tính Năng Chính

- **Mô hình hóa `Order`:** Thuộc tính `item`, `itemName`, `price`, `currency` (mặc định `USD`), `quantity`, kèm `Order.fromJson` / `toJson`, `lineTotal`, `copyWith`.
- **Khởi tạo & Lưu trữ `order.json`:** Tự động đọc chuỗi JSON mẫu ban đầu (`A1000` - `Iphone 15`, `A1001` - `Iphone 16`) và lưu bền vững xuống tệp `order.json` qua `dart:io` và `dart:convert`.
- **Giao diện Web "My Order":** Phục vụ trực tiếp bởi `HttpServer` tích hợp tại `http://127.0.0.1:8080/`, bám sát bố cục biểu mẫu nhập liệu, bảng danh sách đơn hàng và chân trang chuẩn.
- **Thêm & Xóa đơn hàng:** Kiểm tra hợp lệ đầu vào (`Item`, `ItemName` không rỗng, `Price > 0`, `Quantity >= 1`, không trùng mã `Item`), đồng bộ tức thời xuống `order.json`.
- **Tra cứu theo `ItemName`:** Tìm kiếm chuỗi con không phân biệt chữ hoa/thường theo thời gian thực.

## Cấu Trúc Dự Án

```text
dart/
├── bin/
│   └── server.dart                     # Điểm khởi chạy HTTP Server (port mặc định 8080)
├── lib/
│   ├── models/
│   │   └── order.dart                  # Class Order, fromJson / toJson
│   ├── repositories/
│   │   └── order_repository.dart       # Đọc / ghi order.json và seed dữ liệu mẫu
│   ├── services/
│   │   └── order_service.dart          # Nghiệp vụ validate, thêm, tìm kiếm, xóa đơn
│   └── server/
│       └── order_http_server.dart      # Static file server + REST API (/api/orders)
├── web/
│   ├── index.html                      # Giao diện "My Order"
│   ├── styles.css                      # Định dạng UI theo mockup
│   └── app.js                          # Tương tác form, tìm kiếm, bảng dữ liệu
├── test/
│   └── order_management_test.dart      # Unit test & HTTP integration test (8 tests)
├── order.json                          # Tệp dữ liệu đơn hàng lưu bền vững
├── pubspec.yaml
└── analysis_options.yaml
```

## Yêu Cầu Môi Trường

- Dart SDK `^3.10.0` (đã kiểm chứng trên Dart `3.14.0` đi kèm Flutter `3.50.1`).

## Hướng Dẫn Cài Đặt & Chạy Ứng Dụng

### 1. Cài đặt dependencies

Nếu `dart` đã có trong `PATH`:
```bash
dart pub get
```

Trên Windows nếu `dart` chưa có trong `PATH` (dùng Dart đi kèm Flutter tại `Đường dẫn\flutter\bin\dart.bat`):
```powershell
& "Đường dẫn\flutter\bin\dart.bat" pub get
```

### 2. Khởi chạy Web Server

**PowerShell:**
```powershell
& "Đường dẫn\flutter\bin\dart.bat" run bin/server.dart
```

**Command Prompt (CMD):**
```bat
"Đường dẫn\flutter\bin\dart.bat" run bin/server.dart
```

*(Hoặc `dart run bin/server.dart` nếu `dart` đã nằm trong `PATH`. Có thể đổi cổng bằng biến môi trường `PORT`, mặc định `8080`.)*

Sau khi khởi chạy, mở trình duyệt tại:
- http://127.0.0.1:8080/

## API Endpoints

| Method | Đường dẫn | Mô tả |
|---|---|---|
| `GET` | `/api/orders` | Lấy toàn bộ đơn hàng (hỗ trợ `?q=<từ_khóa>` để tìm theo `ItemName`) |
| `POST` | `/api/orders` | Thêm đơn hàng mới (`Item`, `ItemName`, `Price`, `Quantity`, `Currency`) vào `order.json` |
| `DELETE` | `/api/orders/<itemCode>` | Xóa đơn hàng theo mã `Item` và cập nhật `order.json` |

## Kiểm Tra Chất Lượng & Chạy Test

**Phân tích mã nguồn tĩnh:**
```powershell
& "Đường dẫn\flutter\bin\dart.bat" analyze --fatal-infos
```

**Chạy toàn bộ unit test & HTTP API test:**
```powershell
& "Đường dẫn\flutter\bin\dart.bat" test
```
