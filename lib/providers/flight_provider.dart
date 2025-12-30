import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/amadeus_service.dart';
import '../services/backend_service.dart';
import '../models/flight_model.dart';

class FlightProvider with ChangeNotifier {
  final AmadeusService _amadeusService = AmadeusService();
  final BackendService _backendService = BackendService();
  
  bool _isLoading = false;
  bool _isGridLoading = false;
  String? _error;
  List<FlightOffer> _flightOffers = [];
  Map<String, Map<String, double>> _flexiblePrices = {};
  String _currency = 'USD';
  
  // One-way hack tracking
  List<FlightOffer> _outboundOneWay = [];
  List<FlightOffer> _returnOneWay = [];
  bool _isCheckingOneWayHacks = false;

  FlightProvider() {
    _loadCurrency();
  }

  bool get isLoading => _isLoading;
  bool get isGridLoading => _isGridLoading;
  String? get error => _error;
  List<FlightOffer> get flightOffers => _flightOffers;
  Map<String, Map<String, double>> get flexiblePrices => _flexiblePrices;
  String get currency => _currency;
  
  // One-way hack getters
  List<FlightOffer> get outboundOneWay => _outboundOneWay;
  List<FlightOffer> get returnOneWay => _returnOneWay;
  bool get isCheckingOneWayHacks => _isCheckingOneWayHacks;

  Future<void> _loadCurrency() async {
    final prefs = await SharedPreferences.getInstance();
    _currency = prefs.getString('selected_currency') ?? 'USD';
    notifyListeners();
  }

  Future<void> setCurrency(String currency) async {
    _currency = currency;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_currency', currency);
    notifyListeners();
  }

  Future<List<Map<String, String>>> searchLocations(String keyword) async {
    return await _amadeusService.searchLocations(keyword);
  }

  Future<void> searchAllClasses({
    required String origin,
    required String destination,
    required DateTime departureDate,
    DateTime? returnDate,
    bool nonStop = false,
  }) async {
    _isLoading = true;
    _isGridLoading = true;
    _error = null;
    _flightOffers = []; // Clear previous results to show loading state
    _flexiblePrices = {}; // Clear grid to show loading state
    notifyListeners();

    try {
      final dateStr = departureDate.toIso8601String().split('T')[0];
      final returnDateStr = returnDate?.toIso8601String().split('T')[0];

      // Run Economy, Premium Economy and Business searches sequentially to avoid rate limits
      List<FlightOffer> ecoOffers = [];
      List<FlightOffer> premOffers = [];
      List<FlightOffer> bizOffers = [];

      // ECONOMY
      try {
        ecoOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: dateStr,
          returnDate: returnDateStr,
          travelClass: 'ECONOMY',
          nonStop: nonStop,
          currencyCode: _currency,
          max: 100,
        );
      } catch (e) {
        debugPrint('Backend Eco search failed, falling back to direct Amadeus: $e');
        try {
          ecoOffers = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: dateStr,
            returnDate: returnDateStr,
            travelClass: 'ECONOMY',
            nonStop: nonStop,
            currencyCode: _currency,
            max: 100,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus Eco search also failed: $ae');
          _error = 'Search failed: $ae';
        }
      }
      _flightOffers = [...ecoOffers];
      notifyListeners();

      await Future.delayed(const Duration(milliseconds: 300));

      // PREMIUM ECONOMY
      try {
        premOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: dateStr,
          returnDate: returnDateStr,
          travelClass: 'PREMIUM_ECONOMY',
          nonStop: nonStop,
          currencyCode: _currency,
          max: 50,
        );
      } catch (e) {
        debugPrint('Backend Prem search failed, falling back to direct Amadeus: $e');
        try {
          premOffers = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: dateStr,
            returnDate: returnDateStr,
            travelClass: 'PREMIUM_ECONOMY',
            nonStop: nonStop,
            currencyCode: _currency,
            max: 50,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus Prem search also failed: $ae');
        }
      }
      _flightOffers = [...ecoOffers, ...premOffers];
      _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
      notifyListeners();

