
import 'package:flutter/foundation.dart';

void main() {
  final origin = 'BOM';
  final destination = 'LHR';
  final date = '2025-12-25';
  
  final url = 'https://www.airindia.com/in/en/book/search-flights.html?tripType=O&origin=$origin&destination=$destination&departureDate=$date&cabinClass=Business';
  
  debugPrint('Generated URL: $url');
}
