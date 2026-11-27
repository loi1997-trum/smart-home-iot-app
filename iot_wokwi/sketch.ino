#include <WiFi.h>
#include <HTTPClient.h>
#include <DHT.h>
#include <ArduinoJson.h>

// --- CẤU HÌNH WIFI (Wokwi-GUEST là WiFi ảo miễn phí trên Wokwi) ---
const char* ssid = "Wokwi-GUEST";
const char* password = "";

// --- CẤU HÌNH SERVER BACKEND NODEJS ---
// Đổi SERVER_URL thành URL Render/Cloud của bạn khi deploy thật (ví dụ: https://my-smarthome-api.onrender.com)
// Hoặc IP máy tính của bạn nếu chạy local (ví dụ: http://192.168.1.10:3000)
String SERVER_URL = "http://YOUR_SERVER_URL/api/sensor-events";
const char* API_KEY = "matkhau123abc";
const char* DEVICE_ID = "esp32_smarthome_01";

// --- CẤU HÌNH CHÂN CẢM BIẾN ---
#define DHTPIN 15          // Chân nối DHT22 (Nhiệt độ & Độ ẩm)
#define DHTTYPE DHT22
#define PIR_PIN 13         // Chân nối cảm biến chuyển động PIR (Phát hiện người lạ)
#define GAS_PIN 34         // Chân Analog nối cảm biến Gas (MQ-2) hoặc biến trở mô phỏng
#define FLAME_PIN 14       // Chân nối cảm biến lửa Flame sensor
#define BUZZER_PIN 23      // Còi báo động Buzzer
#define LED_ALERT_PIN 2    // Đèn LED cảnh báo (Onboard LED hoặc LED ngoài)

DHT dht(DHTPIN, DHTTYPE);

// Ngưỡng cảnh báo
const float TEMP_HIGH_THRESHOLD = 40.0; // Nhiệt độ cao (>40 độ C)
const float TEMP_LOW_THRESHOLD = 15.0;  // Nhiệt độ thấp (<15 độ C)
const int GAS_THRESHOLD = 2000;         // Ngưỡng khí Gas (0-4095 trên ESP32)

// Biến quản lý thời gian gửi cảnh báo (tránh spam liên tục trên ESP32)
unsigned long lastAlertTime = 0;
const unsigned long ALERT_INTERVAL = 10000; // Mỗi cảnh báo cách nhau ít nhất 10 giây

void setup() {
  Serial.begin(115200);
  delay(1000);
  Serial.println("\n=============================================");
  Serial.println("  SMART HOME IOT - ESP32 SENSOR SYSTEM");
  Serial.println("=============================================");

  pinMode(PIR_PIN, INPUT);
  pinMode(GAS_PIN, INPUT);
  pinMode(FLAME_PIN, INPUT_PULLUP);
  pinMode(BUZZER_PIN, OUTPUT);
  pinMode(LED_ALERT_PIN, OUTPUT);

  digitalWrite(BUZZER_PIN, LOW);
  digitalWrite(LED_ALERT_PIN, LOW);

  dht.begin();

  // Kết nối WiFi
  Serial.print("Connecting to WiFi: ");
  Serial.println(ssid);
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\nWiFi Connected successfully!");
  Serial.print("ESP32 IP: ");
  Serial.println(WiFi.localIP());
}

