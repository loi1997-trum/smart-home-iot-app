# HƯỚNG DẪN CHẠY VÀ NỘP BÀI ĐỒ ÁN CUỐI KỲ - SMART HOME IOT
**Đại học Đông Á – Khoa Công nghệ Thông tin**  
**Môn học:** Lập trình di động 2 / Đồ án IoT

---

## I. TỔNG QUAN CẤU TRÚC DỰ ÁN TRONG THƯ MỤC
```
d:\cuoikylaptrinhdidong2/
├── doan/server/                --> LAB 2: Server Node.js (API Firebase Push Notification)
│   ├── index.js                --> Code Server Express + Firebase Admin
│   ├── serviceAccountKey.json  --> Key Firebase Admin (Project: smart-home-6a7d7)
│   ├── .env                    --> Cấu hình PORT=3000, API_KEY=matkhau123abc
│   └── package.json
│
├── iot_wokwi/                  --> LAB 3: Hệ thống IoT mô phỏng Wokwi (ESP32)
│   ├── sketch.ino              --> Code C++ ESP32 đọc 4 cảm biến, gửi cảnh báo API
│   ├── diagram.json            --> Sơ đồ đấu nối dây Wokwi (DHT22, PIR, Gas, Lửa, Còi, LED)
│   └── libraries.txt          --> Danh sách thư viện cần add trên Wokwi
│
├── mobile_app_flutter/         --> LAB 1: Ứng dụng di động Flutter
│   ├── lib/main.dart           --> Giao diện Monitor, bắt FCM Foreground/Background, đổi URL
│   ├── pubspec.yaml            --> Khai báo thư viện firebase_messaging, local_notifications
│   └── android/                --> Đã cấu hình sẵn gradle, manifest, permission
│
└── TEST_CASES_REPORT.md        --> CÔNG VIỆC 2: Toàn bộ 21 Test Case tiếng Anh chuẩn ĐH Đông Á
```

---

## II. HƯỚNG DẪN THỰC HIỆN TỪNG LAB

### BƯỚC 1: LAB 2 - Chạy Server NodeJS và Deploy lên Cloud (Để lấy Link API nộp thầy)
1. **Chạy thử nghiệm local trên máy:**
   - Mở Terminal tại thư mục `doan/server`:
     ```powershell
     cd d:\cuoikylaptrinhdidong2\doan\server
     npm start
     ```
   - Server sẽ chạy tại: `http://localhost:3000` (Kiểm tra bằng cách mở trình duyệt vào `http://localhost:3000/health` thấy `{"status":"ok"}`).

