import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/flight_model.dart';

class AmadeusService {
  static String get _clientId => dotenv.env['AMADEUS_API_KEY'] ?? '';
  static String get _clientSecret => dotenv.env['AMADEUS_API_SECRET'] ?? '';
  static String get _baseUrl => dotenv.env['AMADEUS_BASE_URL'] ?? 'https://api.amadeus.com';
  
  String? _accessToken;
  DateTime? _tokenExpiration;

  Future<void> _authenticate() async {
    if (_accessToken != null && _tokenExpiration != null && DateTime.now().isBefore(_tokenExpiration!)) {
      return;
    }

    final response = await http.post(
      Uri.parse('$_baseUrl/v1/security/oauth2/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'client_credentials',
        'client_id': _clientId,
        'client_secret': _clientSecret,
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      _accessToken = data['access_token'];
      _tokenExpiration = DateTime.now().add(Duration(seconds: data['expires_in']));
    } else {
      throw Exception('Failed to authenticate with Amadeus API: ${response.statusCode} ${response.body}');
    }
  }

  Future<List<FlightOffer>> searchFlights({
    required String origin,
    required String destination,
    required String departureDate,
    String? returnDate,
    int adults = 1,
    String? travelClass,
    int max = 10,
    bool nonStop = false,
    String? currencyCode,
  }) async {
    await _authenticate();

    final queryParameters = {
      'originLocationCode': origin,
      'destinationLocationCode': destination,
      'departureDate': departureDate,
      'adults': adults.toString(),
      'max': max.toString(),
      'nonStop': nonStop.toString(),
    };

    if (returnDate != null) {
      queryParameters['returnDate'] = returnDate;
    }
    
    if (travelClass != null) {
      queryParameters['travelClass'] = travelClass;
    }

    if (currencyCode != null) {
      queryParameters['currencyCode'] = currencyCode;
    }

    final uri = Uri.parse('$_baseUrl/v2/shopping/flight-offers').replace(queryParameters: queryParameters);

    int retries = 3;
    while (retries > 0) {
      try {
        final response = await http.get(
          uri,
          headers: {'Authorization': 'Bearer $_accessToken'},
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final List<dynamic> offers = data['data'];
          return offers.map((json) => FlightOffer.fromJson(json)).toList();
        } else if (response.statusCode >= 500) {
          // Server error, retry
          retries--;
          if (retries == 0) {
            throw Exception('Failed to load flight offers: ${response.body}');
          }
          await Future.delayed(const Duration(seconds: 1));
        } else {
          // Client error (4xx), do not retry
          debugPrint('Amadeus Client Error (${response.statusCode}): ${response.body}');
          throw Exception('Failed to load flight offers: ${response.body}');
        }
      } catch (e) {
        debugPrint('Amadeus Request Exception: $e');
        if (retries == 1) {
          rethrow; // Last retry failed
        }
        retries--;
        await Future.delayed(const Duration(seconds: 1));
      }
    }
    return []; // Should not be reached
  }

  Future<List<Map<String, String>>> searchLocations(String keyword) async {
    await _authenticate();

    final uri = Uri.parse('$_baseUrl/v1/reference-data/locations').replace(queryParameters: {
      'subType': 'CITY,AIRPORT',
      'keyword': keyword,
      'page[limit]': '10',
    });

    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $_accessToken'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List<dynamic> locations = data['data'];
      return locations.map<Map<String, String>>((loc) {
        return {
          'iataCode': loc['iataCode'],
          'name': loc['name'],
          'detailedName': loc['detailedName'] ?? loc['name'],
          'subType': loc['subType'],
        };
      }).toList();
    } else {
      // If search fails, return empty list instead of throwing to avoid breaking UI
      debugPrint('Location search failed: ${response.body}');
      return [];
    }
  }

  Future<Map<String, Map<String, double>>> getCheapestDates({
    required String origin,
    required String destination,
    required DateTime centerDate,
    DateTime? returnDate,
    String? travelClass,
    String? currencyCode,
    Function(String key, String travelClass, double price)? onPriceFound,
  }) async {
    // We skip the flight-dates API because it typically only returns the cheapest price (Economy)
    // and we need both Economy and Business prices for the grid display.
    // Directly using manual search ensures we get data for both classes.
    return await _fetchManualPrices(
      origin: origin,
      destination: destination,
      centerDate: centerDate,
      returnDate: returnDate,
      currencyCode: currencyCode,
      onPriceFound: onPriceFound,
    );
  }

