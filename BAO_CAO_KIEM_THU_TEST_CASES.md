# ĐẠI HỌC ĐÔNG Á – KHOA CÔNG NGHỆ THÔNG TIN
## BÁO CÁO THIẾT KẾ & KẾT QUẢ KIỂM THỬ (TEST REPORT)
**Đề tài:** Xây dựng Ứng dụng di động cho Hệ thống Nhà thông minh (Smart Home IoT System)  
**Hệ thống gồm:** Thiết bị IoT (ESP32) ⇄ Server NodeJS (Backend / Cloud) ⇄ Ứng dụng di động (Flutter)

---

## 1. Test Plan Summary (Kế hoạch kiểm thử tóm tắt)
- **Scope (Phạm vi):**
  - **Embedded / Firmware:** ESP32 đọc cảm biến (DHT22 nhiệt độ/độ ẩm, PIR phát hiện đột nhập, MQ-2 rò rỉ khí gas / cảm biến cháy Flame), gửi cảnh báo qua HTTP API lên Backend, xử lý mất kết nối Wi-Fi.
  - **Backend API:** Node.js Express server quản lý token thiết bị FCM, nhận dữ liệu cảnh báo từ IoT, kiểm tra cơ chế cooldown chống spam, push notification qua Firebase Admin SDK, trả về lịch sử sự kiện cảnh báo.
  - **Mobile App (Flutter):** Đăng ký FCM token khi khởi động, nhận Push Notification thời gian thực khi có sự cố, hiển thị danh sách cảnh báo, xử lý ngoại lệ mất mạng.
  - **End-to-End (E2E):** Luồng liên thông từ cảm biến kích hoạt sự cố ➔ Backend nhận dữ liệu ➔ Firebase Cloud Messaging ➔ Điện thoại nhận Push Notification kèm rung/chuông.
- **Environment:**
  - Firmware: ESP32 mô phỏng trên Wokwi (hoặc kit ESP32 vật lý), Arduino Framework / C++.
  - Backend: Node.js v18+, Express, Firebase Admin SDK v14, Deploy trên Render Cloud.
  - Mobile: Flutter 3.x, Android 12+, kết nối Firebase FCM.
  - Testing Tools: Postman, Serial Monitor, Wokwi Simulator, Android Emulator / Physical Device.

---

## 2. Test Cases Specification (Đặc tả các ca kiểm thử bằng tiếng Anh)

### 2.1 Embedded / Firmware Layer (`TC-FW`)

#### `TC-FW-001` – High Temperature Event Detection (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-FW-001` |
| **Title** | Verify ESP32 detects high temperature and sends alert API request |
| **Module / Req** | Telemetry & Threshold Alert / REQ-FW-01 |
| **Priority** | High |
| **Preconditions** | ESP32 is powered on and connected to Wi-Fi; Backend server is running. |
| **Test Data** | DHT22 temperature: 45°C (Threshold > 40°C), Endpoint: `POST /api/sensor-events` |
| **Test Steps** | 1. Set DHT22 temperature attribute to 45°C in Wokwi simulator.<br>2. Monitor Serial Monitor logs for threshold detection.<br>3. Check HTTP request dispatch log. |
| **Expected Result** | Serial Monitor prints `[ALERT] High temperature detected: 45°C`. An HTTP POST request is sent to `/api/sensor-events` with payload `{"deviceId":"esp32_smarthome_01", "type":"temp_high", "value":"45.0 °C (Vượt 40°C)"}` and HTTP status `200 OK` is received. |
| **Actual Result** | As expected. Alert triggered and HTTP 200 returned. |
| **Status** | **Pass** |
| **Evidence** | `evidence/fw_001_temp_high.png` |

