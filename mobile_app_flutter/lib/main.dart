import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

// Xử lý thông báo khi app đang ở background / terminated trên thiết bị di động
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("Background FCM message: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    } catch (e) {
      print("Firebase init note: $e");
    }
  }

  runApp(const SmartHomeApp());
}

class SmartHomeApp extends StatelessWidget {
  const SmartHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Home Monitor',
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
  // Mặc định URL: Khi test Web/Windows dùng localhost:3000, máy ảo Android dùng 10.0.2.2, deploy dùng Render
  String _backendUrl = "http://localhost:3000";
  String? _fcmToken;
  List<dynamic> _events = [];
  bool _isLoading = false;
  String _statusMessage = "Đang kết nối...";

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
        _statusMessage = "Sẵn sàng (Đang kết nối API $_backendUrl)";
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

      // Khi nhận thông báo lúc app đang mở (Foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        RemoteNotification? notification = message.notification;
        if (notification != null) {
          _showEmergencyDialog(
            notification.title ?? "CẢNH BÁO",
            notification.body ?? "Phát hiện sự cố bất thường!",
          );
          _fetchEvents();
        }
      });

      // Khi người dùng bấm vào thông báo từ thanh hệ thống
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _fetchEvents();
      });
    } catch (e) {
      setState(() {
        _statusMessage = "Thông tin: $e";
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
        title: const Text('Cấu hình Server Backend'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập URL Server (Cloud Render hoặc Local):',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'http://localhost:3000',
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
        return Icons.person_pin_circle;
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
                        Icons.cloud_done,
                        color: Colors.green,
                        size: 36,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Hệ thống Giám sát & Báo động",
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

              // Bảng trạng thái an ninh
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
                              Text('An ninh', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              Text('AN TOÀN', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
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
                              Text('Cảm biến IoT', style: TextStyle(fontSize: 12, color: Colors.grey)),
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
                    "Lịch sử sự kiện khẩn cấp",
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
                        "Chưa có cảnh báo nào. Ngôi nhà đang an toàn!",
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
