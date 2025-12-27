const express = require('express');
const cors = require('cors');
const { searchFlights } = require('./amadeusClient');
const { publishPriceUpdate, consumer } = require('./confluentClient');
const { scoreDeal } = require('./geminiClient');
require('dotenv').config();

const app = express();
app.use(cors());
app.use(express.json());

const dealsStore = new Map();

// 1. Search Endpoint: Amadeus -> Confluent -> Return Results
app.get('/api/search', async (req, res) => {
  console.log(`Search request received: ${req.query.origin} -> ${req.query.destination} (${req.query.departureDate}, ${req.query.travelClass})`);
  try {
    const results = await searchFlights(req.query);
    console.log(`Found ${results.length} results for ${req.query.travelClass}`);
    
    // Publish each offer to Confluent in the background
    results.forEach(async (offer) => {
      const event = {
        ...offer,
        searchParams: req.query,
        timestamp: new Date().toISOString()
      };
      publishPriceUpdate(event).catch(err => console.error('Kafka Publish Error:', err));
    });
    
    res.json(results);
  } catch (error) {
    console.error('Search Error:', error);
    res.status(500).json({ 
      error: error.message || 'Unknown search error',
      details: error.description || error.code || null
    });
  }
});

// 2. Scored Deals Endpoint: Read from dealsStore
app.get('/api/deals', (req, res) => {
  const { origin, destination, date } = req.query;
  const key = `${origin}-${destination}-${date}`;
  const deals = dealsStore.get(key) || [];
  res.json(deals);
});

// 3. Confluent Consumer: Confluent -> Gemini -> dealsStore
async function runConsumer() {
  await consumer.connect();
  await consumer.subscribe({ topic: 'flight_price_updates', fromBeginning: false });

  await consumer.run({
    eachMessage: async ({ message }) => {
      const event = JSON.parse(message.value.toString());
      console.log('Processing event for scoring:', event.id);
      
      const scoring = await scoreDeal(event);
      const scoredEvent = { ...event, ...scoring };
      
      const { originLocationCode, destinationLocationCode } = event.itineraries[0].segments[0].departure;
      const date = event.itineraries[0].segments[0].departure.at.split('T')[0];
      const key = `${originLocationCode}-${destinationLocationCode}-${date}`;
      
      const currentDeals = dealsStore.get(key) || [];
      currentDeals.push(scoredEvent);
      // Keep only top 10 deals per route/date for simplicity
      dealsStore.set(key, currentDeals.sort((a, b) => b.score - a.score).slice(0, 10));
      
      console.log(`Scored deal for ${key}: ${scoring.label} (${scoring.score})`);
    },
  });
}

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Backend running on port ${PORT}`);
  if (process.env.CONFLUENT_BOOTSTRAP_SERVER && !process.env.CONFLUENT_BOOTSTRAP_SERVER.includes('your_')) {
    runConsumer().catch(err => console.error('Kafka Consumer Error:', err));
  } else {
    console.warn('Kafka not configured. Skipping consumer.');
  }
});
