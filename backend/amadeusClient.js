const Amadeus = require('amadeus');
require('dotenv').config();

const amadeus = new Amadeus({
  clientId: process.env.AMADEUS_CLIENT_ID,
  clientSecret: process.env.AMADEUS_CLIENT_SECRET,
  // Use production flag instead of hostname for better SDK compatibility
  production: process.env.AMADEUS_BASE_URL ? !process.env.AMADEUS_BASE_URL.includes('test') : false
});

async function searchFlights({ origin, destination, departureDate, returnDate, adults = 1, travelClass, max = 10, nonStop = false, currencyCode }) {
  console.log('Amadeus Search Params:', { origin, destination, departureDate, returnDate, travelClass, nonStop });
  try {
    const params = {
      originLocationCode: origin,
      destinationLocationCode: destination,
      departureDate: departureDate,
      adults: parseInt(adults),
      max: parseInt(max),
      nonStop: nonStop === 'true' || nonStop === true,
    };

    if (returnDate) params.returnDate = returnDate;
    if (travelClass) params.travelClass = travelClass;
    if (currencyCode) params.currencyCode = currencyCode;

    const response = await amadeus.shopping.flightOffersSearch.get(params);
    return response.data;
  } catch (error) {
    console.error('Amadeus Search Error:', error);
    throw error;
  }
}

module.exports = { searchFlights };
