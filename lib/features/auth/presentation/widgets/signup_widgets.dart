import 'package:flutter/material.dart';
import 'package:woodyz/features/auth/domain/entities/auth_entities.dart';
import 'package:woodyz/core/utils/location_data.dart';

class Location extends StatefulWidget {
  final User user;
  final String country; // Pass country separately to detect changes
  const Location({super.key, required this.user, required this.country});
  @override
  State<Location> createState() => _LocationState();
}

class _LocationState extends State<Location> {
  String? selectedValue;
  late TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.user.location);
    _initializeValue();
  }

  void _initializeValue() {
    final cities = LocationData.getCitiesForCountry(widget.user.country);
    if (cities != null && cities.contains(widget.user.location)) {
      selectedValue = widget.user.location;
    } else if (cities != null && cities.isNotEmpty) {
      selectedValue = cities.first;
      widget.user.location = cities.first;
    } else {
      selectedValue = null;
    }
  }

  @override
  void didUpdateWidget(Location oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.country != widget.country) {
      setState(() {
        _initializeValue();
        if (selectedValue == null) {
          _textController.clear();
          widget.user.location = "";
        }
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final cities = LocationData.getCitiesForCountry(widget.user.country);
    
    // Sync selectedValue with current country's cities before building
    if (cities != null) {
      if (selectedValue == null || !cities.contains(selectedValue)) {
        selectedValue = cities.isNotEmpty ? cities.first : null;
        if (selectedValue != null) {
          widget.user.location = selectedValue!;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Location",
          style: TextStyle(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            fontSize: 14,
            fontFamily: "Saira",
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Container(
            key: ValueKey("${cities != null}_${widget.user.country}"),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.1), 
                width: 1.5
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: cities != null 
              ? DropdownButtonHideUnderline(
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedValue,
                    isExpanded: true,
                    menuMaxHeight: 300,
                    dropdownColor: theme.colorScheme.surface,
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: primaryColor),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: 16,
                      fontFamily: "Saira",
                    ),
                    borderRadius: BorderRadius.circular(16),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          selectedValue = newValue;
                          widget.user.location = newValue;
                        });
                      }
                    },
                    items: cities.map<DropdownMenuItem<String>>((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Row(
                          children: [
                            Icon(Icons.location_on_rounded, color: primaryColor, size: 18),
                            const SizedBox(width: 12),
                            Text(value),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                )
              : TextField(
                  controller: _textController,
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: 16,
                    fontFamily: "Saira",
                  ),
                  decoration: InputDecoration(
                    hintText: "Enter your city",
                    hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                      fontSize: 14,
                    ),
                    prefixIcon: Icon(Icons.location_city_rounded, color: primaryColor, size: 18),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (v) => widget.user.location = v,
                ),
          ),
        ),
      ],
    );
  }
}