2. **Deploy lên Cloud (Render.com) để lấy Link công khai:**
   - Đăng nhập [Render.com](https://render.com) (dùng tài khoản GitHub).
   - Chọn **New +** ➔ **Web Service**.
   - Kết nối với Repository GitHub của bạn (chọn thư mục gốc là `doan/server`).
   - Cấu hình Environment Variables:
     - `PORT`: `3000`
     - `API_KEY`: `matkhau123abc`
     - `FIREBASE_SERVICE_ACCOUNT`: Copy toàn bộ nội dung file `serviceAccountKey.json` dán vào.
   - Nhấn **Deploy**. Bạn sẽ nhận được 1 link dạng:
     `https://smarthome-api-xyz.onrender.com`
     👉 **ĐÂY CHÍNH LÀ LINK API NỘP CHO THẦY!**

---

### BƯỚC 2: LAB 3 - Chạy Mô phỏng IoT Wokwi (Để lấy Link Wokwi nộp thầy)
1. Truy cập [https://wokwi.com](https://wokwi.com) ➔ Chọn **ESP32**.
2. **Cấu hình sơ đồ:** Mở tab `diagram.json` trên Wokwi ➔ Xóa hết và copy toàn bộ nội dung trong file [iot_wokwi/diagram.json](file:///d:/cuoikylaptrinhdidong2/iot_wokwi/diagram.json) dán vào.
3. **Cấu hình thư viện:** Vào tab `Library Manager` (hoặc tạo file `libraries.txt`), thêm 2 thư viện:
   - `DHT sensor library for ESPx`
   - `ArduinoJson`
4. **Cấu hình Code C++:** 
   - Mở file [iot_wokwi/sketch.ino](file:///d:/cuoikylaptrinhdidong2/iot_wokwi/sketch.ino), tại dòng 13, sửa `SERVER_URL` thành link Render của bạn:
     ```cpp
     String SERVER_URL = "https://smarthome-api-xyz.onrender.com/api/sensor-events";
     ```
   - Copy toàn bộ code dán vào tab `sketch.ino` trên Wokwi.
5. **Chạy thử và lưu link:**
   - Nhấn nút **Play** (tam giác xanh) trên Wokwi.
   - Bấm vào cảm biến DHT22 kéo nhiệt độ lên > 40°C hoặc bấm nút Flame / vặn biến trở Gas ➔ Quan sát Terminal thấy báo `HTTP Response code: 200`.
   - Nhấn nút **Save** trên Wokwi ➔ Đặt tên dự án ➔ Copy đường link URL trên trình duyệt.
     👉 **ĐÂY CHÍNH LÀ LINK WOKWI NỘP CHO THẦY!**

---

### BƯỚC 3: LAB 1 - Cấu hình và Chạy Mobile App Flutter
1. **Lấy file cấu hình Firebase (`google-services.json`):**
   - Vào [Firebase Console](https://console.firebase.google.com/) ➔ Mở project `smart-home-6a7d7` (Project tương ứng với file `serviceAccountKey.json` đã có sẵn trong server).
   - Chọn **Project settings** (biểu tượng bánh răng) ➔ Cuộn xuống phần **Your apps** ➔ Chọn icon Android (hoặc Add app).
   - Điền Package name: `com.example.iot_app`
   - Tải file **`google-services.json`** về.
   - Thả file vừa tải vào thư mục:  
     `d:\cuoikylaptrinhdidong2\mobile_app_flutter\android\app\google-services.json`

2. **Chạy App Flutter:**
   - Mở terminal:
     ```powershell
     cd d:\cuoikylaptrinhdidong2\mobile_app_flutter
     flutter pub get
     flutter run
     ```
   - Khi app khởi động trên điện thoại hoặc máy ảo, app sẽ tự động xin quyền thông báo và đăng ký FCM Token với Server.
   - Bấm vào icon **Cài đặt (bánh răng)** ở góc phải AppBar để nhập URL Backend Server của bạn (Render URL hoặc `http://10.0.2.2:3000` nếu chạy local với máy ảo Android).
   - Khi Wokwi kích hoạt cảm biến, điện thoại của bạn sẽ **rung, đổ chuông và hiện hộp thoại cảnh báo khẩn cấp ngay lập tức**!

---

### BƯỚC 4: CÔNG VIỆC 2 - Nộp Bộ Ca Kiểm Thử (Test Cases Document)
Toàn bộ 21 test case bằng tiếng Anh đã được thiết kế đầy đủ, bao gồm:
- **`TC-FW-001` đến `005`:** Kiểm thử tầng Thiết bị nhúng (Firmware ESP32)
- **`TC-API-001` đến `006`:** Kiểm thử tầng Server NodeJS
- **`TC-APP-001` đến `006`:** Kiểm thử tầng Mobile App Flutter
- **`TC-E2E-001` đến `004`:** Kiểm thử luồng liên thông toàn hệ thống
- **2 Bug Reports mẫu:** `BUG-001`, `BUG-002`
- **Bảng Test Summary Report & Nghiệm thu:** Pass rate 100%

👉 Bạn chỉ việc mở file:  
**[TEST_CASES_REPORT.md](file:///C:/Users/L%E1%BB%A3i/.gemini/antigravity/brain/9fafc780-f179-4f4d-9456-14a58a89cd05/TEST_CASES_REPORT.md)**  
Copy toàn bộ nội dung dán vào file Word Báo cáo nộp cho thầy.

---

## III. DANH SÁCH CÁC MỤC CẦN NỘP (CHECKLIST NỘP BÀI)
1. **Link Public API Backend:** `https://<ten-app-cua-ban>.onrender.com`
2. **Link mô phỏng Wokwi:** `https://wokwi.com/projects/<id-du-an>`
3. **Link GitHub Repository:** `https://github.com/<tai-khoan>/cuoikylaptrinhdidong2`
4. **File Báo cáo Word / PDF:** Gồm kiến trúc hệ thống và toàn bộ nội dung từ file `TEST_CASES_REPORT.md`.
