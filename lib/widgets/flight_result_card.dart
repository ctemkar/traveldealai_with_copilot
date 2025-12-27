import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models/flight_model.dart';
import '../data/airlines.dart';
import '../services/booking_service.dart';

class FlightResultCard extends StatefulWidget {
  final FlightOffer? businessOffer;
  final FlightOffer? premiumOffer;
  final FlightOffer? economyOffer;
  final String? targetClass; // 'BUSINESS', 'PREMIUM_ECONOMY', or 'ECONOMY'

  const FlightResultCard({
    super.key,
    this.businessOffer,
    this.premiumOffer,
    this.economyOffer,
    this.targetClass,
  });

  @override
  State<FlightResultCard> createState() => _FlightResultCardState();
}

class _FlightResultCardState extends State<FlightResultCard> {
  bool _showBooking = false;
  String _selectedBookingClass = 'Business'; // 'Business', 'Premium', or 'Economy'

  @override
  void initState() {
    super.initState();
    
    // Map targetClass to internal selection
    String? initialSelection;
    if (widget.targetClass == 'BUSINESS' || widget.targetClass == 'FIRST') {
      initialSelection = 'Business';
    } else if (widget.targetClass == 'PREMIUM_ECONOMY') {
      initialSelection = 'Premium';
    } else if (widget.targetClass == 'ECONOMY') {
      initialSelection = 'Economy';
    }

    // Default to target class if available, else fallback
    if (initialSelection == 'Business' && widget.businessOffer != null) {
      _selectedBookingClass = 'Business';
    } else if (initialSelection == 'Premium' && widget.premiumOffer != null) {
      _selectedBookingClass = 'Premium';
    } else if (initialSelection == 'Economy' && widget.economyOffer != null) {
      _selectedBookingClass = 'Economy';
    } else {
      // Fallback to whatever is available
      if (widget.businessOffer != null) {
        _selectedBookingClass = 'Business';
      } else if (widget.premiumOffer != null) {
        _selectedBookingClass = 'Premium';
      } else if (widget.economyOffer != null) {
        _selectedBookingClass = 'Economy';
      }
    }
  }

