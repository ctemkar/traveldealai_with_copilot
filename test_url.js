
const origin = 'BOM';
const destination = 'LHR';
const date = '2025-12-25';

const url = `https://www.airindia.com/in/en/book/search-flights.html?tripType=O&origin=${origin}&destination=${destination}&departureDate=${date}&cabinClass=Business`;

console.log('Generated URL:', url);
