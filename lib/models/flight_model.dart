class FlightOffer {
  final String id;
  final String source;
  final bool oneWay;
  final String lastTicketingDate;
  final int numberOfBookableSeats;
  final Price price;
  final List<Itinerary> itineraries;
  final List<TravelerPricing> travelerPricings;
  final int? score;
  final String? label;
  final String? aiExplanation;

  String get cabinName {
    if (travelerPricings.isEmpty || travelerPricings.first.fareDetailsBySegment.isEmpty) {
      return 'Economy';
    }
    final cabin = travelerPricings.first.fareDetailsBySegment.first.cabin;
    switch (cabin) {
      case 'PREMIUM_ECONOMY': return 'Premium Economy';
      case 'BUSINESS': return 'Business';
      case 'FIRST': return 'First Class';
      default: return 'Economy';
    }
  }

  FlightOffer({
    required this.id,
    required this.source,
    required this.oneWay,
    required this.lastTicketingDate,
    required this.numberOfBookableSeats,
    required this.price,
    required this.itineraries,
    required this.travelerPricings,
    this.score,
    this.label,
    this.aiExplanation,
  });

  factory FlightOffer.fromJson(Map<String, dynamic> json) {
    return FlightOffer(
      id: json['id'],
      source: json['source'],
      oneWay: json['oneWay'],
      lastTicketingDate: json['lastTicketingDate'],
      numberOfBookableSeats: json['numberOfBookableSeats'],
      price: Price.fromJson(json['price']),
      itineraries: (json['itineraries'] as List)
          .map((i) => Itinerary.fromJson(i))
          .toList(),
      travelerPricings: (json['travelerPricings'] as List)
          .map((i) => TravelerPricing.fromJson(i))
          .toList(),
      score: json['score'],
      label: json['label'],
      aiExplanation: json['aiExplanation'],
    );
  }
}

class TravelerPricing {
  final List<FareDetailsBySegment> fareDetailsBySegment;

  TravelerPricing({required this.fareDetailsBySegment});

  factory TravelerPricing.fromJson(Map<String, dynamic> json) {
    return TravelerPricing(
      fareDetailsBySegment: (json['fareDetailsBySegment'] as List)
          .map((i) => FareDetailsBySegment.fromJson(i))
          .toList(),
    );
  }
}

class FareDetailsBySegment {
  final String cabin;
  final String? classCode;

  FareDetailsBySegment({required this.cabin, this.classCode});

  factory FareDetailsBySegment.fromJson(Map<String, dynamic> json) {
    return FareDetailsBySegment(
      cabin: json['cabin'],
      classCode: json['class'],
    );
  }
}

class Price {
  final String currency;
  final String total;
  final String base;
  final String? grandTotal;

  Price({required this.currency, required this.total, required this.base, this.grandTotal});

  factory Price.fromJson(Map<String, dynamic> json) {
    return Price(
      currency: json['currency'],
      total: json['total'],
      base: json['base'],
      grandTotal: json['grandTotal'],
    );
  }

  String get displayTotal => grandTotal ?? total;
}

class Itinerary {
  final String duration;
  final List<Segment> segments;

  Itinerary({required this.duration, required this.segments});

  factory Itinerary.fromJson(Map<String, dynamic> json) {
    return Itinerary(
      duration: json['duration'],
      segments: (json['segments'] as List)
          .map((s) => Segment.fromJson(s))
          .toList(),
    );
  }
}

class Segment {
  final FlightEndpoint departure;
  final FlightEndpoint arrival;
  final String carrierCode;
  final String number;
  final String duration;

  Segment({
    required this.departure,
    required this.arrival,
    required this.carrierCode,
    required this.number,
    required this.duration,
  });

  factory Segment.fromJson(Map<String, dynamic> json) {
    return Segment(
      departure: FlightEndpoint.fromJson(json['departure']),
      arrival: FlightEndpoint.fromJson(json['arrival']),
      carrierCode: json['carrierCode'],
      number: json['number'],
      duration: json['duration'],
    );
  }
}

class FlightEndpoint {
  final String iataCode;
  final String at;

  FlightEndpoint({required this.iataCode, required this.at});

  factory FlightEndpoint.fromJson(Map<String, dynamic> json) {
    return FlightEndpoint(
      iataCode: json['iataCode'],
      at: json['at'],
    );
  }
}