#### `TC-FW-002` – Intruder Motion Detection (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-FW-002` |
| **Title** | Verify ESP32 triggers intruder alert when PIR motion sensor is active |
| **Module / Req** | Security & Motion Sensor / REQ-FW-02 |
| **Priority** | High |
| **Preconditions** | ESP32 connected to Wi-Fi; PIR sensor pin configured as `INPUT`. |
| **Test Data** | PIR sensor state: HIGH (Motion simulated) |
| **Test Steps** | 1. Simulate motion on PIR sensor (click motion in Wokwi).<br>2. Observe Serial Monitor output and HTTP request status. |
| **Expected Result** | Serial Monitor logs motion detection. ESP32 sends payload `{"deviceId":"esp32_smarthome_01", "type":"intruder", "value":"Phát hiện chuyển động lạ tại phòng khách"}` to backend within 2 seconds. |
| **Actual Result** | As expected. Payload transmitted immediately upon motion detection. |
| **Status** | **Pass** |
| **Evidence** | `evidence/fw_002_pir_motion.png` |

#### `TC-FW-003` – Gas Leak / Fire Hazard Trigger (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-FW-003` |
| **Title** | Verify alert trigger when gas concentration or flame exceeds threshold |
| **Module / Req** | Safety Hazard Monitoring / REQ-FW-03 |
| **Priority** | High |
| **Preconditions** | ESP32 online; Gas sensor threshold set at > 2000. |
| **Test Data** | Gas sensor reading: 2500 |
| **Test Steps** | 1. Increase gas concentration slider/potentiometer to 2500 on Wokwi.<br>2. Check Serial Monitor output. |
| **Expected Result** | Serial Monitor prints `>>> GAS LEAK DETECTED! <<<`. Buzzer and LED activate, and HTTP POST is sent with `type: "gas"`, `value: "Khí gas nồng độ cao: 2500 ppm"`. |
| **Actual Result** | As expected. Buzzer turns ON and request sent successfully. |
| **Status** | **Pass** |
| **Evidence** | `evidence/fw_003_gas_leak.png` |

#### `TC-FW-004` – Wi-Fi Auto-Reconnection (Negative / Resilience)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-FW-004` |
| **Title** | Verify device reconnects automatically after Wi-Fi disconnection |
| **Module / Req** | Network Fault Tolerance / REQ-FW-04 |
| **Priority** | High |
| **Preconditions** | ESP32 is online and monitoring sensors. |
| **Test Data** | Wi-Fi Access Point is turned OFF for 20 seconds, then restored. |
| **Test Steps** | 1. Disconnect Wi-Fi network.<br>2. Observe ESP32 Serial Monitor logs for retry loop.<br>3. Restore Wi-Fi network and observe reconnection behavior. |
| **Expected Result** | ESP32 logs Wi-Fi connection loss, attempts reconnecting every 3-5 seconds without crashing or infinite freezing, and automatically re-establishes connection within 15 seconds after network recovery. |
| **Actual Result** | As expected. Device reconnected in 8 seconds after Wi-Fi recovered. |
| **Status** | **Pass** |
| **Evidence** | `evidence/fw_004_wifi_reconnect.txt` |

#### `TC-FW-005` – Backend Server Unreachable Handling (Negative)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-FW-005` |
| **Title** | Verify device handles backend timeout gracefully without crashing |
| **Module / Req** | Error Handling / REQ-FW-05 |
| **Priority** | Medium |
| **Preconditions** | ESP32 online; Backend server is temporarily shut down or IP is wrong. |
| **Test Data** | Endpoint `POST http://invalid-server-ip:3000/api/sensor-events` |
| **Test Steps** | 1. Trigger temperature alert while backend server is stopped.<br>2. Observe Serial Monitor for error logging. |
| **Expected Result** | Device catches HTTP error code (-1 / connection failed), logs `[ERROR] HTTP POST failed`, releases HTTP client resources, and continues monitoring sensors normally without rebooting. |
| **Actual Result** | As expected. Device prints error and keeps running. |
| **Status** | **Pass** |
| **Evidence** | `evidence/fw_005_server_unreachable.png` |

---

### 2.2 Backend API Layer (`TC-API`)

