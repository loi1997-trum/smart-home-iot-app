# Smart Home IoT - Mobile Alert & Monitoring System
> **Đồ án cuối kỳ - Lập trình Di động 2 & IoT**  
> **Đại học Đông Á – Khoa Công nghệ Thông tin**

Hệ thống Nhà thông minh hoàn chỉnh gồm 3 tầng liên thông:
- **Thiết bị IoT (ESP32):** Đọc cảm biến nhiệt độ & độ ẩm DHT22, phát hiện chuyển động PIR, cảm biến rò rỉ khí Gas, cảm biến phát hiện cháy và điều khiển còi báo động.
- **Backend (Node.js & Firebase Cloud Messaging):** Tiếp nhận dữ liệu cảnh báo qua REST API, quản lý token thiết bị, cơ chế chống spam (cooldown), lưu lịch sử và bắn thông báo đẩy (Push Notification) tức thời.
- **Mobile App (Flutter):** Ứng dụng di động nhận thông báo đẩy FCM thời gian thực (Foreground, Background, Terminated), hiển thị cảnh báo khẩn cấp và danh sách lịch sử sự cố.

---

## 1. Cấu trúc thư mục dự án
```
smart-home-iot-app/
├── doan/server/                     # LAB 2: Server Backend Node.js Express & Firebase Admin
│   ├── index.js                     # Source code API tiếp nhận cảnh báo & gửi FCM
│   ├── serviceAccountKey.json       # Firebase Admin SDK credentials
│   └── package.json
│
├── iot_wokwi/                       # LAB 3: Hệ thống IoT mô phỏng Wokwi (ESP32)
│   ├── sketch.ino                   # Mã nguồn C++ ESP32 đọc cảm biến & gửi HTTP POST
│   ├── diagram.json                 # Sơ đồ đấu nối mạch trên Wokwi
│   └── libraries.txt                # Thư viện ArduinoJson & DHT
│
├── mobile_app_flutter/              # LAB 1: Ứng dụng di động Flutter
│   ├── lib/main.dart                # Giao diện Monitor, bắt FCM và cài đặt API URL
│   ├── pubspec.yaml                 # Cấu hình dependency
│   └── android/                     # Cấu hình Android native (Firebase, Permissions)
│
├── BAO_CAO_KIEM_THU_TEST_CASES.md   # CÔNG VIỆC 2: 21 Test Case tiếng Anh chuẩn ĐH Đông Á
└── HUONG_DAN_NOP_BAI_VA_CHAY_DU_AN.md# Hướng dẫn chi tiết chạy thử và nộp bài
```

---

## 2. Các liên kết sản phẩm (Sản phẩm nộp bài)
- **Mô phỏng IoT (Wokwi):** Đã thiết kế sẵn mạch ESP32 + 4 cảm biến trong thư mục `iot_wokwi/`.
- **Backend API (Node.js):** REST API hỗ trợ `/api/devices/register`, `/api/sensor-events`, `/api/events`.
- **Mobile App (Flutter):** Hoạt động trên Android, tự động đăng ký token FCM và nhận cảnh báo khẩn cấp.
- **Tài liệu kiểm thử (Test Cases):** Xem chi tiết tại [BAO_CAO_KIEM_THU_TEST_CASES.md](./BAO_CAO_KIEM_THU_TEST_CASES.md).

---

## 3. Hướng dẫn chạy nhanh

### Backend (Node.js)
```bash
cd doan/server
npm install
npm start
```

### Mobile App (Flutter)
```bash
cd mobile_app_flutter
flutter pub get
flutter run
```

### IoT Simulation (Wokwi)
Mở [Wokwi ESP32](https://wokwi.com), nạp code từ `iot_wokwi/sketch.ino` và sơ đồ từ `iot_wokwi/diagram.json`.
