import 'package:flutter/material.dart';
import 'package:woodyz/features/auth/domain/entities/auth_entities.dart';
import 'package:woodyz/core/utils/location_data.dart';

class CountrySelector extends StatefulWidget {
  final User user;
  final VoidCallback? onChanged;
  
  const CountrySelector({super.key, required this.user, this.onChanged});

  @override
  State<CountrySelector> createState() => _CountrySelectorState();
}

class _CountrySelectorState extends State<CountrySelector> {
  String? selectedValue;
  final List<String> _countries = LocationData.getCountries();

  @override
  void initState() {
    super.initState();
    final initialCountry = widget.user.country;
    selectedValue = _countries.contains(initialCountry)
        ? initialCountry
        : (_countries.contains('Lebanon')
            ? 'Lebanon'
            : (_countries.isNotEmpty ? _countries.first : null));
    if (selectedValue != null && widget.user.country != selectedValue) {
      widget.user.country = selectedValue!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Country",
          style: TextStyle(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            fontSize: 14,
            fontFamily: "Saira",
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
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
          child: DropdownButtonHideUnderline(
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
                    widget.user.country = newValue;
                  });
                  if (widget.onChanged != null) {
                    widget.onChanged!();
                  }
                }
              },
              items: _countries.map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: primaryColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.public_rounded, color: primaryColor, size: 16),
                      ),
                      const SizedBox(width: 12),
                      Text(value),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
