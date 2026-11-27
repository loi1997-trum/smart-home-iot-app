
const mqtt = require('mqtt');

// HiveMQ LOCAL tren may Windows
const MQTT_HOST = '127.0.0.1';
const MQTT_PORT = 1883;

const TOPIC = 'esp8266/dht11';
const INTERVAL_MS = 5000;

const client = mqtt.connect(`mqtt://${MQTT_HOST}:${MQTT_PORT}`, {
  clientId: 'node-dht11-local-01',
  clean: true,
  keepalive: 30,
  connectTimeout: 5000,
  reconnectPeriod: 3000
});

let timer = null;

function readSensor() {
  const t = 25 + Math.random() * 10;
  const h = 55 + Math.random() * 25;

  return {
    temperature: t.toFixed(2),
    humidity: h.toFixed(2),
    source: 'nodejs-local'
  };
}

client.on('connect', () => {
  console.log('Da ket noi HiveMQ LOCAL!');
  console.log(`Broker: ${MQTT_HOST}:${MQTT_PORT}`);
  console.log(`Client ID: ${client.options.clientId}`);
  console.log(`Topic: ${TOPIC}`);

  // Dang ky nhan message tren topic
  client.subscribe(TOPIC, { qos: 0 }, (err) => {
    if (err) {
      console.error('Subscribe loi:', err.message);
    } else {
      console.log('Da subscribe:', TOPIC);
    }
  });

  // Tranh tao nhieu timer khi reconnect
  clearInterval(timer);

  timer = setInterval(() => {
    const payload = JSON.stringify(readSensor());

    client.publish(TOPIC, payload, { qos: 0 }, (err) => {
      if (err) {
        console.error('Publish loi:', err.message);
      } else {
        console.log('Da gui:', payload);
      }
    });
  }, INTERVAL_MS);
});

client.on('message', (topic, message) => {
  console.log(`[${topic}] Nhan: ${message.toString()}`);
});

client.on('reconnect', () => {
  console.log('Dang ket noi lai HiveMQ local...');
});

client.on('offline', () => {
  console.log('MQTT client dang offline');
});

client.on('error', (err) => {
  console.error('MQTT loi:', err.message);
});

process.on('SIGINT', () => {
  clearInterval(timer);
  client.end(false, {}, () => {
    console.log('\nDa ngat ket noi MQTT.');
    process.exit(0);
  });
});
