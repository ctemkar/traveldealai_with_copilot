const { Kafka } = require('kafkajs');
require('dotenv').config();

const kafka = new Kafka({
  clientId: 'travel-deal-ai',
  brokers: [process.env.CONFLUENT_BOOTSTRAP_SERVER],
  ssl: true,
  sasl: {
    mechanism: 'plain',
    username: process.env.CONFLUENT_API_KEY,
    password: process.env.CONFLUENT_API_SECRET,
  },
});

const producer = kafka.producer();
const consumer = kafka.consumer({ groupId: 'travel-deal-ai-group' });

let isProducerConnected = false;

async function publishPriceUpdate(event) {
  if (!process.env.CONFLUENT_BOOTSTRAP_SERVER || process.env.CONFLUENT_BOOTSTRAP_SERVER.includes('your_')) {
    console.warn('Kafka not configured. Skipping publish.');
    return;
  }
  if (!isProducerConnected) {
    await producer.connect();
    isProducerConnected = true;
  }
  await producer.send({
    topic: 'flight_price_updates',
    messages: [
      { value: JSON.stringify(event) },
    ],
  });
}

module.exports = { publishPriceUpdate, consumer };
