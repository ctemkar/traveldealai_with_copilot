import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/flight_provider.dart';

class FlexibleDatesGrid extends StatelessWidget {
  final DateTime? departureDate;
  final DateTime? returnDate;
  final DateTime? centerDepartureDate;
  final DateTime? centerReturnDate;
  final String? travelClass;
  final Function(DateTime departure, DateTime? returnDate, String? suggestedClass)? onDateSelected;

  const FlexibleDatesGrid({
    super.key,
    this.departureDate,
    this.returnDate,
    this.centerDepartureDate,
    this.centerReturnDate,
    this.travelClass,
    this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<FlightProvider>(context);
    final prices = provider.flexiblePrices;
    final currencySymbol = _getCurrencySymbol(provider.currency);
    
    final gridDepDate = centerDepartureDate ?? departureDate;
    final gridRetDate = centerReturnDate ?? returnDate;

    if (gridDepDate == null) {
      return const SizedBox.shrink();
    }

    double? minPrice;
    double? maxPrice;
    double? minMainPrice;
    
    if (prices.isNotEmpty) {
      final isBizSearch = travelClass == 'BUSINESS' || travelClass == 'FIRST';
      final isPremSearch = travelClass == 'PREMIUM_ECONOMY';
      
      String targetClass = 'ECONOMY';
      if (isBizSearch) targetClass = 'BUSINESS';
      if (isPremSearch) targetClass = 'PREMIUM_ECONOMY';

      final mainPrices = prices.values.map((m) => m[targetClass]).where((p) => p != null).cast<double>().toList();
      if (mainPrices.isNotEmpty) {
        minMainPrice = mainPrices.reduce((a, b) => a < b ? a : b);
      }

      final heatmapScores = prices.values.map((m) {
        final main = m[targetClass];
        if (main == null) return null;
        
        // Tie-breaker logic: if main prices are equal, use the lower class as a secondary factor
        if (isBizSearch) {
          // Use Premium Economy as primary tie-breaker, then Economy
          final p = m['PREMIUM_ECONOMY'] ?? 1000000.0;
          final e = m['ECONOMY'] ?? 1000000.0;
          return main + (p * 0.0001) + (e * 0.0000001);
        } else if (isPremSearch) {
          final secondary = m['ECONOMY'] ?? 1000000.0;
          return main + (secondary * 0.0001);
        }
        return main;
      }).where((s) => s != null).cast<double>().toList();
          
      if (heatmapScores.isNotEmpty) {
        minPrice = heatmapScores.reduce((a, b) => a < b ? a : b);
        maxPrice = heatmapScores.reduce((a, b) => a > b ? a : b);
      }
    }

    return Center(
      child: SizedBox(
        width: 750,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              returnDate != null 
                  ? 'Flexible Dates (Dep vs Ret ±3 Days)' 
                  : 'Flexible Dates (±3 Days)',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            
            if (gridRetDate != null) ...[
              Padding(
                padding: const EdgeInsets.only(left: 74, bottom: 4),
                child: Row(
                  children: List.generate(7, (index) {
                    final date = gridRetDate.add(Duration(days: index - 3));
                    final isSelected = returnDate != null && 
                        date.year == returnDate!.year && 
                        date.month == returnDate!.month && 
                        date.day == returnDate!.day;
                    return Container(
                      width: 94,
                      margin: const EdgeInsets.only(right: 2),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E5F5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF7B1FA2) : const Color(0xFFCE93D8),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          DateFormat('MMM d').format(date),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? const Color(0xFF7B1FA2) : Colors.black87,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (gridRetDate != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      children: List.generate(7, (index) {
                        final date = gridDepDate.add(Duration(days: index - 3));
                        final isSelected = departureDate != null && 
                            date.year == departureDate!.year && 
                            date.month == departureDate!.month && 
                            date.day == departureDate!.day;
                        return Container(
                          width: 70,
                          height: 147,
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE3F2FD),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? Colors.blue.shade700 : Colors.blue.shade200,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              DateFormat('MMM d').format(date),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                color: isSelected ? Colors.blue.shade700 : Colors.black87,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                
                const SizedBox(width: 4),
                
                Expanded(
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      childAspectRatio: 0.65,
                      crossAxisSpacing: 2,
                      mainAxisSpacing: 2,
                    ),
                    itemCount: 49,
                    itemBuilder: (context, index) {
                      String key;
                      bool isSelected;
                      DateTime cellDep;
                      DateTime? cellRet;
                      
                      if (gridRetDate != null) {
                        final row = index ~/ 7;
                        final col = index % 7;
                        cellDep = gridDepDate.add(Duration(days: row - 3));
                        cellRet = gridRetDate.add(Duration(days: col - 3));
                        key = "${cellDep.toIso8601String().split('T')[0]}:${cellRet.toIso8601String().split('T')[0]}";
                        isSelected = departureDate != null && returnDate != null &&
                            cellDep.year == departureDate!.year && cellDep.month == departureDate!.month && cellDep.day == departureDate!.day &&
                            cellRet.year == returnDate!.year && cellRet.month == returnDate!.month && cellRet.day == returnDate!.day;
                      } else {
                        final offset = index - 24;
                        cellDep = gridDepDate.add(Duration(days: offset));
                        key = cellDep.toIso8601String().split('T')[0];
                        isSelected = departureDate != null &&
                            cellDep.year == departureDate!.year && cellDep.month == departureDate!.month && cellDep.day == departureDate!.day;
                      }

                      final priceMap = prices[key];
                      final businessPrice = priceMap?['BUSINESS'];
                      final premiumPrice = priceMap?['PREMIUM_ECONOMY'];
                      final economyPrice = priceMap?['ECONOMY'];
                      
                      final isBizSearch = travelClass == 'BUSINESS' || travelClass == 'FIRST';
                      final isPremSearch = travelClass == 'PREMIUM_ECONOMY';
                      
                      double? mainPrice;
                      if (isBizSearch) {
                        mainPrice = businessPrice ?? premiumPrice ?? economyPrice;
                      } else if (isPremSearch) {
                        mainPrice = premiumPrice ?? businessPrice ?? economyPrice;
                      } else {
                        mainPrice = economyPrice ?? premiumPrice ?? businessPrice;
                      }
                      
                      // Use the target class price for heatmap coloring if available
                      String targetClass = 'ECONOMY';
                      if (isBizSearch) {
                        targetClass = 'BUSINESS';
                      } else if (isPremSearch) {
                        targetClass = 'PREMIUM_ECONOMY';
                      }
                      
                      final basePrice = priceMap?[targetClass] ?? mainPrice;
                      double? heatmapPrice;
                      if (basePrice != null) {
                        if (isBizSearch) {
                          final p = priceMap?['PREMIUM_ECONOMY'] ?? 1000000.0;
                          final e = priceMap?['ECONOMY'] ?? 1000000.0;
                          heatmapPrice = basePrice + (p * 0.0001) + (e * 0.0000001);
                        } else if (isPremSearch) {
                          final secondary = priceMap?['ECONOMY'] ?? 1000000.0;
                          heatmapPrice = basePrice + (secondary * 0.0001);
                        } else {
                          heatmapPrice = basePrice;
                        }
                      }

                      final isBestDeal = heatmapPrice != null && minPrice != null && heatmapPrice == minPrice;
                      final isGoodDeal = basePrice != null && minMainPrice != null && basePrice == minMainPrice;
                      
                      Color bgColor = Colors.white;
                      if (heatmapPrice != null && minPrice != null && maxPrice != null) {
                        if (isBestDeal) {
                          bgColor = Colors.green.shade400; // Dark green for the absolute best deal
                        } else if (isGoodDeal) {
                          bgColor = Colors.green.shade100; // Light green for others with same base price
                        } else if (minPrice == maxPrice) {
                           bgColor = Colors.green.shade100;
                        } else {
                          final ratio = (heatmapPrice - minPrice) / (maxPrice - minPrice);
                          if (ratio < 0.3) {
                            bgColor = Color.lerp(Colors.green.shade200, Colors.green.shade50, ratio / 0.3)!;
                          } else if (ratio < 0.7) {
                            bgColor = Color.lerp(Colors.yellow.shade100, Colors.orange.shade100, (ratio - 0.3) / 0.4)!;
                          } else {
                            bgColor = Color.lerp(Colors.orange.shade100, Colors.red.shade100, (ratio - 0.7) / 0.3)!;
                          }
                        }
                      }

                      return Material(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(4),
                        child: InkWell(
                          onTap: () {
                            if (onDateSelected != null) {
                              // Determine which class had the lowest price to suggest it
                              String? suggestedClass;
                              final e = economyPrice ?? double.infinity;
                              final p = premiumPrice ?? double.infinity;
                              final b = businessPrice ?? double.infinity;
                              
                              // Use tie-breaker logic for suggestion to match heatmap
                              // Consistent with heatmapScores calculation
                              final scoreB = b == double.infinity ? double.infinity : b + (p == double.infinity ? 1000000.0 : p) * 0.0001 + (e == double.infinity ? 1000000.0 : e) * 0.0000001;
                              final scoreP = p == double.infinity ? double.infinity : p + (e == double.infinity ? 1000000.0 : e) * 0.0001;
                              final scoreE = e;

                              if (scoreB <= scoreP && scoreB <= scoreE && b != double.infinity) {
                                suggestedClass = 'BUSINESS';
                              } else if (scoreP <= scoreE && scoreP <= scoreB && p != double.infinity) {
                                suggestedClass = 'PREMIUM_ECONOMY';
                              } else if (e != double.infinity) {
                                suggestedClass = 'ECONOMY';
                              }
                              
                              onDateSelected!(cellDep, cellRet, suggestedClass);
                            }
                          },
                          borderRadius: BorderRadius.circular(4),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: isBestDeal ? Colors.green.shade700 : (isSelected ? Colors.blue : Colors.grey.shade300),
                                width: isBestDeal || isSelected ? 2 : 0.5,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (isBestDeal)
                                  const Text(
                                    '★ BEST', 
                                    style: TextStyle(
                                      fontSize: 7, 
                                      fontWeight: FontWeight.bold, 
                                      color: Color(0xFF2E7D32)
                                    )
                                  ),
                                if (isBizSearch) ...[
                                  _buildPriceDisplay(businessPrice, 'Biz', true, currencySymbol, provider.isGridLoading),
                                  _buildPriceDisplay(premiumPrice, 'Prem', false, currencySymbol, provider.isGridLoading),
                                  _buildPriceDisplay(economyPrice, 'Eco', false, currencySymbol, provider.isGridLoading),
                                ] else if (isPremSearch) ...[
                                  _buildPriceDisplay(premiumPrice, 'Prem', true, currencySymbol, provider.isGridLoading),
                                  _buildPriceDisplay(businessPrice, 'Biz', false, currencySymbol, provider.isGridLoading),
                                  _buildPriceDisplay(economyPrice, 'Eco', false, currencySymbol, provider.isGridLoading),
                                ] else ...[
                                  _buildPriceDisplay(economyPrice, 'Eco', true, currencySymbol, provider.isGridLoading),
                                  _buildPriceDisplay(premiumPrice, 'Prem', false, currencySymbol, provider.isGridLoading),
                                  _buildPriceDisplay(businessPrice, 'Biz', false, currencySymbol, provider.isGridLoading),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(width: 12, height: 12, color: Colors.green.shade100),
                const SizedBox(width: 4),
                const Text('Cheapest'),
                const SizedBox(width: 16),
                Container(width: 12, height: 12, color: Colors.red.shade100),
                const SizedBox(width: 4),
                const Text('Expensive'),
                const SizedBox(width: 16),
                Container(
                  width: 12, 
                  height: 12, 
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.blue, width: 2),
                  ),
                ),
                const SizedBox(width: 4),
                const Text('Selected Date'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceDisplay(double? price, String label, bool isPrimary, String currencySymbol, bool isLoading) {
    if (price != null) {
      final formatter = NumberFormat('#,###');
      final formattedPrice = formatter.format(price.floor());
      final isBiz = label == 'Biz';
      final isPrem = label == 'Prem';
      
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: isBiz ? 14 : (isPrem ? 13 : (isPrimary ? 11 : 10)),
                  color: isBiz 
                      ? const Color(0xFF9C27B0) 
                      : (isPrem ? Colors.indigo : (isPrimary ? Colors.black87 : Colors.grey.shade600)),
                  fontWeight: isBiz || isPrem || isPrimary ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$currencySymbol$formattedPrice',
                style: TextStyle(
                  fontWeight: isBiz || isPrem || isPrimary ? FontWeight.bold : FontWeight.normal,
                  color: isBiz 
                      ? const Color(0xFF9C27B0) 
                      : (isPrem ? Colors.indigo : (isPrimary ? Colors.black : Colors.black54)),
                  fontSize: isBiz ? 18 : (isPrem ? 16 : (isPrimary ? 14 : 12)),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (isLoading) {
      return isPrimary 
          ? const SizedBox(width: 8, height: 8, child: CircularProgressIndicator(strokeWidth: 1))
          : const SizedBox.shrink();
    } else {
      return const SizedBox.shrink();
    }
  }

  String _getCurrencySymbol(String code) {
    switch (code) {
      case 'USD': return '\$';
      case 'EUR': return '€';
      case 'GBP': return '£';
      case 'JPY': return '¥';
      case 'INR': return '₹';
      case 'THB': return '฿';
      case 'SGD': return 'S\$';
      case 'AED': return 'د.إ';
      case 'AUD': return 'A\$';
      case 'CAD': return 'C\$';
      default: return code;
    }
  }
}
