// Extension methods for FlightProvider - to be merged into flight_provider.dart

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