  String _formatTime(String isoString) {
    final dt = DateTime.parse(isoString).toLocal();
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String _formatDate(String isoString) {
    final dt = DateTime.parse(isoString).toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _formatDuration(String isoDuration) {
    // Simple parser for PT2H30M format
    // Note: A robust parser would be better, but this works for standard Amadeus output
    String duration = isoDuration.replaceAll('PT', '');
    String hours = '0';
    String minutes = '0';
    
    if (duration.contains('H')) {
      final parts = duration.split('H');
      hours = parts[0];
      if (parts.length > 1) {
        duration = parts[1];
      } else {
        duration = '';
      }
    }
    if (duration.contains('M')) {
      minutes = duration.split('M')[0];
    }
    
    return '${hours}h ${minutes}m';
  }

  Widget _buildClassColumn({
    required BuildContext context,
    required FlightOffer? offer,
    required String type, // 'Business', 'Premium', 'Economy'
  }) {
    Color color;
    Color bgColor;
    String defaultTitle;
    
    switch (type) {
      case 'Business':
        color = const Color(0xFF9C27B0);
        bgColor = const Color(0xFFF3E5F5);
        defaultTitle = 'Business Class';
        break;
      case 'Premium':
        color = Colors.indigo;
        bgColor = Colors.indigo.shade50;
        defaultTitle = 'Premium Economy';
        break;
      default:
        color = const Color(0xFF2196F3);
        bgColor = const Color(0xFFE3F2FD);
        defaultTitle = 'Economy Class';
    }

    final title = offer?.cabinName ?? defaultTitle;
    final btnText = 'Book $title';

    if (offer == null) {
      return Expanded(
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 8),
              const Text('Not Available', style: TextStyle(color: Colors.grey, fontSize: 10)),
            ],
          ),
        ),
      );
    }

    final itinerary = offer.itineraries.first;
    final firstSeg = itinerary.segments.first;
    final stops = itinerary.segments.length - 1;

    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: bgColor.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with Price
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(11),
                  topRight: Radius.circular(11),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.white, 
                      fontWeight: FontWeight.bold, 
                      fontSize: (type == 'Business' || type == 'Premium') ? 18 : 12
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${offer.price.currency} ${NumberFormat('#,###').format(double.tryParse(offer.price.displayTotal)?.floor() ?? 0)}',
                        style: TextStyle(
                          color: Colors.white, 
                          fontWeight: FontWeight.bold, 
                          fontSize: (type == 'Business' || type == 'Premium') ? 28 : 16
                        ),
                      ),
                      if (type == 'Business')
                        const Text(
                          'AMEX 5x Points',
                          style: TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.bold),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Outbound
                  _buildFlightLeg(
                    icon: Icons.flight_takeoff,
                    label: 'Outbound',
                    time: _formatTime(firstSeg.departure.at),
                    date: _formatDate(firstSeg.departure.at),
                    stops: stops,
                    duration: _formatDuration(itinerary.duration),
                    color: color,
                  ),
                  const SizedBox(height: 12),
                  // Return (if exists)
                  if (offer.itineraries.length > 1) ...[
                    _buildFlightLeg(
                      icon: Icons.flight_land,
                      label: 'Return',
                      time: _formatTime(offer.itineraries[1].segments.first.departure.at),
                      date: _formatDate(offer.itineraries[1].segments.first.departure.at),
                      stops: offer.itineraries[1].segments.length - 1,
                      duration: _formatDuration(offer.itineraries[1].duration),
                      color: color,
                    ),
                    const SizedBox(height: 16),
                  ],
                  
                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _showBooking = true;
                          _selectedBookingClass = type;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(btnText, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlightLeg({
    required IconData icon,
    required String label,
    required String time,
    required String date,
    required int stops,
    required String duration,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 2),
            Text(time, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text(date, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
            Text(
              stops == 0 ? 'Direct • $duration' : '$stops stop(s) • $duration',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTimingComparison() {
    final upperOffer = widget.businessOffer ?? widget.premiumOffer;
    if (upperOffer == null || widget.economyOffer == null) return const SizedBox.shrink();
    
    final upperLabel = widget.businessOffer != null ? 'Business' : 'Premium';
    
    // Compare first itinerary
    final upperItin = upperOffer.itineraries.first;
    final ecoItin = widget.economyOffer!.itineraries.first;
    
    final upperDep = DateTime.parse(upperItin.segments.first.departure.at);
    final ecoDep = DateTime.parse(ecoItin.segments.first.departure.at);
    
    final upperArr = DateTime.parse(upperItin.segments.last.arrival.at);
    final ecoArr = DateTime.parse(ecoItin.segments.last.arrival.at);
    
    final upperDur = upperArr.difference(upperDep);
    final ecoDur = ecoArr.difference(ecoDep);
    
    final diffDep = upperDep.difference(ecoDep).inMinutes.abs() > 30;
    final diffArr = upperArr.difference(ecoArr).inMinutes.abs() > 30;
    
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.pink.shade50.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.pink.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.access_time, size: 16, color: Colors.purple),
              const SizedBox(width: 8),
              Text('Timing Comparison: $upperLabel vs Economy', style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          _buildComparisonRow('Departure Time', 
            '$upperLabel: ${_formatTime(upperItin.segments.first.departure.at)}',
            'Economy: ${_formatTime(ecoItin.segments.first.departure.at)}',
            diffDep ? 'Different Times' : 'Same Time',
            diffDep ? Colors.orange : Colors.grey,
          ),
          const Divider(),
          _buildComparisonRow('Arrival Time', 
            '$upperLabel: ${_formatTime(upperItin.segments.last.arrival.at)}',
            'Economy: ${_formatTime(ecoItin.segments.last.arrival.at)}',
            diffArr ? 'Different Times' : 'Same Time',
            diffArr ? Colors.orange : Colors.grey,
          ),
          const Divider(),
          _buildComparisonRow('Flight Duration', 
            '$upperLabel: ${upperDur.inHours}h ${upperDur.inMinutes.remainder(60)}m',
            'Economy: ${ecoDur.inHours}h ${ecoDur.inMinutes.remainder(60)}m',
            upperDur < ecoDur ? '$upperLabel is Faster' : (ecoDur < upperDur ? 'Economy is Faster' : 'Same Duration'),
            Colors.blue,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 16, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Different Flights: $upperLabel and economy might be on separate flights.',
                    style: const TextStyle(fontSize: 11, color: Colors.blue),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonRow(String title, String val1, String val2, String badge, Color badgeColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.flight_takeoff, size: 12, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(val1, style: const TextStyle(color: Colors.purple, fontSize: 11)),
                Text(val2, style: const TextStyle(color: Colors.blue, fontSize: 11)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingSection() {
    if (!_showBooking) return const SizedBox.shrink();

    FlightOffer? offer;
    if (_selectedBookingClass == 'Business') {
      offer = widget.businessOffer;
    } else if (_selectedBookingClass == 'Premium') {
      offer = widget.premiumOffer;
    } else {
      offer = widget.economyOffer;
    }
    
    if (offer == null) return const SizedBox.shrink();

    final options = BookingService.getBookingOptions(offer);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.open_in_new, size: 16, color: Colors.blue),
              const SizedBox(width: 8),
              const Text('Book this flight:', style: TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              ToggleButtons(
                isSelected: [
                  _selectedBookingClass == 'Business', 
                  _selectedBookingClass == 'Premium',
                  _selectedBookingClass == 'Economy'
                ],
                onPressed: (index) {
                  setState(() {
                    if (index == 0) {
                      _selectedBookingClass = 'Business';
                    } else if (index == 1) {
                      _selectedBookingClass = 'Premium';
                    } else {
                      _selectedBookingClass = 'Economy';
                    }
                  });
                },
                constraints: const BoxConstraints(minHeight: 30, minWidth: 80),
                borderRadius: BorderRadius.circular(8),
                selectedColor: Colors.white,
                fillColor: _selectedBookingClass == 'Business' ? Colors.purple : (_selectedBookingClass == 'Premium' ? Colors.indigo : Colors.blue),
                children: const [
                  Text('Business'),
                  Text('Premium'),
                  Text('Economy'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((opt) {
              final isDirect = opt.siteName.contains('(Direct)');
              return ActionChip(
                avatar: Icon(
                  isDirect ? Icons.verified : Icons.public, 
                  size: 16, 
                  color: isDirect ? Colors.green : Colors.blue
                ),
                label: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          opt.siteName, 
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDirect ? Colors.green.shade700 : Colors.black87
                          )
                        ),
                        if (isDirect) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.copy, size: 10, color: Colors.green.shade700),
                        ],
                      ],
                    ),
                    Text('${offer!.price.currency} ${NumberFormat('#,###').format(opt.price.floor())}', style: const TextStyle(fontSize: 10)),
                  ],
                ),
                onPressed: () {
                  if (isDirect) {
                    final details = _getFlightDetailsText(offer!);
                    Clipboard.setData(ClipboardData(text: details));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Opening airline site... Flight details copied to clipboard for easy pasting!'),
                        duration: Duration(seconds: 4),
                      ),
                    );
                  }
                  BookingService.launchBooking(opt);
                },
                backgroundColor: isDirect ? Colors.green.shade50 : Colors.white,
                side: BorderSide(color: isDirect ? Colors.green.shade200 : Colors.grey.shade300),
                padding: const EdgeInsets.all(8),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Tip: Book Direct for AMEX points & better support.',
                  style: TextStyle(fontSize: 10, color: Colors.blue, fontWeight: FontWeight.bold),
                ),
              ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      final details = _getFlightDetailsText(offer!);
                      Clipboard.setData(ClipboardData(text: details));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Flight details copied to clipboard')),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 14),
                    label: const Text('Copy', style: TextStyle(fontSize: 10)),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () {
                      final details = _getFlightDetailsText(offer!);
                      // ignore: deprecated_member_use
                      Share.share(
                        details, 
                        subject: 'Flight Deal: ${offer.itineraries.first.segments.first.departure.iataCode} to ${offer.itineraries.first.segments.last.arrival.iataCode}'
                      );
                    },
                    icon: const Icon(Icons.share, size: 14),
                    label: const Text('Share', style: TextStyle(fontSize: 10)),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getFlightDetailsText(FlightOffer offer) {
    final itinerary = offer.itineraries.first;
    final firstSegment = itinerary.segments.first;
    final lastSegment = itinerary.segments.last;
    final airline = airlineNames[firstSegment.carrierCode] ?? firstSegment.carrierCode;
    
    String text = 'Flight Details:\n';
    text += 'Route: ${firstSegment.departure.iataCode} to ${lastSegment.arrival.iataCode}\n';
    text += 'Date: ${firstSegment.departure.at.split('T')[0]}\n';
    text += 'Cabin: ${offer.cabinName}\n';
    text += 'Airline: $airline\n';
    text += 'Price: ${offer.price.currency} ${offer.price.displayTotal}\n';
    text += 'Flight Numbers: ${itinerary.segments.map((s) => '${s.carrierCode}${s.number}').join(', ')}';
    
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final mainOffer = widget.businessOffer ?? widget.premiumOffer ?? widget.economyOffer;
    if (mainOffer == null) return const SizedBox.shrink();

    final firstSeg = mainOffer.itineraries.first.segments.first;
    final lastSeg = mainOffer.itineraries.first.segments.last;
    final airlineName = airlineNames[firstSeg.carrierCode] ?? firstSeg.carrierCode;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Main Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.flight, color: Colors.blue),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${firstSeg.departure.iataCode} ➔ ${lastSeg.arrival.iataCode}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    Text(
                      '$airlineName • ${firstSeg.carrierCode} ${firstSeg.number}',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                    if (mainOffer.source == 'Split Ticket')
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.orange.shade300),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.call_split, size: 10, color: Colors.orange),
                            SizedBox(width: 4),
                            Text(
                              'One-Way Hack (Split Ticket)',
                              style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                const Icon(Icons.access_time, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  _formatDuration(mainOffer.itineraries.first.duration),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Triple Columns
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildClassColumn(context: context, offer: widget.businessOffer, type: 'Business'),
                _buildClassColumn(context: context, offer: widget.premiumOffer, type: 'Premium'),
                _buildClassColumn(context: context, offer: widget.economyOffer, type: 'Economy'),
              ],
            ),
          ),

          // Timing Comparison
          if ((widget.businessOffer != null || widget.premiumOffer != null) && widget.economyOffer != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _buildTimingComparison(),
            ),

          // AI Insight Section
          _buildAIInsightSection(),

          // Booking Section
          _buildBookingSection(),
        ],
      ),
    );
  }

  Widget _buildAIInsightSection() {
    final mainOffer = widget.businessOffer ?? widget.premiumOffer ?? widget.economyOffer;
    if (mainOffer == null || mainOffer.score == null) {
      return const SizedBox.shrink();
    }

    Color scoreColor = Colors.grey;
    if (mainOffer.score! >= 80) {
      scoreColor = Colors.green;
    } else if (mainOffer.score! >= 60) {
      scoreColor = Colors.orange;
    } else {
      scoreColor = Colors.red;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scoreColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: scoreColor, size: 18),
              const SizedBox(width: 8),
              Text(
                'AI Deal Analysis: ${mainOffer.label ?? "Scoring..."}',
                style: TextStyle(
                  color: scoreColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scoreColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Score: ${mainOffer.score}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            mainOffer.aiExplanation ?? 'Analyzing this deal with Gemini...',
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