  // Fallback method: Manually fetch prices for surrounding dates using flight-offers
  // This ensures we have REAL data even if the analytics API is empty for this route
  Future<Map<String, Map<String, double>>> _fetchManualPrices({
    required String origin,
    required String destination,
    required DateTime centerDate,
    DateTime? returnDate,
    String? currencyCode,
    Function(String key, String travelClass, double price)? onPriceFound,
  }) async {
    final Map<String, Map<String, double>> prices = {};
    final List<Future> futures = [];

    // Increase range to fill the grid
    // For 7x7 grid, we need +/- 3 days
    final int range = 3;
    
    int requestCount = 0;

    for (int i = -range; i <= range; i++) {
      final depDate = centerDate.add(Duration(days: i));
      final depDateStr = depDate.toIso8601String().split('T')[0];

      if (returnDate != null) {
        for (int j = -range; j <= range; j++) {
          final retDate = returnDate.add(Duration(days: j));
          if (retDate.isBefore(depDate)) {
            continue;
          }
          
          // SKIP CENTER DATE: We already have this from the main search
          if (i == 0 && j == 0) {
            continue;
          }
          
          final retDateStr = retDate.toIso8601String().split('T')[0];
          final key = "$depDateStr:$retDateStr";
          
          requestCount++;
          // Stagger requests to avoid rate limits (100ms spacing)
          final delayMs = requestCount * 100;
          
          // Fetch Economy
          futures.add(Future.delayed(Duration(milliseconds: delayMs), () {
            return _getLowestPrice(
              origin: origin,
              destination: destination,
              departureDate: depDateStr,
              returnDate: retDateStr,
              travelClass: 'ECONOMY',
              currencyCode: currencyCode,
            ).then((price) {
              if (price != null) {
                prices.putIfAbsent(key, () => {})['ECONOMY'] = price;
                if (onPriceFound != null) {
                  onPriceFound(key, 'ECONOMY', price);
                }
              }
            });
          }));

          // Fetch Premium Economy
          futures.add(Future.delayed(Duration(milliseconds: delayMs + 40), () {
            return _getLowestPrice(
              origin: origin,
              destination: destination,
              departureDate: depDateStr,
              returnDate: retDateStr,
              travelClass: 'PREMIUM_ECONOMY',
              currencyCode: currencyCode,
            ).then((price) {
              if (price != null) {
                prices.putIfAbsent(key, () => {})['PREMIUM_ECONOMY'] = price;
                if (onPriceFound != null) {
                  onPriceFound(key, 'PREMIUM_ECONOMY', price);
                }
              }
            });
          }));

          // Fetch Business
          futures.add(Future.delayed(Duration(milliseconds: delayMs + 80), () {
            return _getLowestPrice(
              origin: origin,
              destination: destination,
              departureDate: depDateStr,
              returnDate: retDateStr,
              travelClass: 'BUSINESS',
              currencyCode: currencyCode,
            ).then((price) {
              if (price != null) {
                prices.putIfAbsent(key, () => {})['BUSINESS'] = price;
                if (onPriceFound != null) {
                  onPriceFound(key, 'BUSINESS', price);
                }
              }
            });
          }));
        }
      } else {
        // SKIP CENTER DATE: We already have this from the main search
        if (i == 0) {
          continue;
        }
        
        requestCount++;
        final delayMs = requestCount * 300;
        
        // Fetch Economy
        futures.add(Future.delayed(Duration(milliseconds: delayMs), () {
          return _getLowestPrice(
            origin: origin,
            destination: destination,
            departureDate: depDateStr,
            travelClass: 'ECONOMY',
            currencyCode: currencyCode,
          ).then((price) {
            if (price != null) {
              prices.putIfAbsent(depDateStr, () => {})['ECONOMY'] = price;
              if (onPriceFound != null) {
                onPriceFound(depDateStr, 'ECONOMY', price);
              }
            }
          });
        }));

        // Fetch Premium Economy
        futures.add(Future.delayed(Duration(milliseconds: delayMs + 100), () {
          return _getLowestPrice(
            origin: origin,
            destination: destination,
            departureDate: depDateStr,
            travelClass: 'PREMIUM_ECONOMY',
            currencyCode: currencyCode,
          ).then((price) {
            if (price != null) {
              prices.putIfAbsent(depDateStr, () => {})['PREMIUM_ECONOMY'] = price;
              if (onPriceFound != null) {
                onPriceFound(depDateStr, 'PREMIUM_ECONOMY', price);
              }
            }
          });
        }));

        // Fetch Business
        futures.add(Future.delayed(Duration(milliseconds: delayMs + 200), () {
          return _getLowestPrice(
            origin: origin,
            destination: destination,
            departureDate: depDateStr,
            travelClass: 'BUSINESS',
            currencyCode: currencyCode,
          ).then((price) {
            if (price != null) {
              prices.putIfAbsent(depDateStr, () => {})['BUSINESS'] = price;
              if (onPriceFound != null) {
                onPriceFound(depDateStr, 'BUSINESS', price);
              }
            }
          });
        }));
      }
    }

    await Future.wait(futures);
    return prices;
  }

  Future<double?> _getLowestPrice({
    required String origin,
    required String destination,
    required String departureDate,
    String? returnDate,
    String? travelClass,
    String? currencyCode,
  }) async {
    try {
      // Use a small max to save bandwidth, we just want the cheapest
      final offers = await searchFlights(
        origin: origin,
        destination: destination,
        departureDate: departureDate,
        returnDate: returnDate,
        travelClass: travelClass,
        max: 1, 
        currencyCode: currencyCode,
        nonStop: false, // Always check all for grid
      );
      if (offers.isNotEmpty) {
        return double.tryParse(offers.first.price.displayTotal);
      }
    } catch (e) {
      // Ignore individual failures
    }
    return null;
  }
}
