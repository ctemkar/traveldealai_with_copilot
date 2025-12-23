import 'package:url_launcher/url_launcher.dart';
import '../models/flight_model.dart';
import '../data/airlines.dart';
import 'dart:math';

class BookingOption {
  final String siteName;
  final double price;
  final double referralBonus;
  final String url;
  final String logoAsset; // Optional, for future use

  BookingOption({
    required this.siteName,
    required this.price,
    required this.referralBonus,
    required this.url,
    this.logoAsset = '',
  });
}

class BookingService {
  // Generate mock booking options for a flight offer
  static List<BookingOption> getBookingOptions(FlightOffer offer) {
    final random = Random();
    final basePrice = double.tryParse(offer.price.displayTotal) ?? 0.0;
    
    List<BookingOption> options = [];

    // 1. Direct Airline Option
    final airlineCode = offer.itineraries.first.segments.first.carrierCode;
    final airlineName = airlineNames[airlineCode] ?? airlineCode;
    options.add(BookingOption(
      siteName: '$airlineName (Direct)',
      price: basePrice,
      referralBonus: 0.0,
      url: _generateAirlineDirectUrl(offer), 
    ));

    // 2. Google Flights (Most reliable for finding the exact fare)
    options.add(BookingOption(
      siteName: 'Google Flights',
      price: basePrice,
      referralBonus: 0.0,
      url: _generateGoogleFlightsUrl(offer),
    ));

    // 3. Agoda (Preferred Partner)
    options.add(BookingOption(
      siteName: 'Agoda',
      price: basePrice + (random.nextDouble() * 4 - 2), // +/- $2
      referralBonus: 15.00, 
      url: _generateAgodaUrl(offer),
    ));

    // 4. Kayak (Reliable aggregator)
    options.add(BookingOption(
      siteName: 'Kayak',
      price: basePrice + (random.nextDouble() * 6 - 3),
      referralBonus: 8.50,
      url: _generateKayakUrl(offer),
    ));

    // 5. Expedia
    options.add(BookingOption(
      siteName: 'Expedia',
      price: basePrice + (random.nextDouble() * 8 - 4),
      referralBonus: 7.00,
      url: _generateExpediaUrl(offer),
    ));

    // 6. Skyscanner
    options.add(BookingOption(
      siteName: 'Skyscanner',
      price: basePrice,
      referralBonus: 5.00,
      url: _generateSkyscannerUrl(offer),
    ));

    // Sort by bonus (descending)
    options.sort((a, b) => b.referralBonus.compareTo(a.referralBonus));

    return options;
  }

  static String _generateAirlineDirectUrl(FlightOffer offer) {
    final airlineCode = offer.itineraries.first.segments.first.carrierCode;
    final airlineName = airlineNames[airlineCode] ?? airlineCode;
    final origin = offer.itineraries.first.segments.first.departure.iataCode;
    final destination = offer.itineraries.first.segments.last.arrival.iataCode;
    final date = offer.itineraries.first.segments.first.departure.at.split('T')[0];
    
    // Map of airline codes to their search page or home page
    final Map<String, String> airlineUrls = {
      '6E': 'https://www.goindigo.in/booking/search?from=$origin&to=$destination&departureDate=$date&adults=1',
      'AI': 'https://www.airindia.com/in/en/book/search-flights.html?tripType=O&origin=$origin&destination=$destination&departureDate=$date&adults=1&cabinClass=Business',
      'TG': 'https://www.thaiairways.com/en/book/index.page?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'UK': 'https://www.airvistara.com/in/en/plan-and-book/flight-booking?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'EK': 'https://www.emirates.com/english/book/flights/search-results/?departureDate=$date&origin=$origin&destination=$destination&cabinClass=business',
      'QR': 'https://www.qatarairways.com/en/homepage.html?from=$origin&to=$destination&departureDate=$date&cabinClass=business',
      'SQ': 'https://www.singaporeair.com/en_UK/plan-and-book/your-booking/?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'EY': 'https://www.etihad.com/en/book?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'BA': 'https://www.britishairways.com/travel/fx/public/en_gb?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'LH': 'https://www.lufthansa.com/in/en/homepage?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'AF': 'https://wwws.airfrance.in/search/offers?origin=$origin&destination=$destination&departureDate=$date&cabinClass=BUSINESS',
      'KL': 'https://www.klm.co.in/search/offers?origin=$origin&destination=$destination&departureDate=$date&cabinClass=BUSINESS',
      'TK': 'https://www.turkishairlines.com/en-int/flights/booking/?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'CX': 'https://www.cathaypacific.com/cx/en_HK/book-a-trip/flights.html?origin=$origin&destination=$destination&departureDate=$date&cabinClass=business',
      'JL': 'https://www.jal.co.jp/jp/en/',
      'NH': 'https://www.ana.co.jp/en/jp/',
      'KE': 'https://www.koreanair.com/',
      'OZ': 'https://www.flyasiana.com/',
      'CI': 'https://www.china-airlines.com/',
      'BR': 'https://www.evaair.com/',
      'GA': 'https://www.garuda-indonesia.com/',
      'MH': 'https://www.malaysiaairlines.com/',
      'VN': 'https://www.vietnamairlines.com/',
      'PR': 'https://www.philippineairlines.com/',
      'PG': 'https://www.bangkokair.com/',
      'DL': 'https://www.delta.com/flight-search/search',
      'UA': 'https://www.united.com/en/us',
      'AA': 'https://www.aa.com/booking/find-flights',
      'VS': 'https://www.virginatlantic.com/',
      'B6': 'https://www.jetblue.com/',
      'HA': 'https://www.hawaiianairlines.com/',
    };

    // If we have a specific URL, use it, otherwise generate a targeted Google search
    if (airlineUrls.containsKey(airlineCode)) {
      return airlineUrls[airlineCode]!;
    }

    // Targeted search that usually leads directly to the airline's booking page
    final searchQuery = '$airlineName official site book flights from $origin to $destination on $date';
    return 'https://www.google.com/search?q=${Uri.encodeComponent(searchQuery)}';
  }

