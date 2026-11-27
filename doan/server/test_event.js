// File test_event.js: Dùng để giả lập ESP32 gửi cảnh báo lên Server
const http = require('http');

const eventData = JSON.stringify({
  deviceId: "esp32_smarthome_01",
  type: "fire", // Thử đổi thành: 'temp_high', 'temp_low', 'intruder', 'fire', 'gas'
  value: "CẢNH BÁO: Phát hiện ngọn lửa bùng phát tại bếp!"
});

const options = {
  hostname: 'localhost',
  port: 3000,
  path: '/api/sensor-events',
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'Content-Length': Buffer.byteLength(eventData),
    'x-api-key': 'matkhau123abc'
  }
};

console.log("--> Đang gửi tín hiệu giả lập từ cảm biến lên Server...");
const req = http.request(options, (res) => {
  let data = '';
  res.on('data', (chunk) => data += chunk);
  res.on('end', () => {
    console.log(`[KẾT QUẢ] Mã phản hồi: ${res.statusCode}`);
    console.log(`[DỮ LIỆU]: ${data}`);
    if (res.statusCode === 200) {
      console.log(">>> THÀNH CÔNG! Server đã nhận sự kiện và bắn Push Notification FCM!");
    } else if (res.statusCode === 429) {
      console.log(">>> BỊ CHẶN SPAM (Cooldown 30s): Bạn vừa gửi sự kiện này, vui lòng đợi 30 giây!");
    }
  });
});

req.on('error', (e) => {
  console.error(`[LỖI] Không thể kết nối tới Server. Hãy chắc chắn Server đã được bật (npm start): ${e.message}`);
});

req.write(eventData);
req.end();
