import React, { useEffect, useState } from 'react';
import {
  StyleSheet,
  Text,
  View,
  FlatList,
  TouchableOpacity,
  Alert,
  StatusBar,
  SafeAreaView,
  ActivityIndicator,
  RefreshControl,
} from 'react-native';
import messaging from '@react-native-firebase/messaging';

// Đổi thành URL Server Backend của bạn khi deploy (Render / Cloud)
const BACKEND_URL = 'https://YOUR_BACKEND_URL.onrender.com';

export default function App() {
  const [token, setToken] = useState(null);
  const [events, setEvents] = useState([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    initFCM();
    fetchEvents();
  }, []);

  // 1. Xin quyền & Lấy FCM Device Token
  const initFCM = async () => {
    try {
      const authStatus = await messaging().requestPermission();
      const enabled =
        authStatus === messaging.AuthorizationStatus.AUTHORIZED ||
        authStatus === messaging.AuthorizationStatus.PROVISIONAL;

      if (enabled) {
        const fcmToken = await messaging().getToken();
        setToken(fcmToken);
        console.log('FCM Token:', fcmToken);
        registerTokenToServer(fcmToken);
      }

      // Xử lý khi app đang mở (Foreground)
      const unsubscribe = messaging().onMessage(async remoteMessage => {
        Alert.alert(
          remoteMessage.notification?.title || 'Cảnh báo Smart Home',
          remoteMessage.notification?.body || 'Có sự kiện mới phát hiện!',
        );
        fetchEvents();
      });

      return unsubscribe;
    } catch (err) {
      console.log('FCM error:', err);
    }
  };

  // 2. Đăng ký Token với Server NodeJS
  const registerTokenToServer = async fcmToken => {
    try {
      await fetch(`${BACKEND_URL}/api/devices/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ fcmToken }),
      });
      console.log('Token registered to backend successfully');
    } catch (e) {
      console.log('Register error:', e);
    }
  };

  // 3. Lấy danh sách sự kiện cảnh báo
  const fetchEvents = async () => {
    setLoading(true);
    try {
      const res = await fetch(`${BACKEND_URL}/api/events?limit=25`);
      const data = await res.json();
      setEvents(data);
    } catch (e) {
      console.log('Fetch events error:', e);
    } finally {
      setLoading(false);
    }
  };

  const getBadgeColor = type => {
    switch (type) {
      case 'fire': return '#d32f2f';
      case 'gas': return '#f57c00';
      case 'intruder': return '#7b1fa2';
      case 'temp_high': return '#fbc02d';
      case 'temp_low': return '#1976d2';
      default: return '#757575';
    }
  };

  const renderItem = ({ item }) => (
    <View style={styles.card}>
      <View style={[styles.badge, { backgroundColor: getBadgeColor(item.type) }]}>
        <Text style={styles.badgeText}>{item.type?.toUpperCase()}</Text>
      </View>
      <Text style={styles.cardValue}>{item.value}</Text>
      <View style={styles.cardFooter}>
        <Text style={styles.deviceText}>Device: {item.deviceId}</Text>
        <Text style={styles.timeText}>{new Date(item.createdAt).toLocaleTimeString()}</Text>
      </View>
    </View>
  );

  return (
    <SafeAreaView style={styles.container}>
      <StatusBar barStyle="light-content" backgroundColor="#1e3a8a" />
      <View style={styles.header}>
        <Text style={styles.headerTitle}>Smart Home Monitor</Text>
        <Text style={styles.headerSubtitle}>
          {token ? '🟢 FCM Push Connected' : '🔴 Connecting FCM...'}
        </Text>
      </View>

      <FlatList
        data={events}
        keyExtractor={(item, index) => index.toString()}
        renderItem={renderItem}
        contentContainerStyle={styles.list}
        refreshControl={<RefreshControl refreshing={loading} onRefresh={fetchEvents} />}
        ListEmptyComponent={
          <View style={styles.emptyContainer}>
            <Text style={styles.emptyText}>Chưa có cảnh báo nào. Ngôi nhà đang an toàn!</Text>
          </View>
        }
      />
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#f3f4f6' },
  header: { backgroundColor: '#1e3a8a', padding: 20 },
  headerTitle: { color: '#ffffff', fontSize: 20, fontWeight: 'bold' },
  headerSubtitle: { color: '#93c5fd', fontSize: 13, marginTop: 4 },
  list: { padding: 16 },
  card: {
    backgroundColor: '#ffffff',
    borderRadius: 10,
    padding: 14,
    marginBottom: 12,
    elevation: 2,
  },
  badge: {
    alignSelf: 'flex-start',
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: 6,
    marginBottom: 6,
  },
  badgeText: { color: '#fff', fontSize: 11, fontWeight: 'bold' },
  cardValue: { fontSize: 15, fontWeight: '600', color: '#1f2937' },
  cardFooter: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    marginTop: 8,
    borderTopWidth: 0.5,
    borderTopColor: '#e5e7eb',
    paddingTop: 6,
  },
  deviceText: { fontSize: 12, color: '#6b7280' },
  timeText: { fontSize: 12, color: '#9ca3af' },
  emptyContainer: { alignItems: 'center', marginTop: 50 },
  emptyText: { color: '#9ca3af', fontSize: 14 },
});