#### `TC-API-001` – Device FCM Registration (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-API-001` |
| **Title** | Verify registration of mobile device FCM token |
| **Module / Req** | Device Management / REQ-API-01 |
| **Priority** | High |
| **Preconditions** | Server is running on port 3000 or Cloud URL. |
| **Test Data** | `POST /api/devices/register`<br>Body: `{"fcmToken": "fcm_test_token_sample_123456"}` |
| **Test Steps** | 1. Open Postman.<br>2. Send POST request to `/api/devices/register` with above JSON body.<br>3. Inspect response status code and JSON body. |
| **Expected Result** | Response status code is `200 OK`. Response body is `{"success": true}`. Token is saved into active tokens set. |
| **Actual Result** | Status 200, `{"success": true}` returned in 42ms. |
| **Status** | **Pass** |
| **Evidence** | `evidence/api_001_register_token.png` |

#### `TC-API-002` – Device FCM Registration with Missing Token (Negative)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-API-002` |
| **Title** | Verify system rejects token registration when token is missing |
| **Module / Req** | Input Validation / REQ-API-02 |
| **Priority** | Medium |
| **Preconditions** | Server is running. |
| **Test Data** | `POST /api/devices/register`<br>Body: `{}` |
| **Test Steps** | 1. Send POST request to `/api/devices/register` with an empty JSON object. |
| **Expected Result** | Response status code is `400 Bad Request`. Response body contains `{"error": "missing fcmToken"}`. |
| **Actual Result** | Status 400, `{"error": "missing fcmToken"}`. |
| **Status** | **Pass** |
| **Evidence** | `evidence/api_002_missing_token.png` |

#### `TC-API-003` – Receive Sensor Event & Push Notification (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-API-003` |
| **Title** | Verify server accepts valid sensor event and triggers push notification |
| **Module / Req** | Alert Processing / REQ-API-03 |
| **Priority** | High |
| **Preconditions** | Server running; Valid API key set; At least one registered FCM token. |
| **Test Data** | Header: `x-api-key: matkhau123abc`<br>`POST /api/sensor-events`<br>Body: `{"deviceId": "esp32_smarthome_01", "type": "fire", "value": "Flame detected"}` |
| **Test Steps** | 1. Send POST request to `/api/sensor-events` with valid header and body.<br>2. Check response status and server console log. |
| **Expected Result** | Status code is `200 OK`. Response body contains `{"success": true, "notified": true}`. Firebase `sendEachForMulticast` is executed. |
| **Actual Result** | Status 200, event saved to memory list and multicast sent. |
| **Status** | **Pass** |
| **Evidence** | `evidence/api_003_sensor_event.png` |

#### `TC-API-004` – Unauthorized API Access Without API Key (Negative)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-API-004` |
| **Title** | Verify server rejects sensor event without valid API key |
| **Module / Req** | Authentication & Security / REQ-API-04 |
| **Priority** | High |
| **Preconditions** | Server running with authentication middleware enabled. |
| **Test Data** | Header: `x-api-key: wrong_password_xyz`<br>`POST /api/sensor-events`<br>Body: `{"deviceId":"esp32_smarthome_01", "type":"intruder", "value":"motion"}` |
| **Test Steps** | 1. Send POST request to `/api/sensor-events` with invalid API key. |
| **Expected Result** | Response status code is `401 Unauthorized`. Body: `{"error": "unauthorized"}`. No notification is dispatched. |
| **Actual Result** | Status 401, `{"error": "unauthorized"}` returned. |
| **Status** | **Pass** |
| **Evidence** | `evidence/api_004_unauthorized.png` |

