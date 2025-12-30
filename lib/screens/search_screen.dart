import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/airports.dart';
import '../providers/flight_provider.dart';
import 'results_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _formKey = GlobalKey<FormState>();
  
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  
  String _origin = '';
  String _destination = '';
  DateTime _departureDate = DateTime.now().add(const Duration(days: 1));
  DateTime? _returnDate;
  bool _isOneWay = false;
  String _travelClass = 'BUSINESS';
  List<Map<String, dynamic>> _recentSearches = [];

  final List<String> _travelClasses = [
    'ECONOMY',
    'PREMIUM_ECONOMY',
    'BUSINESS',
    'FIRST',
  ];

  @override
  void initState() {
    super.initState();
    // Small delay to ensure SharedPreferences is ready and UI can update
    Future.delayed(const Duration(milliseconds: 500), () {
      _loadRecentSearches(autoFill: true);
    });
  }

  Future<void> _loadRecentSearches({bool autoFill = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? recentString = prefs.getString('recent_searches');
      debugPrint('Loading recent searches: $recentString');
      if (recentString != null) {
        final List<dynamic> decoded = json.decode(recentString);
        if (mounted) {
          setState(() {
            _recentSearches = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
            debugPrint('Loaded ${_recentSearches.length} recent searches');
            
            // Auto-fill form with the most recent search on startup
            if (autoFill && _recentSearches.isNotEmpty) {
              debugPrint('Auto-filling with: ${_recentSearches.first}');
              _useRecentSearch(_recentSearches.first);
            }
          });
        }
      } else {
        debugPrint('No recent searches found in storage');
      }
    } catch (e) {
      debugPrint('Error loading recent searches: $e');
    }
  }

  Future<void> _saveRecentSearch(String origin, String destination, DateTime dep, DateTime? ret, String cls) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      List<Map<String, dynamic>> currentSearches = [];
      final String? recentString = prefs.getString('recent_searches');
      if (recentString != null) {
        try {
          final List<dynamic> decoded = json.decode(recentString);
          currentSearches = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
        } catch (e) {
          debugPrint('Error parsing saved searches: $e');
        }
      }

      final search = {
        'origin': origin,
        'destination': destination,
        'departureDate': dep.toIso8601String(),
        'returnDate': ret?.toIso8601String(),
        'isOneWay': ret == null,
        'travelClass': cls,
        'timestamp': DateTime.now().toIso8601String(),
      };
      
      // Remove duplicates
      currentSearches.removeWhere((s) => 
        s['origin'] == origin && s['destination'] == destination);
        
      // Add to top
      currentSearches.insert(0, search);
      
      // Keep max 5
      if (currentSearches.length > 5) {
        currentSearches = currentSearches.sublist(0, 5);
      }
      
      final String encoded = json.encode(currentSearches);
      await prefs.setString('recent_searches', encoded);
      debugPrint('Saved recent searches: $encoded');
      
      if (mounted) {
        setState(() {
          _recentSearches = currentSearches;
        });
      }
    } catch (e) {
      debugPrint('Error saving recent search: $e');
    }
  }

  Future<void> _deleteRecentSearch(int index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _recentSearches.removeAt(index);
      });
      await prefs.setString('recent_searches', json.encode(_recentSearches));
    } catch (e) {
      debugPrint('Error deleting search: $e');
    }
  }

  void _useRecentSearch(Map<String, dynamic> search) {
    debugPrint('Using recent search: $search');
    setState(() {
      _origin = search['origin'];
      _destination = search['destination'];
      _originController.text = _origin;
      _destinationController.text = _destination;
      _departureDate = DateTime.parse(search['departureDate']);
      if (search['returnDate'] != null) {
        _returnDate = DateTime.parse(search['returnDate']);
        _isOneWay = false;
      } else {
        _returnDate = null;
        _isOneWay = true;
      }
      _travelClass = search['travelClass'] ?? 'BUSINESS';
    });
  }

  Future<DateTime?> _pickDate(BuildContext context, {
    required DateTime initialDate,
    required DateTime firstDate,
    String title = 'Select Date',
  }) async {
    return await showDialog<DateTime>(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 350,
                  width: 300,
                  child: CalendarDatePicker(
                    initialDate: initialDate,
                    firstDate: firstDate,
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                    onDateChanged: (date) {
                      Navigator.pop(context, date);
                    },
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String? _findIataCode(String input) {
    input = input.trim();
    if (input.isEmpty) return null;
    if (input.length == 3) return input.toUpperCase();
    
    try {
      final exact = airports.firstWhere(
        (a) => a['name']!.toLowerCase() == input.toLowerCase() || 
               a['detailedName']!.toLowerCase() == input.toLowerCase(),
      );
      return exact['iataCode'];
    } catch (_) {}

    try {
      final partial = airports.firstWhere(
        (a) => a['name']!.toLowerCase().contains(input.toLowerCase()) || 
               a['detailedName']!.toLowerCase().contains(input.toLowerCase()),
      );
      return partial['iataCode'];
    } catch (_) {}
    
    return null;
  }

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('Building SearchScreen, recent searches: ${_recentSearches.length}');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Flights'),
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
                  provider.setCurrency(currency);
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TypeAheadField<Map<String, String>>(
                    controller: _originController,
                    suggestionsCallback: (pattern) async {
                      if (pattern.isEmpty) return [];
                      try {
                        final results = await Provider.of<FlightProvider>(context, listen: false).searchLocations(pattern);
                        
                        // Post-process to find airports for cities
                        final processedResults = <Map<String, String>>[];
                        final cityAirports = <String, Set<String>>{};
                        
                        // First pass: collect airports for each city name
                        for (var result in results) {
                          if (result['subType'] == 'AIRPORT') {
                            // Extract city name from detailedName (simple heuristic)
                            // e.g. "Bangkok, Thailand" -> "Bangkok"
                            final parts = result['detailedName']?.split(',') ?? [];
                            if (parts.isNotEmpty) {
                              final cityName = parts[0].trim().toUpperCase();
                              cityAirports.putIfAbsent(cityName, () => {}).add(result['iataCode']!);
                            }
                          }
                        }

                        // Second pass: annotate cities
                        for (var result in results) {
                          if (result['subType'] == 'CITY') {
                            final cityName = result['name']!.toUpperCase();
                            final codes = cityAirports[cityName];
                            if (codes != null && codes.isNotEmpty) {
                              // If only one airport, skip the generic City entry
                              // The specific airport entry is already in the list
                              if (codes.length == 1) continue;

                              result['includedAirports'] = codes.join(', ');
                            }
                          }
                          processedResults.add(result);
                        }
                        
                        return processedResults;
                      } catch (e) {
                        // Fallback to local search
                        final query = pattern.toLowerCase();
                        return airports.where((airport) {
                          final name = airport['name']!.toLowerCase();
                          final code = airport['iataCode']!.toLowerCase();
                          final detail = airport['detailedName']!.toLowerCase();
                          return name.contains(query) || code.contains(query) || detail.contains(query);
                        }).toList();
                      }
                    },
                    builder: (context, controller, focusNode) {
                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: 'Origin (City or Airport)',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.flight_takeoff),
                          suffixIcon: controller.text.isNotEmpty 
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 20),
                                onPressed: () {
                                  setState(() {
                                    controller.clear();
                                    _origin = '';
                                  });
                                },
                              )
                            : null,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter origin';
                          }
                          return null;
                        },
                        onSaved: (value) => _origin = value?.toUpperCase() ?? '',
                      );
                    },
                    itemBuilder: (context, Map<String, String> suggestion) {
                      final isCity = suggestion['subType'] == 'CITY';
                      final included = suggestion['includedAirports'];
                      
                      String subtitleText;
                      if (isCity) {
                        if (included != null) {
                          subtitleText = included.contains(',') ? 'Includes: $included' : 'Airport: $included';
                        } else {
                          subtitleText = 'City';
                        }
                      } else {
                        subtitleText = suggestion['detailedName'] ?? '';
                      }
                      
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCity ? Colors.blue.withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.1),
                          child: Icon(
                            isCity ? Icons.location_city : Icons.flight,
                            color: isCity ? Colors.blue : Colors.grey,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          '${suggestion['name']} (${suggestion['iataCode']})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          subtitleText,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      );
                    },
                    onSelected: (Map<String, String> suggestion) {
                      _originController.text = suggestion['iataCode']!;
                      _origin = suggestion['iataCode']!;
                    },
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: IconButton(
                      icon: const Icon(Icons.swap_vert, color: Colors.blue),
                      tooltip: 'Swap Origin and Destination',
                      onPressed: () {
                        setState(() {
                          final tempText = _originController.text;
                          _originController.text = _destinationController.text;
                          _destinationController.text = tempText;
                          
                          final tempCode = _origin;
                          _origin = _destination;
                          _destination = tempCode;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  TypeAheadField<Map<String, String>>(
                    controller: _destinationController,
                    suggestionsCallback: (pattern) async {
                      if (pattern.isEmpty) return [];
                      try {
                        final results = await Provider.of<FlightProvider>(context, listen: false).searchLocations(pattern);
                        
                        // Post-process to find airports for cities
                        final processedResults = <Map<String, String>>[];
                        final cityAirports = <String, Set<String>>{};
                        
                        for (var result in results) {
                          if (result['subType'] == 'AIRPORT') {
                            final parts = result['detailedName']?.split(',') ?? [];
                            if (parts.isNotEmpty) {
                              final cityName = parts[0].trim().toUpperCase();
                              cityAirports.putIfAbsent(cityName, () => {}).add(result['iataCode']!);
                            }
                          }
                        }

                        for (var result in results) {
                          if (result['subType'] == 'CITY') {
                            final cityName = result['name']!.toUpperCase();
                            final codes = cityAirports[cityName];
                            if (codes != null && codes.isNotEmpty) {
                              // If only one airport, skip the generic City entry
                              if (codes.length == 1) continue;

                              result['includedAirports'] = codes.join(', ');
                            }
                          }
                          processedResults.add(result);
                        }
                        
                        return processedResults;
                      } catch (e) {
                        // Fallback to local search
                        final query = pattern.toLowerCase();
                        return airports.where((airport) {
                          final name = airport['name']!.toLowerCase();
                          final code = airport['iataCode']!.toLowerCase();
                          final detail = airport['detailedName']!.toLowerCase();
                          return name.contains(query) || code.contains(query) || detail.contains(query);
                        }).toList();
                      }
                    },
                    builder: (context, controller, focusNode) {
                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: 'Destination (City or Airport)',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.flight_land),
                          suffixIcon: controller.text.isNotEmpty 
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 20),
                                onPressed: () {
                                  setState(() {
                                    controller.clear();
                                    _destination = '';
                                  });
                                },
                              )
                            : null,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter destination';
                          }
                          return null;
                        },
                        onSaved: (value) => _destination = value?.toUpperCase() ?? '',
                      );
                    },
                    itemBuilder: (context, Map<String, String> suggestion) {
                      final isCity = suggestion['subType'] == 'CITY';
                      final included = suggestion['includedAirports'];
                      
                      String subtitleText;
                      if (isCity) {
                        if (included != null) {
                          subtitleText = included.contains(',') ? 'Includes: $included' : 'Airport: $included';
                        } else {
                          subtitleText = 'City';
                        }
                      } else {
                        subtitleText = suggestion['detailedName'] ?? '';
                      }
                      
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCity ? Colors.blue.withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.1),
                          child: Icon(
                            isCity ? Icons.location_city : Icons.flight,
                            color: isCity ? Colors.blue : Colors.grey,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          '${suggestion['name']} (${suggestion['iataCode']})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          subtitleText,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      );
                    },
                    onSelected: (Map<String, String> suggestion) {
                      _destinationController.text = suggestion['iataCode']!;
                      _destination = suggestion['iataCode']!;
                    },
                  ),
                  const SizedBox(height: 16),
                  // One-way toggle
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _isOneWay = false;
                                if (_returnDate == null) {
                                  _returnDate = _departureDate.add(const Duration(days: 7));
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: !_isOneWay ? Colors.blue : Colors.transparent,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(4),
                                  bottomLeft: Radius.circular(4),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.swap_horiz,
                                    color: !_isOneWay ? Colors.white : Colors.grey,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Round Trip',
                                    style: TextStyle(
                                      color: !_isOneWay ? Colors.white : Colors.grey,
                                      fontWeight: !_isOneWay ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _isOneWay = true;
                                _returnDate = null;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _isOneWay ? Colors.blue : Colors.transparent,
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(4),
                                  bottomRight: Radius.circular(4),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_forward,
                                    color: _isOneWay ? Colors.white : Colors.grey,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'One Way',
                                    style: TextStyle(
                                      color: _isOneWay ? Colors.white : Colors.grey,
                                      fontWeight: _isOneWay ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          title: Text(
                            'Dep: ${_departureDate.toString().split(' ')[0]}',
                            style: const TextStyle(fontSize: 14),
                          ),
                          trailing: const Icon(Icons.calendar_today, size: 20),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            side: const BorderSide(color: Colors.grey),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onTap: () async {
                            final picked = await _pickDate(
                              context,
                              initialDate: _departureDate,
                              firstDate: DateTime.now(),
                              title: 'Select Departure Date',
                            );
                            if (picked != null) {
                              setState(() {
                                _departureDate = picked;
                                // Reset return date if it's before new departure date
                                if (_returnDate != null && _returnDate!.isBefore(_departureDate)) {
                                  _returnDate = null;
                                }
                              });

                              // Auto-advance to return date
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Select Return Date (or Cancel for One-Way)'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                
                                await Future.delayed(const Duration(milliseconds: 300));
                                if (!context.mounted) return;

                                final pickedReturn = await _pickDate(
                                  context,
                                  initialDate: _returnDate ?? _departureDate.add(const Duration(days: 1)),
                                  firstDate: _departureDate,
                                  title: 'Select Return Date',
                                );
                                
                                if (pickedReturn != null) {
                                  setState(() {
                                    _returnDate = pickedReturn;
                                  });
                                }
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ListTile(
                          title: Text(
                            _returnDate == null 
                                ? 'Return (Optional)' 
                                : 'Ret: ${_returnDate.toString().split(' ')[0]}',
                            style: TextStyle(
                              fontSize: 14,
                              color: _returnDate == null ? Colors.grey : Colors.black,
                            ),
                          ),
                          trailing: _returnDate == null 
                              ? const Icon(Icons.add, size: 20)
                              : IconButton(
                                  icon: const Icon(Icons.clear, size: 20),
                                  onPressed: () => setState(() => _returnDate = null),
                                ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            side: const BorderSide(color: Colors.grey),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onTap: () async {
                            final picked = await _pickDate(
                              context,
                              initialDate: _returnDate ?? _departureDate.add(const Duration(days: 1)),
                              firstDate: _departureDate,
                              title: 'Select Return Date',
                            );
                            if (picked != null) {
                              setState(() {
                                _returnDate = picked;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _travelClass,
                    decoration: const InputDecoration(
                      labelText: 'Travel Class',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.airline_seat_recline_extra),
                    ),
                    items: _travelClasses.map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value.replaceAll('_', ' ')),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _travelClass = newValue;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      if (_formKey.currentState!.validate()) {
                        _formKey.currentState!.save();
                        
                        // Handle manual entry (e.g. "New York" -> "NYC")
                        if (_origin.isEmpty) _origin = _originController.text;
                        if (_destination.isEmpty) _destination = _destinationController.text;
                        
                        final originCode = _findIataCode(_origin);
                        final destCode = _findIataCode(_destination);
                        
                        if (originCode == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not find airport code for "$_origin"')),
                          );
                          return;
                        }
                        
                        if (destCode == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not find airport code for "$_destination"')),
                          );
                          return;
                        }
                        
                        // Update with valid codes
                        _origin = originCode;
                        _destination = destCode;
                        
                        try {
                          await _saveRecentSearch(
                            _origin, 
                            _destination, 
                            _departureDate, 
                            _returnDate, 
                            _travelClass
                          );
                        } catch (e) {
                          debugPrint('Failed to save search: $e');
                        }
                        
                        if (!context.mounted) return;

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ResultsScreen(
                              origin: _origin,
                              destination: _destination,
                              departureDate: _departureDate,
                              returnDate: _isOneWay ? null : _returnDate,
                              travelClass: _travelClass,
                            ),
                          ),
                        ).then((_) {
                          // Refresh recent searches when returning from results
                          debugPrint('Returned from results, reloading recent searches...');
                          _loadRecentSearches();
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text(
                      'Find Deals',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Searches',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (_recentSearches.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.remove('recent_searches');
                      setState(() {
                        _recentSearches.clear();
                      });
                    },
                    child: const Text('Clear'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_recentSearches.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'No recent searches yet',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _recentSearches.length,
                itemBuilder: (context, index) {
                  final search = _recentSearches[index];
                  final dep = DateTime.parse(search['departureDate']);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text('${search['origin']} ➔ ${search['destination']}'),
                      subtitle: Text(
                        '${dep.day}/${dep.month}/${dep.year}${search['returnDate'] != null ? ' - ${DateTime.parse(search['returnDate']).day}/${DateTime.parse(search['returnDate']).month}/${DateTime.parse(search['returnDate']).year}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                            onPressed: () => _deleteRecentSearch(index),
                          ),
                          const Icon(Icons.arrow_forward_ios, size: 16),
                        ],
                      ),
                      onTap: () => _useRecentSearch(search),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