  static String _generateGoogleFlightsUrl(FlightOffer offer) {
    try {
      final itinerary = offer.itineraries.first;
      final firstSegment = itinerary.segments.first;
      final lastSegment = itinerary.segments.last;
      
      final origin = firstSegment.departure.iataCode;
      final destination = lastSegment.arrival.iataCode;
      final date = firstSegment.departure.at.split('T')[0];
      
      String cabin = 'economy';
      if (offer.travelerPricings.isNotEmpty && 
          offer.travelerPricings.first.fareDetailsBySegment.isNotEmpty) {
        final amadeusCabin = offer.travelerPricings.first.fareDetailsBySegment.first.cabin;
        switch (amadeusCabin) {
          case 'PREMIUM_ECONOMY': cabin = 'premium_economy'; break;
          case 'BUSINESS': cabin = 'business'; break;
          case 'FIRST': cabin = 'first'; break;
        }
      }

      // Use the more reliable "flt" hash format if possible, or a clean search URL
      // Format: https://www.google.com/travel/flights/search?tfs=CBwQAhoeEgoyMDI1LTEyLTIyKABqBwgBEgNCS0tyBwgBEgNCT00aHhIKMjAyNS0xMi0yNigAagfIAhIDQk9NcgcIARIDQktLAAUgBcAGCAQsI____________AZgBAQ
      // Since generating tfs is hard, we use the query format but with better parameters
      
      String url = 'https://www.google.com/travel/flights/search?q=flights+from+$origin+to+$destination+on+$date';
      
      if (offer.itineraries.length > 1) {
        final returnDate = offer.itineraries[1].segments.first.departure.at.split('T')[0];
        url += '+returning+$returnDate';
      }
      
      url += '+in+${cabin.replaceAll('_', '+')}+class';
      
      // Add currency if available
      url += '&curr=${offer.price.currency}';

      return Uri.encodeFull(url);
    } catch (e) {
      return 'https://www.google.com/travel/flights';
    }
  }

  static BookingOption getBestOption(FlightOffer offer) {
    final options = getBookingOptions(offer);
    return options.first;
  }

  static String _generateKayakUrl(FlightOffer offer) {
    try {
      final itinerary = offer.itineraries.first;
      final firstSegment = itinerary.segments.first;
      final lastSegment = itinerary.segments.last;
      
      final origin = firstSegment.departure.iataCode;
      final destination = lastSegment.arrival.iataCode;
      final date = firstSegment.departure.at.split('T')[0];
      
      String url = 'https://www.kayak.com/flights/$origin-$destination/$date';

      // Check for return trip
      if (offer.itineraries.length > 1) {
        final returnItinerary = offer.itineraries[1];
        final returnSegment = returnItinerary.segments.first;
        final returnDate = returnSegment.departure.at.split('T')[0];
        url += '/$returnDate';
      }

      // Add cabin class
      if (offer.travelerPricings.isNotEmpty && 
          offer.travelerPricings.first.fareDetailsBySegment.isNotEmpty) {
        final cabin = offer.travelerPricings.first.fareDetailsBySegment.first.cabin;
        switch (cabin) {
          case 'PREMIUM_ECONOMY':
            url += '/premium';
            break;
          case 'BUSINESS':
            url += '/business';
            break;
          case 'FIRST':
            url += '/first';
            break;
          default:
            // Economy is default
            break;
        }
      }

      return '$url?sort=bestflight_a';
    } catch (e) {
      return 'https://www.kayak.com/flights';
    }
  }