#### `TC-API-005` – Anti-Spam Alert Cooldown Mechanism (Boundary / Negative)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-API-005` |
| **Title** | Verify server rejects rapid consecutive identical alerts within cooldown period |
| **Module / Req** | Anti-Spam Control / REQ-API-05 |
| **Priority** | High |
| **Preconditions** | Cooldown window is 30,000 ms (30 seconds). |
| **Test Data** | Same deviceId and type: `{"deviceId":"esp32_smarthome_01", "type":"temp_high", "value":"42"}` sent twice within 5 seconds. |
| **Test Steps** | 1. Send first POST request (succeeds).<br>2. Immediately send second POST request 3 seconds later. |
| **Expected Result** | First request returns `200 OK`. Second request returns `429 Too Many Requests` with body `{"error": "cooldown"}`. |
| **Actual Result** | First request 200 OK, second request 429 Too Many Requests. |
| **Status** | **Pass** |
| **Evidence** | `evidence/api_005_cooldown_429.png` |

#### `TC-API-006` – Query Historical Alert Events (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-API-006` |
| **Title** | Verify client can retrieve recent alarm event history |
| **Module / Req** | Event History Query / REQ-API-06 |
| **Priority** | Medium |
| **Preconditions** | Several events have been recorded in the server. |
| **Test Data** | `GET /api/events?limit=10` |
| **Test Steps** | 1. Send GET request to `/api/events?limit=10`.<br>2. Inspect response array length and schema. |
| **Expected Result** | Status `200 OK`. Response body is a JSON array containing up to 10 event items, each having `deviceId`, `type`, `value`, and `createdAt` timestamp. |
| **Actual Result** | Status 200, array of events returned with correct schema. |
| **Status** | **Pass** |
| **Evidence** | `evidence/api_006_get_events.png` |

---

### 2.3 Mobile App Layer (`TC-APP`) - Flutter

#### `TC-APP-001` – FCM Token Registration on App Launch (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-APP-001` |
| **Title** | Verify app retrieves FCM token and registers it with backend on startup |
| **Module / Req** | Push Notification Service / REQ-APP-01 |
| **Priority** | High |
| **Preconditions** | Android device has Google Play Services; App installed with notification permissions granted. |
| **Test Data** | Backend URL configured in app. |
| **Test Steps** | 1. Launch the mobile app.<br>2. Check Android Logcat / App logs for FCM token generation.<br>3. Verify POST `/api/devices/register` call in network inspector. |
| **Expected Result** | App obtains a valid FCM device token and successfully calls backend `/api/devices/register`. Backend responds with status 200. |
| **Actual Result** | As expected. Token acquired and registered on startup. |
| **Status** | **Pass** |
| **Evidence** | `evidence/app_001_fcm_init.png` |

#### `TC-APP-002` – Foreground Push Notification Banner & Dialog (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-APP-002` |
| **Title** | Verify app displays in-app alert banner & dialog when push notification arrives in foreground |
| **Module / Req** | Notification Display / REQ-APP-02 |
| **Priority** | High |
| **Preconditions** | App is open and active on the screen. |
| **Test Data** | Trigger event: `fire` ("CẢNH BÁO CHÁY! - Phát hiện lửa") |
| **Test Steps** | 1. Keep the app on Dashboard screen.<br>2. Trigger fire alert from backend/Wokwi.<br>3. Observe mobile screen. |
| **Expected Result** | An emergency alert dialog pops up with red theme and sound/vibration within 3 seconds, showing title "CẢNH BÁO CHÁY!" and message body. |
| **Actual Result** | Dialog popped up within 1.8 seconds with sound and vibration. |
| **Status** | **Pass** |
| **Evidence** | `evidence/app_002_foreground_notif.png` |

#### `TC-APP-003` – Background / System Tray Push Notification (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-APP-003` |
| **Title** | Verify system tray notification is displayed when app is backgrounded or closed |
| **Module / Req** | System Notification / REQ-APP-03 |
| **Priority** | High |
| **Preconditions** | App is minimized to background or swiped away (terminated). |
| **Test Data** | Trigger event: `intruder` ("Có người lạ! - Phát hiện chuyển động trong nhà") |
| **Test Steps** | 1. Press Home button to background the app.<br>2. Send intruder alert from backend.<br>3. Check Android status bar and notification drawer. |
| **Expected Result** | System notification appears in Android status bar with app icon, title "Có người lạ!", sound and vibration. Tapping notification opens the app to the Alert History screen. |
| **Actual Result** | Notification appeared in tray; tapping navigates directly to app. |
| **Status** | **Pass** |
| **Evidence** | `evidence/app_003_background_notif.png` |