// Hàm gửi HTTP POST cảnh báo lên Server NodeJS
void sendAlert(String eventType, String valueDesc) {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("[ERROR] WiFi disconnected, cannot send alert.");
    return;
  }

  // Kích hoạt còi & đèn cảnh báo tại chỗ
  digitalWrite(BUZZER_PIN, HIGH);
  digitalWrite(LED_ALERT_PIN, HIGH);

  HTTPClient http;
  http.begin(SERVER_URL);
  http.addHeader("Content-Type", "application/json");
  http.addHeader("x-api-key", API_KEY);
  http.setTimeout(4000); // 4 giây timeout tránh bị treo watchdog

  // Đóng gói JSON
  StaticJsonDocument<200> doc;
  doc["deviceId"] = DEVICE_ID;
  doc["type"] = eventType;
  doc["value"] = valueDesc;

  String requestBody;
  serializeJson(doc, requestBody);

  Serial.println("\n[ALERT] Sending event to server...");
  Serial.println("Payload: " + requestBody);

  int httpResponseCode = http.POST(requestBody);

  if (httpResponseCode > 0) {
    String response = http.getString();
    Serial.print("HTTP Response code: ");
    Serial.println(httpResponseCode);
    Serial.println("Server response: " + response);
  } else {
    Serial.print("[ERROR] HTTP POST failed, error code: ");
    Serial.println(httpResponseCode);
  }

  http.end();

  // Tắt còi sau 1 giây báo động
  delay(1000);
  digitalWrite(BUZZER_PIN, LOW);
  digitalWrite(LED_ALERT_PIN, LOW);
}

void loop() {
  unsigned long currentMillis = millis();

  // Đọc các cảm biến
  float temperature = dht.readTemperature();
  float humidity = dht.readHumidity();
  int motionDetected = digitalRead(PIR_PIN);
  int gasValue = analogRead(GAS_PIN);
  int flameDetected = (digitalRead(FLAME_PIN) == LOW); // LOW nghĩa là phát hiện lửa đối với module Flame thông thường

  // Log trạng thái định kỳ ra Serial
  static unsigned long lastLog = 0;
  if (currentMillis - lastLog > 3000) {
    lastLog = currentMillis;
    Serial.printf("[SENSOR LOG] Temp: %.1f C | Hum: %.1f %% | PIR: %d | Gas: %d | Flame: %d\n",
                  temperature, humidity, motionDetected, gasValue, flameDetected);
  }

  // Kiểm tra điều kiện gửi cảnh báo (có thời gian chờ ALERT_INTERVAL)
  if (currentMillis - lastAlertTime >= ALERT_INTERVAL) {
    // 1. CẢNH BÁO CHÁY (Ưu tiên cao nhất)
    if (flameDetected) {
      Serial.println(">>> FIRE HAZARD DETECTED! <<<");
      sendAlert("fire", "Phát hiện lửa / ngọn lửa bùng phát");
      lastAlertTime = currentMillis;
    }
    // 2. CẢNH BÁO RÒ RỈ KHÍ GAS
    else if (gasValue > GAS_THRESHOLD) {
      Serial.println(">>> GAS LEAK DETECTED! <<<");
      sendAlert("gas", "Khí gas nồng độ cao: " + String(gasValue) + " ppm");
      lastAlertTime = currentMillis;
    }
    // 3. PHÁT HIỆN NGƯỜI LẠ XÂM NHẬP (PIR = HIGH)
    else if (motionDetected == HIGH) {
      Serial.println(">>> INTRUDER MOTION DETECTED! <<<");
      sendAlert("intruder", "Phát hiện chuyển động lạ tại phòng khách");
      lastAlertTime = currentMillis;
    }
    // 4. NHIỆT ĐỘ QUÁ CAO
    else if (!isnan(temperature) && temperature >= TEMP_HIGH_THRESHOLD) {
      Serial.println(">>> HIGH TEMPERATURE ALERT! <<<");
      sendAlert("temp_high", String(temperature, 1) + " °C (Vượt 40°C)");
      lastAlertTime = currentMillis;
    }
    // 5. NHIỆT ĐỘ QUÁ THẤP
    else if (!isnan(temperature) && temperature <= TEMP_LOW_THRESHOLD) {
      Serial.println(">>> LOW TEMPERATURE ALERT! <<<");
      sendAlert("temp_low", String(temperature, 1) + " °C (Dưới 15°C)");
      lastAlertTime = currentMillis;
    }
  }

  delay(200);
}