      await Future.delayed(const Duration(milliseconds: 300));

      // BUSINESS
      try {
        bizOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: dateStr,
          returnDate: returnDateStr,
          travelClass: 'BUSINESS',
          nonStop: nonStop,
          currencyCode: _currency,
          max: 100,
        );
      } catch (e) {
        debugPrint('Backend Biz search failed, falling back to direct Amadeus: $e');
        try {
          bizOffers = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: dateStr,
            returnDate: returnDateStr,
            travelClass: 'BUSINESS',
            nonStop: nonStop,
            currencyCode: _currency,
            max: 100,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus Biz search also failed: $ae');
        }
      }
      _flightOffers = [...ecoOffers, ...premOffers, ...bizOffers];
      _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
      
      // SEED GRID WITH CURRENT RESULTS:
      final centerKey = returnDateStr != null ? "$dateStr:$returnDateStr" : dateStr;
      if (ecoOffers.isNotEmpty) {
        _flexiblePrices.putIfAbsent(centerKey, () => {})['ECONOMY'] = double.tryParse(ecoOffers.first.price.displayTotal) ?? 0;
      }
      if (premOffers.isNotEmpty) {
        _flexiblePrices.putIfAbsent(centerKey, () => {})['PREMIUM_ECONOMY'] = double.tryParse(premOffers.first.price.displayTotal) ?? 0;
      }
      if (bizOffers.isNotEmpty) {
        _flexiblePrices.putIfAbsent(centerKey, () => {})['BUSINESS'] = double.tryParse(bizOffers.first.price.displayTotal) ?? 0;
      }
      notifyListeners();

      // After initial results are in, start polling for AI scored deals
      _pollForScoredDeals(origin, destination, dateStr);
      
      debugPrint('AllClasses results: ${ecoOffers.length} Economy, ${premOffers.length} Premium, ${bizOffers.length} Business');

      // SPLIT TICKET LOGIC:
      if (returnDateStr != null) {
        final splitTickets = await _fetchSplitTickets(
          origin: origin,
          destination: destination,
          departureDateStr: dateStr,
          returnDateStr: returnDateStr,
          travelClass: null, // Check both
          nonStop: nonStop,
        );
        _flightOffers.addAll(splitTickets);
        _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
        notifyListeners();
      }

      // Also fetch flexible dates incrementally
      try {
        await _amadeusService.getCheapestDates(
          origin: origin,
          destination: destination,
          centerDate: departureDate,
          returnDate: returnDate,
          travelClass: null, // Fetch all for grid
          currencyCode: _currency,
          onPriceFound: (key, tClass, price) {
            _flexiblePrices.putIfAbsent(key, () => {})[tClass] = price;
            notifyListeners();
          },
        );
      } catch (e) {
        debugPrint('Flexible dates failed: $e');
      } finally {
        _isGridLoading = false;
        notifyListeners();
      }

    } catch (e) {
      debugPrint('Search all classes failed: $e');
      _error = e.toString();
      _flightOffers = [];
    } finally {
      _isLoading = false;
      _isGridLoading = false;
      notifyListeners();
    }
  }

  Future<void> _pollForScoredDeals(String origin, String destination, String date) async {
    // Poll a few times to get the AI scored results
    for (int i = 0; i < 5; i++) {
      await Future.delayed(const Duration(seconds: 3));
      try {
        final scoredDeals = await _backendService.getScoredDeals(
          origin: origin,
          destination: destination,
          date: date,
        );
        
        if (scoredDeals.isNotEmpty) {
          // Merge scored deals into existing results
          for (var scored in scoredDeals) {
            final index = _flightOffers.indexWhere((o) => o.id == scored.id);
            if (index != -1) {
              _flightOffers[index] = scored;
            } else {
              _flightOffers.add(scored);
            }
          }
          _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
          notifyListeners();
        }
      } catch (e) {
        debugPrint('Polling error: $e');
      }
    }
  }

  Future<void> searchFlightsOnly({
    required String origin,
    required String destination,
    required DateTime departureDate,
    DateTime? returnDate,
    bool nonStop = false,
  }) async {
    _isLoading = true;
    _isGridLoading = true; // Show loading in grid cell too
    _error = null;
    _flightOffers = [];
    notifyListeners();

    try {
      final dateStr = departureDate.toIso8601String().split('T')[0];
      final returnDateStr = returnDate?.toIso8601String().split('T')[0];

      List<FlightOffer> ecoOffers = [];
      List<FlightOffer> premOffers = [];
      List<FlightOffer> bizOffers = [];

      // ECONOMY
      try {
        ecoOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: dateStr,
          returnDate: returnDateStr,
          travelClass: 'ECONOMY',
          nonStop: nonStop,
          currencyCode: _currency,
          max: 100,
        );
      } catch (e) {
        debugPrint('Backend Eco search only failed, falling back to direct Amadeus: $e');
        try {
          ecoOffers = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: dateStr,
            returnDate: returnDateStr,
            travelClass: 'ECONOMY',
            nonStop: nonStop,
            currencyCode: _currency,
            max: 100,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus Eco search only failed: $ae');
          _error = 'Search failed: $ae';
        }
      }
      _flightOffers = [...ecoOffers];
      notifyListeners();

      await Future.delayed(const Duration(milliseconds: 300));

      // PREMIUM ECONOMY
      try {
        premOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: dateStr,
          returnDate: returnDateStr,
          travelClass: 'PREMIUM_ECONOMY',
          nonStop: nonStop,
          currencyCode: _currency,
          max: 50,
        );
      } catch (e) {
        debugPrint('Backend Prem search only failed, falling back to direct Amadeus: $e');
        try {
          premOffers = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: dateStr,
            returnDate: returnDateStr,
            travelClass: 'PREMIUM_ECONOMY',
            nonStop: nonStop,
            currencyCode: _currency,
            max: 50,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus Prem search only failed: $ae');
        }
      }
      _flightOffers = [...ecoOffers, ...premOffers];
      _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
      notifyListeners();

      // Small delay to avoid rate limits
      await Future.delayed(const Duration(milliseconds: 300));

      // BUSINESS
      try {
        bizOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: dateStr,
          returnDate: returnDateStr,
          travelClass: 'BUSINESS',
          nonStop: nonStop,
          currencyCode: _currency,
          max: 100,
        );
      } catch (e) {
        debugPrint('Backend Biz search only failed, falling back to direct Amadeus: $e');
        try {
          bizOffers = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: dateStr,
            returnDate: returnDateStr,
            travelClass: 'BUSINESS',
            nonStop: nonStop,
            currencyCode: _currency,
            max: 100,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus Biz search only failed: $ae');
        }
      }
      _flightOffers = [...ecoOffers, ...premOffers, ...bizOffers];
      _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
      
      // SEED GRID WITH CURRENT RESULTS:
      final centerKey = returnDateStr != null ? "$dateStr:$returnDateStr" : dateStr;
      if (ecoOffers.isNotEmpty) {
        _flexiblePrices.putIfAbsent(centerKey, () => {})['ECONOMY'] = double.tryParse(ecoOffers.first.price.displayTotal) ?? 0;
      }
      if (premOffers.isNotEmpty) {
        _flexiblePrices.putIfAbsent(centerKey, () => {})['PREMIUM_ECONOMY'] = double.tryParse(premOffers.first.price.displayTotal) ?? 0;
      }
      if (bizOffers.isNotEmpty) {
        _flexiblePrices.putIfAbsent(centerKey, () => {})['BUSINESS'] = double.tryParse(bizOffers.first.price.displayTotal) ?? 0;
      }
      notifyListeners();

      // Start polling for AI scored deals if we found any offers
      if (_flightOffers.isNotEmpty) {
        _pollForScoredDeals(origin, destination, dateStr);
      }
      
      debugPrint('FlightsOnly results: ${ecoOffers.length} Economy, ${premOffers.length} Premium, ${bizOffers.length} Business');

      // SPLIT TICKET LOGIC:
      if (returnDateStr != null) {
        final splitTickets = await _fetchSplitTickets(
          origin: origin,
          destination: destination,
          departureDateStr: dateStr,
          returnDateStr: returnDateStr,
          travelClass: null, // Check both
          nonStop: nonStop,
        );
        _flightOffers.addAll(splitTickets);
        _flightOffers.sort((a, b) => (double.tryParse(a.price.displayTotal) ?? 0).compareTo(double.tryParse(b.price.displayTotal) ?? 0));
        notifyListeners();
      }

    } catch (e) {
      debugPrint('Search flights only failed: $e');
      _error = e.toString();
      _flightOffers = [];
    } finally {
      _isLoading = false;
      _isGridLoading = false; // Ensure grid loading is cleared here too
      notifyListeners();
    }
  }

  Future<List<FlightOffer>> _fetchSplitTickets({
    required String origin,
    required String destination,
    required String departureDateStr,
    required String returnDateStr,
    String? travelClass,
    bool nonStop = false,
  }) async {
    List<FlightOffer> splitOffers = [];
    
    // If travelClass is null, we check Economy, Premium Economy, and Business
    final classesToCheck = travelClass != null ? [travelClass] : ['ECONOMY', 'PREMIUM_ECONOMY', 'BUSINESS'];
    
    for (final cls in classesToCheck) {
      try {
        final outboundOffers = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: departureDateStr,
          travelClass: cls,
          nonStop: nonStop,
          max: 5,
          currencyCode: _currency,
        );

        await Future.delayed(const Duration(milliseconds: 200));

        final inboundOffers = await _backendService.initiateSearch(
          origin: destination,
          destination: origin,
          departureDate: returnDateStr,
          travelClass: cls,
          nonStop: nonStop,
          max: 10,
          currencyCode: _currency,
        );

        if (outboundOffers.isNotEmpty && inboundOffers.isNotEmpty) {
          // Create split tickets for the top few combinations to allow grouping
          for (int i = 0; i < outboundOffers.length && i < 3; i++) {
            for (int j = 0; j < inboundOffers.length && j < 3; j++) {
              final outbound = outboundOffers[i];
              final inbound = inboundOffers[j];

              final price1 = double.tryParse(outbound.price.displayTotal) ?? 0.0;
              final price2 = double.tryParse(inbound.price.displayTotal) ?? 0.0;
              final totalPrice = price1 + price2;

              final splitOffer = FlightOffer(
                id: 'split-$cls-${outbound.id}-${inbound.id}',
                source: 'Split Ticket',
                oneWay: false,
                lastTicketingDate: outbound.lastTicketingDate,
                numberOfBookableSeats: outbound.numberOfBookableSeats,
                price: Price(
                  currency: outbound.price.currency,
                  total: totalPrice.toStringAsFixed(2),
                  base: ((double.tryParse(outbound.price.base) ?? 0) + (double.tryParse(inbound.price.base) ?? 0)).toStringAsFixed(2),
                ),
                itineraries: [
                  outbound.itineraries.first,
                  inbound.itineraries.first,
                ],
                travelerPricings: [
                  outbound.travelerPricings.first 
                ],
              );
              splitOffers.add(splitOffer);
            }
          }
        }
      } catch (e) {
        debugPrint('Split ticket search failed for $cls: $e');
      }
      
      // Delay between classes
      if (cls != classesToCheck.last) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }
    
    return splitOffers;
  }

  // One-way hack: Check if booking two separate one-way flights is cheaper than round-trip
  Future<void> searchOneWayHacks({
    required String origin,
    required String destination,
    required DateTime departureDate,
    required DateTime returnDate,
    bool nonStop = false,
  }) async {
    _isCheckingOneWayHacks = true;
    _outboundOneWay = [];
    _returnOneWay = [];
    notifyListeners();

    try {
      final depDateStr = departureDate.toIso8601String().split('T')[0];
      final retDateStr = returnDate.toIso8601String().split('T')[0];

      // Search outbound one-way
      try {
        _outboundOneWay = await _backendService.initiateSearch(
          origin: origin,
          destination: destination,
          departureDate: depDateStr,
          returnDate: null, // One-way only
          travelClass: null, // Get all classes
          nonStop: nonStop,
          currencyCode: _currency,
          max: 50,
        );
      } catch (e) {
        debugPrint('Outbound one-way search failed, trying direct Amadeus: $e');
        try {
          _outboundOneWay = await _amadeusService.searchFlights(
            origin: origin,
            destination: destination,
            departureDate: depDateStr,
            returnDate: null,
            travelClass: null,
            nonStop: nonStop,
            currencyCode: _currency,
            max: 50,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus outbound one-way failed: $ae');
        }
      }

      await Future.delayed(const Duration(milliseconds: 300));

      // Search return one-way
      try {
        _returnOneWay = await _backendService.initiateSearch(
          origin: destination, // Reversed
          destination: origin,
          departureDate: retDateStr,
          returnDate: null, // One-way only
          travelClass: null, // Get all classes
          nonStop: nonStop,
          currencyCode: _currency,
          max: 50,
        );
      } catch (e) {
        debugPrint('Return one-way search failed, trying direct Amadeus: $e');
        try {
          _returnOneWay = await _amadeusService.searchFlights(
            origin: destination,
            destination: origin,
            departureDate: retDateStr,
            returnDate: null,
            travelClass: null,
            nonStop: nonStop,
            currencyCode: _currency,
            max: 50,
          );
        } catch (ae) {
          debugPrint('Direct Amadeus return one-way failed: $ae');
        }
      }
    } catch (e) {
      debugPrint('One-way hack search failed: $e');
    } finally {
      _isCheckingOneWayHacks = false;
      notifyListeners();
    }
  }

  // Get best one-way hack deal by comparing two one-ways vs round-trip
  Map<String, dynamic>? getBestOneWayHack() {
    if (_outboundOneWay.isEmpty || _returnOneWay.isEmpty) return null;

    // Find cheapest outbound and return combinations
    final outbound = _outboundOneWay.reduce((a, b) => 
      (double.tryParse(a.price.displayTotal) ?? double.infinity) < 
      (double.tryParse(b.price.displayTotal) ?? double.infinity) ? a : b
    );
    
    final returnFlight = _returnOneWay.reduce((a, b) => 
      (double.tryParse(a.price.displayTotal) ?? double.infinity) < 
      (double.tryParse(b.price.displayTotal) ?? double.infinity) ? a : b
    );

    final oneWayTotal = (double.tryParse(outbound.price.displayTotal) ?? 0) + 
                        (double.tryParse(returnFlight.price.displayTotal) ?? 0);

    // Compare to cheapest round-trip
    if (_flightOffers.isNotEmpty) {
      final cheapestRoundTrip = _flightOffers.reduce((a, b) => 
        (double.tryParse(a.price.displayTotal) ?? double.infinity) < 
        (double.tryParse(b.price.displayTotal) ?? double.infinity) ? a : b
      );
      
      final roundTripPrice = double.tryParse(cheapestRoundTrip.price.displayTotal) ?? double.infinity;
      final savings = roundTripPrice - oneWayTotal;

      if (savings > 0) {
        return {
          'outbound': outbound,
          'return': returnFlight,
          'oneWayTotal': oneWayTotal,
          'roundTripPrice': roundTripPrice,
          'savings': savings,
          'savingsPercent': (savings / roundTripPrice * 100).toStringAsFixed(1),
        };
      }
    }

    return null;
  }
}