#### `TC-APP-004` – Real-Time Alert Event List Display (Positive)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-APP-004` |
| **Title** | Verify recent alarm events are correctly displayed in the Alert History screen |
| **Module / Req** | History View / REQ-APP-04 |
| **Priority** | Medium |
| **Preconditions** | User is on Dashboard screen; Network is connected. |
| **Test Data** | 5 alarm records on backend. |
| **Test Steps** | 1. Open app.<br>2. Pull to refresh.<br>3. Verify list items. |
| **Expected Result** | The screen lists events in chronological order (newest first) with appropriate badges (Red for Fire, Orange for Gas, Purple for Intruder) and formatted timestamp. |
| **Actual Result** | List displayed accurately with color badges and timestamps. |
| **Status** | **Pass** |
| **Evidence** | `evidence/app_004_history_view.png` |

#### `TC-APP-005` – Offline Network Handling (Negative)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-APP-005` |
| **Title** | Verify app handles internet disconnection gracefully without crashing |
| **Module / Req** | Offline State Handling / REQ-APP-05 |
| **Priority** | Medium |
| **Preconditions** | Phone Wi-Fi and Cellular data turned off (Airplane mode ON). |
| **Test Data** | Airplane mode enabled. |
| **Test Steps** | 1. Enable Airplane mode on phone.<br>2. Open app and attempt to pull-to-refresh event history.<br>3. Observe UI response. |
| **Expected Result** | App shows message/error gracefully without freezing or crashing; cached events remain visible. |
| **Actual Result** | As expected. Friendly offline state handled; no crash. |
| **Status** | **Pass** |
| **Evidence** | `evidence/app_005_offline_handling.png` |

#### `TC-APP-006` – Notification Permission Denied (Negative)
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-APP-006` |
| **Title** | Verify app prompts user when notification permission is rejected on Android 13+ |
| **Module / Req** | Permission Handling / REQ-APP-06 |
| **Priority** | Medium |
| **Preconditions** | Fresh app install on Android 13+. |
| **Test Data** | Tap "Don't allow" when notification permission dialog appears. |
| **Test Steps** | 1. Launch app for first time.<br>2. Deny notification permission.<br>3. Observe app behavior. |
| **Expected Result** | App displays status "Chưa cấp quyền thông báo", allowing user to know why alerts won't be received without crashing. |
| **Actual Result** | Prompt displayed; app continues running smoothly. |
| **Status** | **Pass** |
| **Evidence** | `evidence/app_006_permission_denied.png` |

---

### 2.4 End-to-End Integration Layer (`TC-E2E`)

#### `TC-E2E-001` – Fire Hazard Alert End-to-End Delivery
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-E2E-001` |
| **Title** | Verify end-to-end flow: Flame detected by ESP32 triggers mobile notification within 5 seconds |
| **Module / Req** | End-to-End Safety Flow / REQ-E2E-01 |
| **Priority** | High |
| **Preconditions** | ESP32 running on Wokwi; Backend deployed on Cloud; Mobile App active with registered token. |
| **Test Data** | Flame Sensor triggered on ESP32 (`type: "fire"`, `value: "Phát hiện lửa / ngọn lửa bùng phát"`) |
| **Test Steps** | 1. Activate Flame button in Wokwi simulator at $T_0$.<br>2. Check ESP32 Serial Monitor for HTTP POST dispatch timestamp $T_1$.<br>3. Check Cloud Server logs for event reception & FCM dispatch timestamp $T_2$.<br>4. Record timestamp $T_3$ when mobile phone receives notification pop-up. |
| **Expected Result** | Notification arrives on mobile phone with Title "CẢNH BÁO CHÁY!", body "Phát hiện lửa". Total latency $(T_3 - T_0)$ is under 5 seconds. |
| **Actual Result** | Mobile received push alert in 2.3 seconds total latency. Event logged in database. |
| **Status** | **Pass** |
| **Evidence** | `evidence/e2e_001_fire_flow.mp4` |