  static String _generateExpediaUrl(FlightOffer offer) {
    try {
      final itinerary = offer.itineraries.first;
      final firstSegment = itinerary.segments.first;
      final lastSegment = itinerary.segments.last;
      
      final origin = firstSegment.departure.iataCode;
      final destination = lastSegment.arrival.iataCode;
      final date = firstSegment.departure.at.split('T')[0];
      
      // Expedia format: leg1=from:JFK,to:LHR,departure:2023-10-10TANYT
      String url = 'https://www.expedia.com/Flights-Search?flight-type=on&mode=search';
      url += '&trip=${offer.itineraries.length > 1 ? 'roundtrip' : 'oneway'}';
      url += '&leg1=from:$origin,to:$destination,departure:${date}TANYT';

      if (offer.itineraries.length > 1) {
        final returnDate = offer.itineraries[1].segments.first.departure.at.split('T')[0];
        url += '&leg2=from:$destination,to:$origin,departure:${returnDate}TANYT';
      }

      return url;
    } catch (e) {
      return 'https://www.expedia.com/Flights';
    }
  }

  static String _generateSkyscannerUrl(FlightOffer offer) {
    try {
      final itinerary = offer.itineraries.first;
      final firstSegment = itinerary.segments.first;
      final lastSegment = itinerary.segments.last;
      
      final origin = firstSegment.departure.iataCode.toLowerCase();
      final destination = lastSegment.arrival.iataCode.toLowerCase();
      
      // Skyscanner date format: YYMMDD
      String formatDate(String iso) {
        final parts = iso.split('T')[0].split('-');
        return '${parts[0].substring(2)}${parts[1]}${parts[2]}';
      }

      final date = formatDate(firstSegment.departure.at);
      String url = 'https://www.skyscanner.net/transport/flights/$origin/$destination/$date';

      if (offer.itineraries.length > 1) {
        final returnDate = formatDate(offer.itineraries[1].segments.first.departure.at);
        url += '/$returnDate';
      }

      // Add cabin class
      if (offer.travelerPricings.isNotEmpty) {
        final cabin = offer.travelerPricings.first.fareDetailsBySegment.first.cabin.toLowerCase();
        url += '/?adults=1&cabinclass=$cabin';
      }

      return url;
    } catch (e) {
      return 'https://www.skyscanner.net';
    }
  }

  static String _generateAgodaUrl(FlightOffer offer) {
    try {
      final itinerary = offer.itineraries.first;
      final firstSegment = itinerary.segments.first;
      final lastSegment = itinerary.segments.last;
      
      final origin = firstSegment.departure.iataCode;
      final destination = lastSegment.arrival.iataCode;
      final date = firstSegment.departure.at.split('T')[0];
      
      // Determine cabin class for Agoda
      String cabin = 'Economy';
      if (offer.travelerPricings.isNotEmpty && 
          offer.travelerPricings.first.fareDetailsBySegment.isNotEmpty) {
        final amadeusCabin = offer.travelerPricings.first.fareDetailsBySegment.first.cabin;
        switch (amadeusCabin) {
          case 'PREMIUM_ECONOMY':
            cabin = 'PremiumEconomy';
            break;
          case 'BUSINESS':
            cabin = 'Business';
            break;
          case 'FIRST':
            cabin = 'First';
            break;
          default:
            cabin = 'Economy';
        }
      }

      // Agoda flight search URL pattern (using en-gb locale for better routing)
      String url = 'https://www.agoda.com/en-gb/flights/search?origin=$origin&destination=$destination&departureDate=$date&adults=1&children=0&infants=0&cabinClass=$cabin';

      if (offer.itineraries.length > 1) {
        final returnDate = offer.itineraries[1].segments.first.departure.at.split('T')[0];
        url += '&returnDate=$returnDate&tripType=RoundTrip';
      } else {
        url += '&tripType=OneWay';
      }

      return url;
    } catch (e) {
      return 'https://www.agoda.com/en-gb/flights';
    }
  }

  static Future<void> launchBooking(BookingOption option) async {
    final Uri url = Uri.parse(option.url);
    // print('Attempting to launch URL: $url');
    
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.platformDefault);
      } else {
        // print('Could not launch $url');
        throw Exception('Could not launch ${option.url}');
      }
    } catch (e) {
      // print('Error launching URL: $e');
      rethrow;
    }
  }
}
