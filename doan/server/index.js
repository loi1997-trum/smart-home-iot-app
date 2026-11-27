require("dotenv").config();
const express = require("express");
const cors = require("cors");
const { initializeApp, cert } = require("firebase-admin/app");
const { getMessaging } = require("firebase-admin/messaging");

const serviceAccount = process.env.FIREBASE_SERVICE_ACCOUNT
  ? JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)
  : require("./serviceAccountKey.json");
initializeApp({ credential: cert(serviceAccount) });

const app = express();
app.use(cors());
app.use(express.json());

const tokens = new Set();   // FCM token của các thiết bị
const events = [];          // lịch sử cảnh báo
const lastSent = {};        // chống spam
const COOLDOWN_MS = 30000;

const MESSAGES = {
  temp_high: { title: "Nhiệt độ cao", body: "Nhiệt độ vượt ngưỡng cho phép" },
  temp_low:  { title: "Nhiệt độ thấp", body: "Nhiệt độ xuống dưới ngưỡng" },
  intruder:  { title: "Có người lạ!", body: "Phát hiện chuyển động trong nhà" },
  fire:      { title: "CẢNH BÁO CHÁY!", body: "Phát hiện lửa" },
  gas:       { title: "Rò rỉ khí gas!", body: "Nồng độ khí gas vượt ngưỡng" },
};

function auth(req, res, next) {
  if (req.headers["x-api-key"] !== process.env.API_KEY)
    return res.status(401).json({ error: "unauthorized" });
  next();
}

async function sendToAll(title, body, data = {}) {
  if (tokens.size === 0) return 0;
  const list = [...tokens];
  const res = await getMessaging().sendEachForMulticast({
    tokens: list,
    notification: { title, body },
    data,
    android: { priority: "high" },
  });
  res.responses.forEach((r, i) => {
    if (!r.success) tokens.delete(list[i]);
  });
  return res.successCount;
}

app.get("/health", (req, res) => res.json({ status: "ok" }));

app.post("/api/devices/register", (req, res) => {
  const { fcmToken } = req.body;
  if (!fcmToken) return res.status(400).json({ error: "missing fcmToken" });
  tokens.add(fcmToken);
  res.json({ success: true });
});

app.post("/api/notify", auth, async (req, res) => {
  const { title, body } = req.body;
  if (!title || !body) return res.status(400).json({ error: "missing title/body" });
  const sent = await sendToAll(title, body);
  res.json({ success: true, sent });
});

app.post("/api/sensor-events", auth, async (req, res) => {
  const { deviceId, type, value } = req.body;
  const msg = MESSAGES[type];
  if (!deviceId || !msg) return res.status(400).json({ error: "invalid data" });

  const key = deviceId + ":" + type;
  if (Date.now() - (lastSent[key] || 0) < COOLDOWN_MS)
    return res.status(429).json({ error: "cooldown" });
  lastSent[key] = Date.now();

  events.unshift({ deviceId, type, value, createdAt: new Date().toISOString() });
  if (events.length > 200) events.pop();

  const sent = await sendToAll(msg.title, `${msg.body} (${value})`, { type });
  res.json({ success: true, notified: sent > 0 });
});

app.get("/api/events", (req, res) => {
  res.json(events.slice(0, Number(req.query.limit) || 50));
});

app.listen(process.env.PORT || 3000, () => console.log("Server chạy"));