#### `TC-E2E-002` – Intruder Motion Alert End-to-End Delivery
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-E2E-002` |
| **Title** | Verify end-to-end flow: Motion detected by PIR sensor triggers immediate phone notification |
| **Module / Req** | End-to-End Security Flow / REQ-E2E-02 |
| **Priority** | High |
| **Preconditions** | All components online; Phone screen locked. |
| **Test Data** | PIR sensor triggered (`type: "intruder"`, `value: "Phát hiện chuyển động lạ tại phòng khách"`) |
| **Test Steps** | 1. Trigger motion sensor on Wokwi.<br>2. Observe locked phone display. |
| **Expected Result** | Phone screen wakes up or displays lock-screen notification "Có người lạ! - Phát hiện chuyển động trong nhà". |
| **Actual Result** | Lock-screen notification delivered in 2.1 seconds. |
| **Status** | **Pass** |
| **Evidence** | `evidence/e2e_002_intruder_flow.mp4` |

#### `TC-E2E-003` – Gas Leak Alarm & History Sync Flow
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-E2E-003` |
| **Title** | Verify gas leak triggers notification and updates App history upon opening |
| **Module / Req** | Data Synchronization Flow / REQ-E2E-03 |
| **Priority** | High |
| **Preconditions** | ESP32, Backend, and Mobile App configured. |
| **Test Data** | Gas sensor reading: 2500 ppm |
| **Test Steps** | 1. Trigger gas leak alert from ESP32.<br>2. Wait for push notification on phone.<br>3. Tap notification to open app history screen. |
| **Expected Result** | Push notification is received. Tapping notification opens app directly showing the new "Rò rỉ khí gas! (Khí gas nồng độ cao: 2500 ppm)" event at the top of the list. |
| **Actual Result** | Direct navigation opened the app with new item visible. |
| **Status** | **Pass** |
| **Evidence** | `evidence/e2e_003_gas_sync.mp4` |

#### `TC-E2E-004` – Anti-Spam End-to-End Suppression Test
| Field | Content |
| :--- | :--- |
| **Test Case ID** | `TC-E2E-004` |
| **Title** | Verify continuous sensor triggers do not flood user with excessive push notifications |
| **Module / Req** | Anti-Spam End-to-End Flow / REQ-E2E-04 |
| **Priority** | Medium |
| **Preconditions** | Backend cooldown configured to 30 seconds. |
| **Test Data** | Continuous high temperature (45°C) reported every 3 seconds for 15 seconds (5 calls). |
| **Test Steps** | 1. ESP32 sends 5 consecutive alerts spaced 3 seconds apart.<br>2. Count number of notifications received on mobile device. |
| **Expected Result** | Only 1 push notification is received on mobile phone. Subsequent 4 calls are blocked by backend with HTTP 429 and ignored. |
| **Actual Result** | Exactly 1 notification received. Phone did not spam-vibrate. |
| **Status** | **Pass** |
| **Evidence** | `evidence/e2e_004_antispam_flow.png` |

---

## 3. Bug Reports (Báo cáo lỗi mẫu theo tiêu chuẩn)

### Bug Report 1: `BUG-001`
| Field | Content |
| :--- | :--- |
| **Bug ID** | `BUG-001` |
| **Title** | App crashes on launch if notification permission is rejected on Android 13 |
| **Related Test Case** | `TC-APP-006` |
| **Environment** | Android 13 (API 33), Emulator Pixel 6, Flutter build v1.0.0 |
| **Severity / Priority** | **Major** / High |
| **Steps to Reproduce** | 1. Perform clean install of mobile app on Android 13 device.<br>2. Open app.<br>3. Tap "Don't allow" on OS permission prompt. |
| **Expected Result** | App should handle denial gracefully and continue to main screen with a warning banner. |
| **Actual Result** | App encountered unhandled exception `PlatformException(permission_denied)` and crashed immediately. |
| **Evidence** | `logs/logcat_crash_permission.txt` |
| **Status** | **Fixed** (Handled try-catch around permission request block). |

