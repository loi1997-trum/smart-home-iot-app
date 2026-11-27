import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

// Cấu hình Local Notifications plugin để hiển thị khi app đang mở (Foreground)
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

const AndroidNotificationChannel channel = AndroidNotificationChannel(
  'smarthome_alerts_channel', // id
  'Smart Home Alerts', // title
  description: 'Emergency and status notifications for Smart Home',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

// Xử lý thông báo khi app đang ở background / terminated
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("Handling background message: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  } catch (e) {
    print("Firebase init note: $e");
  }

  runApp(const SmartHomeApp());
}

class SmartHomeApp extends StatelessWidget {
  const SmartHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Home IoT',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Mặc định URL: Khi test Web/Windows/Render dùng localhost:3000 hoặc Render URL, máy ảo Android dùng 10.0.2.2
  String _backendUrl = "http://localhost:3000";
  String? _fcmToken;
  List<dynamic> _events = [];
  bool _isLoading = false;
  String _statusMessage = "Đang khởi tạo...";

  @override
  void initState() {
    super.initState();
    _initFCM();
    _fetchEvents();
  }

  // Khởi tạo FCM và đăng ký Token với Server
  Future<void> _initFCM() async {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      setState(() {
        _statusMessage = "Chế độ Web/Windows (Sẵn sàng nhận dữ liệu từ Server)";
      });
      return;
    }
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;

      // Xin quyền thông báo (bắt buộc từ Android 13+)
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        String? token = await messaging.getToken();
        setState(() {
          _fcmToken = token;
          _statusMessage = "FCM đã sẵn sàng";
        });
        print("FCM Token: $token");

        if (token != null) {
          await _registerTokenToServer(token);
        }
      } else {
        setState(() {
          _statusMessage = "Chưa cấp quyền thông báo";
        });
      }

      // 1. Khi nhận thông báo lúc app đang mở (Foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        RemoteNotification? notification = message.notification;
        if (notification != null) {
          // Hiện Local Notification
          flutterLocalNotificationsPlugin.show(
            notification.hashCode,
            notification.title,
            notification.body,
            NotificationDetails(
              android: AndroidNotificationDetails(
                channel.id,
                channel.name,
                channelDescription: channel.description,
                icon: '@mipmap/ic_launcher',
                color: Colors.red,
                importance: Importance.max,
                priority: Priority.high,
                playSound: true,
              ),
            ),
          );

          // Hiện Popup cảnh báo khẩn cấp ngay trên màn hình
          _showEmergencyDialog(notification.title ?? "CẢNH BÁO", notification.body ?? "");

          // Cập nhật lại danh sách cảnh báo
          _fetchEvents();
        }
      });

      // 2. Khi người dùng bấm vào thông báo từ thanh Notification Drawer
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _fetchEvents();
      });
    } catch (e) {
      setState(() {
        _statusMessage = "Lỗi FCM: $e";
      });
    }
  }

  void _showEmergencyDialog(String title, String body) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.red.shade50,
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 48),
        title: Text(
          title,
          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
        ),
        content: Text(body, style: const TextStyle(fontSize: 16)),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ĐÃ XÁC NHẬN'),
          ),
        ],
      ),
    );
  }

  // Gửi token lên Node.js Server
  Future<void> _registerTokenToServer(String token) async {
    try {
      final response = await http.post(
        Uri.parse('$_backendUrl/api/devices/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'fcmToken': token}),
      );
      if (response.statusCode == 200) {
        print("Đã đăng ký FCM Token lên Server thành công!");
      }
    } catch (e) {
      print("Lỗi gửi Token lên Server: $e");
    }
  }

  // Lấy lịch sử cảnh báo từ Server
  Future<void> _fetchEvents() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse('$_backendUrl/api/events?limit=30'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _events = data;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // Hộp thoại đổi URL Server
  void _openSettingsDialog() {
    final controller = TextEditingController(text: _backendUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấu hình Server NodeJS'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập URL Server backend (Cloud Render hoặc Local):',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'https://xxx.onrender.com',
                labelText: 'Backend URL',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _backendUrl = controller.text.trim();
              });
              Navigator.pop(ctx);
              if (_fcmToken != null) {
                _registerTokenToServer(_fcmToken!);
              }
              _fetchEvents();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  Color _getBadgeColor(String type) {
    switch (type) {
      case 'fire':
        return Colors.red.shade700;
      case 'gas':
        return Colors.deepOrange;
      case 'intruder':
        return Colors.purple.shade700;
      case 'temp_high':
        return Colors.amber.shade800;
      case 'temp_low':
        return Colors.blue.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  IconData _getEventIcon(String type) {
    switch (type) {
      case 'fire':
        return Icons.local_fire_department;
      case 'gas':
        return Icons.warning_amber_rounded;
      case 'intruder':
        return Icons.person_alert;
      case 'temp_high':
        return Icons.thermostat;
      case 'temp_low':
        return Icons.ac_unit;
      default:
        return Icons.notifications;
    }
  }

  String _formatDateTime(String? dateStr) {
    if (dateStr == null) return '';
    try {
      DateTime dt = DateTime.parse(dateStr).toLocal();
      return DateFormat('HH:mm:ss - dd/MM/yyyy').format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Smart Home Monitor', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openSettingsDialog,
            tooltip: 'Cài đặt URL Server',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchEvents,
            tooltip: 'Làm mới',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchEvents,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thẻ trạng thái kết nối
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        _fcmToken != null ? Icons.cloud_done : Icons.cloud_off,
                        color: _fcmToken != null ? Colors.green : Colors.red,
                        size: 36,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Trạng thái Push Notification",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _statusMessage,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Server: $_backendUrl",
                              style: TextStyle(fontSize: 11, color: Colors.indigo.shade600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Bảng điều hướng nhanh trạng thái nhà
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.security, color: Colors.green.shade700),
                          const SizedBox(width: 8),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Hệ thống', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              Text('ĐANG BẬT', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.sensors, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cảm biến', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              Text('4 Cảm biến', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Danh sách sự kiện cảnh báo
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Lịch sử cảnh báo khẩn cấp",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  if (_isLoading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                ],
              ),
              const SizedBox(height: 12),

              if (_events.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  alignment: Alignment.center,
                  child: Column(
                    children: [
                      Icon(Icons.shield_outlined, size: 56, color: Colors.green.shade400),
                      const SizedBox(height: 10),
                      const Text(
                        "Chưa có cảnh báo nào, ngôi nhà đang an toàn!",
                        style: TextStyle(color: Colors.grey, fontSize: 15),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _events.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = _events[index];
                    final type = item['type'] ?? 'unknown';
                    final value = item['value'] ?? '';
                    final time = _formatDateTime(item['createdAt']);
                    final deviceId = item['deviceId'] ?? 'ESP32';
                    final color = _getBadgeColor(type);

                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color.withOpacity(0.15),
                          child: Icon(_getEventIcon(type), color: color),
                        ),
                        title: Text(
                          value.toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("Thiết bị: $deviceId", style: const TextStyle(fontSize: 12)),
                              Text(time, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
