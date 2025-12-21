import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/flight_provider.dart';
import '../widgets/flexible_dates_grid.dart';
import '../widgets/flight_result_card.dart';
import '../models/flight_model.dart';

class ResultsScreen extends StatefulWidget {
  final String? origin;
  final String? destination;
  final DateTime? departureDate;
  final DateTime? returnDate;
  final String? travelClass;

  const ResultsScreen({
    super.key,
    this.origin,
    this.destination,
    this.departureDate,
    this.returnDate,
    this.travelClass,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

enum SortOption { price, duration }

class _ResultsScreenState extends State<ResultsScreen> {
  final ScrollController _scrollController = ScrollController();
  SortOption _selectedSort = SortOption.price;
  int? _maxStops; // null = any, 0 = direct, 1 = 1 stop max
  late String _currentTravelClass;
  bool _currentNonStop = false;
  late DateTime _currentDepartureDate;
  DateTime? _currentReturnDate;
  
  // Grid center dates (separate from selected dates to prevent grid reload)
  late DateTime _gridCenterDeparture;
  DateTime? _gridCenterReturn;
  bool _isInitialSearch = true;

  @override
  void initState() {
    super.initState();
    _currentTravelClass = widget.travelClass ?? 'BUSINESS';
    _currentDepartureDate = widget.departureDate ?? DateTime.now();
    _currentReturnDate = widget.returnDate;
    
    // Initialize grid center
    _gridCenterDeparture = _currentDepartureDate;
    _gridCenterReturn = _currentReturnDate;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.origin != null &&
          widget.destination != null &&
          widget.departureDate != null) {
        _performSearch();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _performSearch() {
    // Update grid center to match current selection for full search
    setState(() {
      _gridCenterDeparture = _currentDepartureDate;
      _gridCenterReturn = _currentReturnDate;
      _isInitialSearch = true;
    });

    // Use searchAllClasses to get both Economy and Business for comparison
    Provider.of<FlightProvider>(context, listen: false).searchAllClasses(
      origin: widget.origin!,
      destination: widget.destination!,
      departureDate: _currentDepartureDate,
      returnDate: _currentReturnDate,
      nonStop: _currentNonStop,
    );
    
    _scrollToResults();
  }

  void _performFlightUpdate() {
    setState(() {
      _isInitialSearch = false;
    });
    // Only fetch flight details, keep grid static
    Provider.of<FlightProvider>(context, listen: false).searchFlightsOnly(
      origin: widget.origin!,
      destination: widget.destination!,
      departureDate: _currentDepartureDate,
      returnDate: _currentReturnDate,
      nonStop: _currentNonStop,
    );
    
    _scrollToResults();
  }

  void _scrollToResults() {
    // Give it a moment to start loading and show the indicator
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          400, // Approximate position of the results section
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _processAIQuery(String query) {
    final lowerQuery = query.toLowerCase();
    bool needsSearch = false;
    
    setState(() {
      // Reset filters first
      _maxStops = null;
      
      if (lowerQuery.contains('cheapest') || lowerQuery.contains('price') || lowerQuery.contains('best')) {
        _selectedSort = SortOption.price;
      } else if (lowerQuery.contains('fastest') || lowerQuery.contains('shortest') || lowerQuery.contains('quickest')) {
        _selectedSort = SortOption.duration;
      }
      
      // Class options
      String? newClass;
      if (lowerQuery.contains('business')) {
        newClass = 'BUSINESS';
      } else if (lowerQuery.contains('first')) {
        newClass = 'FIRST';
      } else if (lowerQuery.contains('premium')) {
        newClass = 'PREMIUM_ECONOMY';
      } else if (lowerQuery.contains('economy')) {
        newClass = 'ECONOMY';
      }

      if (newClass != null && newClass != _currentTravelClass) {
        _currentTravelClass = newClass;
        needsSearch = true;
      }
      
      if (lowerQuery.contains('direct') || lowerQuery.contains('non-stop')) {
        _maxStops = 0;
        if (!_currentNonStop) {
          _currentNonStop = true;
          needsSearch = true;
        }
      } else if (lowerQuery.contains('1 stop') || lowerQuery.contains('one stop')) {
        _maxStops = 1;
        if (_currentNonStop) {
          _currentNonStop = false;
          needsSearch = true;
        }
      }
    });

    if (needsSearch) {
      _performSearch();
    }
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Applied AI filters for: "$query"')),
    );
  }

  // Helper to group offers by flight schedule
  List<Map<String, FlightOffer?>> _groupOffers(List<FlightOffer> offers) {
    final Map<String, Map<String, FlightOffer>> groups = {};

    for (var offer in offers) {
      if (offer.itineraries.isEmpty) continue;
      
      final firstSeg = offer.itineraries.first.segments.first;
      final lastSeg = offer.itineraries.first.segments.last;
      
      // Key based on departure and arrival time + origin/dest
      String key = '${firstSeg.departure.iataCode}-${lastSeg.arrival.iataCode}-${firstSeg.departure.at}-${lastSeg.arrival.at}';
      
      if (offer.itineraries.length > 1) {
        final retFirst = offer.itineraries[1].segments.first;
        final retLast = offer.itineraries[1].segments.last;
        key += '-${retFirst.departure.iataCode}-${retLast.arrival.iataCode}-${retFirst.departure.at}-${retLast.arrival.at}';
      }
      
      if (!groups.containsKey(key)) {
        groups[key] = {};
      }

      // Determine cabin class
      String cabin = 'ECONOMY';
      if (offer.travelerPricings.isNotEmpty && 
          offer.travelerPricings.first.fareDetailsBySegment.isNotEmpty) {
        cabin = offer.travelerPricings.first.fareDetailsBySegment.first.cabin;
      }
      
      String classKey = 'ECONOMY';
      if (cabin == 'BUSINESS' || cabin == 'FIRST') {
        classKey = 'BUSINESS';
      } else if (cabin == 'PREMIUM_ECONOMY') {
        classKey = 'PREMIUM';
      }
      
      if (!groups[key]!.containsKey(classKey)) {
        groups[key]![classKey] = offer;
      } else {
        final existing = groups[key]![classKey]!;
        final currentPrice = double.tryParse(existing.price.displayTotal) ?? double.infinity;
        final newPrice = double.tryParse(offer.price.displayTotal) ?? double.infinity;
        if (newPrice < currentPrice) {
          groups[key]![classKey] = offer;
        }
      }
    }

    // Convert to list
    return groups.values.map((g) => {
      'BUSINESS': g['BUSINESS'],
      'PREMIUM': g['PREMIUM'],
      'ECONOMY': g['ECONOMY'],
    }).toList();
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.origin} ➔ ${widget.destination}', style: const TextStyle(fontSize: 16)),
            Text(
              '${DateFormat('MMM d').format(_currentDepartureDate)}${_currentReturnDate != null ? ' - ${DateFormat('MMM d').format(_currentReturnDate!)}' : ''}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          Consumer<FlightProvider>(
            builder: (context, provider, _) {
              return PopupMenuButton<String>(
                tooltip: 'Change Currency',
                icon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      provider.currency, 
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
                onSelected: (String currency) {
                  if (currency != provider.currency) {
                    provider.setCurrency(currency);
                    _performSearch(); // Re-run search with new currency
                  }
                },
                itemBuilder: (BuildContext context) {
                  return ['USD', 'EUR', 'GBP', 'JPY', 'INR', 'THB', 'SGD', 'AED', 'AUD', 'CAD'].map((String choice) {
                    return PopupMenuItem<String>(
                      value: choice,
                      child: Text(choice),
                    );
                  }).toList();
                },
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Consumer<FlightProvider>(
        builder: (context, provider, child) {
          // Removed blocking loading state to show grid immediately
          
          if (provider.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: SelectableText(
                  'Error: ${provider.error}',
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // AI Query Input
                Container(
                  margin: const EdgeInsets.only(bottom: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                  ),
                  child: TextField(
                    decoration: const InputDecoration(
                      icon: Icon(Icons.auto_awesome, color: Colors.blue),
                      hintText: 'Ask AI: "Show me the cheapest direct flights"',
                      border: InputBorder.none,
                    ),
                    onSubmitted: _processAIQuery,
                  ),
                ),
                Text(
                  provider.isLoading 
                      ? 'Finding the flight for you...' 
                      : 'Best prices for ${DateFormat('MMM d').format(_currentDepartureDate)}${_currentReturnDate != null ? ' - ${DateFormat('MMM d').format(_currentReturnDate!)}' : ''}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                FlexibleDatesGrid(
                  departureDate: _currentDepartureDate,
                  returnDate: _currentReturnDate,
                  centerDepartureDate: _gridCenterDeparture,
                  centerReturnDate: _gridCenterReturn,
                  travelClass: _currentTravelClass,
                  onDateSelected: (departure, returnDate, suggestedClass) {
                    // Only update if dates actually changed
                    if (departure != _currentDepartureDate || returnDate != _currentReturnDate) {
                      setState(() {
                        _currentDepartureDate = departure;
                        _currentReturnDate = returnDate;
                        // If the user clicked a cell, they likely want to see the best deal on that date.
                        // If the suggested class (lowest price) is different, we switch to it.
                        if (suggestedClass != null) {
                          _currentTravelClass = suggestedClass;
                        }
                      });
                      _performFlightUpdate();
                    }
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Flight Details',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    Row(
                      children: [
                        // Sort Button
                        PopupMenuButton<SortOption>(
                          icon: Icon(Icons.sort, color: _selectedSort != SortOption.price ? Colors.blue : Colors.grey),
                          tooltip: 'Sort by',
                          onSelected: (SortOption result) {
                            setState(() {
                              _selectedSort = result;
                            });
                          },
                          itemBuilder: (BuildContext context) => <PopupMenuEntry<SortOption>>[
                            PopupMenuItem<SortOption>(
                              value: SortOption.price,
                              child: Row(
                                children: [
                                  Icon(Icons.attach_money, color: _selectedSort == SortOption.price ? Colors.blue : Colors.grey),
                                  const SizedBox(width: 8),
                                  Text('Cheapest First', style: TextStyle(fontWeight: _selectedSort == SortOption.price ? FontWeight.bold : FontWeight.normal)),
                                ],
                              ),
                            ),
                            PopupMenuItem<SortOption>(
                              value: SortOption.duration,
                              child: Row(
                                children: [
                                  Icon(Icons.timer, color: _selectedSort == SortOption.duration ? Colors.blue : Colors.grey),
                                  const SizedBox(width: 8),
                                  Text('Fastest First', style: TextStyle(fontWeight: _selectedSort == SortOption.duration ? FontWeight.bold : FontWeight.normal)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Direct Only'),
                        selected: _maxStops == 0,
                        onSelected: (selected) {
                          setState(() {
                            _maxStops = selected ? 0 : null;
                            _currentNonStop = selected;
                          });
                          _performFlightUpdate();
                        },
                        selectedColor: Colors.blue.withValues(alpha: 0.2),
                        checkmarkColor: Colors.blue,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('1 Stop Max'),
                        selected: _maxStops == 1,
                        onSelected: (selected) {
                          setState(() {
                            _maxStops = selected ? 1 : null;
                            if (selected) {
                              _currentNonStop = false;
                            }
                          });
                          _performFlightUpdate();
                        },
                        selectedColor: Colors.blue.withValues(alpha: 0.2),
                        checkmarkColor: Colors.blue,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Premium Economy'),
                        selected: _currentTravelClass == 'PREMIUM_ECONOMY',
                        onSelected: (selected) {
                          setState(() {
                            _currentTravelClass = selected ? 'PREMIUM_ECONOMY' : 'ECONOMY';
                          });
                          _performFlightUpdate();
                        },
                        selectedColor: Colors.indigo.withValues(alpha: 0.2),
                        checkmarkColor: Colors.indigo,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Business Class'),
                        selected: _currentTravelClass == 'BUSINESS' || _currentTravelClass == 'FIRST',
                        onSelected: (selected) {
                          setState(() {
                            _currentTravelClass = selected ? 'BUSINESS' : 'ECONOMY';
                          });
                          _performFlightUpdate();
                        },
                        selectedColor: Colors.purple.withValues(alpha: 0.2),
                        checkmarkColor: Colors.purple,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (provider.error != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Error: ${provider.error}',
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.refresh, color: Colors.red),
                          onPressed: _performSearch,
                        ),
                      ],
                    ),
                  ),
                if (provider.isLoading && provider.flightOffers.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 16),
                          Text(
                            _isInitialSearch ? 'Finding the best flights for you.' : 'Finding the flight for you',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (provider.flightOffers.isEmpty && !provider.isLoading)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        children: [
                          const Icon(Icons.search_off, size: 64, color: Colors.grey),
                          const SizedBox(height: 16),
                          const Text(
                            'No flights found for these dates.',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _currentNonStop 
                                ? 'Try disabling the "Direct Only" filter or choosing different dates.'
                                : 'Try choosing different dates or a different travel class.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _currentNonStop = false;
                                _maxStops = null;
                              });
                              _performFlightUpdate();
                            },
                            child: const Text('Show All Flights (Including Connections)'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Builder(
                    builder: (context) {
                      // Filter and Sort Logic
                      var offers = List.of(provider.flightOffers);
                      
                      // DEBUG LOG
                      debugPrint('Total raw offers: ${offers.length}');
                      
                      // Filter
                      if (_maxStops != null) {
                        offers = offers.where((offer) {
                          // Check all itineraries (outbound and return)
                          return offer.itineraries.every((itinerary) {
                            final stops = itinerary.segments.length - 1;
                            return stops <= _maxStops!;
                          });
                        }).toList();
                      }
                      
                      // Group offers by flight schedule
                      final groupedOffers = _groupOffers(offers);
                      
                      // Sort groups by cheapest price (respecting selected class if possible)
                      groupedOffers.sort((a, b) {
                        final isBizSearch = _currentTravelClass == 'BUSINESS' || _currentTravelClass == 'FIRST';
                        final isPremSearch = _currentTravelClass == 'PREMIUM_ECONOMY';
                        
                        double getBestPrice(Map<String, FlightOffer?> g) {
                          // 1. Try the target class
                          if (isBizSearch && g['BUSINESS'] != null) {
                            return double.tryParse(g['BUSINESS']!.price.displayTotal) ?? 999999.0;
                          }
                          if (isPremSearch && g['PREMIUM'] != null) {
                            return double.tryParse(g['PREMIUM']!.price.displayTotal) ?? 999999.0;
                          }
                          if (!isBizSearch && !isPremSearch && g['ECONOMY'] != null) {
                            return double.tryParse(g['ECONOMY']!.price.displayTotal) ?? 999999.0;
                          }
                          
                          // 2. Fallback to absolute cheapest in the group if target class is missing
                          final prices = [
                            double.tryParse(g['ECONOMY']?.price.displayTotal ?? '999999') ?? 999999.0,
                            double.tryParse(g['PREMIUM']?.price.displayTotal ?? '999999') ?? 999999.0,
                            double.tryParse(g['BUSINESS']?.price.displayTotal ?? '999999') ?? 999999.0,
                          ];
                          return prices.reduce((a, b) => a < b ? a : b);
                        }
                        
                        final priceA = getBestPrice(a);
                        final priceB = getBestPrice(b);
                        
                        return priceA.compareTo(priceB);
                      });

                      if (groupedOffers.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              children: [
                                const Icon(Icons.filter_list_off, size: 48, color: Colors.grey),
                                const SizedBox(height: 16),
                                const Text(
                                  'No flights match your filters for these dates.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey, fontSize: 16),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _maxStops = null;
                                      _currentNonStop = false;
                                    });
                                    _performFlightUpdate();
                                  },
                                  child: const Text('Clear All Filters'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: Text(
                              'Showing ${groupedOffers.length} flight options',
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
                            ),
                          ),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: groupedOffers.length,
                            itemBuilder: (context, index) {
                              final group = groupedOffers[index];
                              return FlightResultCard(
                                businessOffer: group['BUSINESS'],
                                premiumOffer: group['PREMIUM'],
                                economyOffer: group['ECONOMY'],
                                targetClass: _currentTravelClass,
                              );
                            },
                          ),
                        ],
                      );
                    }
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
