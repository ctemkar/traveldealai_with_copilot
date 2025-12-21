import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/flight_model.dart';

class BackendService {
  static String get _baseUrl => dotenv.env['BACKEND_BASE_URL'] ?? 'http://localhost:3000';

  Future<List<FlightOffer>> initiateSearch({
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
    final queryParameters = {
      'origin': origin,
      'destination': destination,
      'departureDate': departureDate,
      'adults': adults.toString(),
      'max': max.toString(),
      'nonStop': nonStop.toString(),
    };

    if (returnDate != null) queryParameters['returnDate'] = returnDate;
    if (travelClass != null) queryParameters['travelClass'] = travelClass;
    if (currencyCode != null) queryParameters['currencyCode'] = currencyCode;

    final uri = Uri.parse('$_baseUrl/api/search').replace(queryParameters: queryParameters);
    debugPrint('Backend Search URL: $uri');
    
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => FlightOffer.fromJson(json)).toList();
      } else {
        throw Exception('Failed to initiate search: ${response.body}');
      }
    } catch (e) {
      throw Exception('Backend search error: $e');
    }
  }

  Future<List<FlightOffer>> getScoredDeals({
    required String origin,
    required String destination,
    required String date,
  }) async {
    final queryParameters = {
      'origin': origin,
      'destination': destination,
      'date': date,
    };

    final uri = Uri.parse('$_baseUrl/api/deals').replace(queryParameters: queryParameters);
    
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => FlightOffer.fromJson(json)).toList();
      } else {
        throw Exception('Failed to fetch scored deals: ${response.body}');
      }
    } catch (e) {
      throw Exception('Backend deals error: $e');
    }
  }
}