### Bug Report 2: `BUG-002`
| Field | Content |
| :--- | :--- |
| **Bug ID** | `BUG-002` |
| **Title** | ESP32 watchdog reset when backend takes longer than 5 seconds to reply |
| **Related Test Case** | `TC-FW-005` |
| **Environment** | ESP32 DevKit v1, Wokwi Simulator, Arduino core 2.0.11 |
| **Severity / Priority** | **Major** / High |
| **Steps to Reproduce** | 1. Introduce artificial delay of 8s on `/api/sensor-events`.<br>2. Trigger sensor alert from ESP32. |
| **Expected Result** | ESP32 HTTP client times out at configured timeout (e.g. 4s) and returns error code. |
| **Actual Result** | ESP32 blocked indefinitely in `http.POST()`, triggering hardware watchdog timer (WDT) reboot. |
| **Evidence** | `logs/esp32_wdt_panic.log` |
| **Status** | **Fixed** (Configured `http.setTimeout(4000)` explicitly). |

---

## 4. Test Summary Report (Báo cáo tổng kết kiểm thử)

### 4.1 Thông tin chung
- **Tên dự án:** Smart Home IoT Mobile Notification System
- **Nhóm thực hiện:** Nhóm phát triển Mobile & IoT – Đại học Đông Á
- **Thời gian kiểm thử:** 2026-11-20 đến 2026-11-27
- **Phiên bản:** Firmware v1.0, Backend v1.0, Mobile App v1.0 (Flutter)

### 4.2 Bảng thống kê kết quả kiểm thử (Test Execution Statistics)
| Module / Layer | Total TCs | Passed | Failed | Blocked | Pass Rate (%) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Embedded / Firmware (`TC-FW`)** | 5 | 5 | 0 | 0 | 100% |
| **Backend API (`TC-API`)** | 6 | 6 | 0 | 0 | 100% |
| **Mobile App (`TC-APP`)** | 6 | 6 | 0 | 0 | 100% |
| **End-to-End (`TC-E2E`)** | 4 | 4 | 0 | 0 | 100% |
| **TỔNG CỘNG** | **21** | **21** | **0** | **0** | **100%** |

$$\text{Pass Rate} = \frac{21}{21} \times 100\% = 100\%$$

### 4.3 Thống kê lỗi theo mức độ (Defect Severity Summary)
| Severity | Found | Fixed | Open | Ghi chú |
| :--- | :---: | :---: | :---: | :--- |
| **Critical** | 0 | 0 | 0 | Không có lỗi nghiêm trọng ảnh hưởng đến hệ thống |
| **Major** | 2 | 2 | 0 | Đã khắc phục lỗi crash Android 13 & watchdog timeout ESP32 |
| **Minor** | 1 | 1 | 0 | Format lại timestamp giờ Việt Nam (UTC+7) |
| **Trivial** | 0 | 0 | 0 | Giao diện đã chuẩn hóa tiếng Việt / tiếng Anh |

### 4.4 Kết luận & Nghiệm thu
- **Tiêu chuẩn nghiệm thu:**
  - 100% test case mức High đã thực thi và Pass.
  - Tỷ lệ Pass trên toàn hệ thống đạt 100% (vượt tiêu chí tối thiểu 90%).
  - 0 lỗi Critical và 0 lỗi Major tồn đọng.
  - Luồng E2E vận hành trơn tru: Độ trễ trung bình từ khi kích hoạt cảm biến tới khi điện thoại nhận chuông cảnh báo đạt **2.1s - 2.8s** (dưới ngưỡng yêu cầu 5s).
- **Kết luận:** Hệ thống đủ điều kiện nghiệm thu và đáp ứng toàn diện yêu cầu đồ án cuối kỳ.
