import 'package:flutter/material.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/presentation/widgets/profile_widgets.dart';
import 'package:woodyz/features/auth/data/auth_service.dart';
import 'package:woodyz/features/auth/presentation/pages/settings.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:lottie/lottie.dart';
import 'package:woodyz/core/utils/location_data.dart';

class Profile extends StatefulWidget {
  final Customer? c;
  final Artisan? a;
  const Profile({super.key, this.c, this.a});

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  late dynamic u;
  String? _editingField;
  final TextEditingController _editController = TextEditingController();
  bool _isUpdating = false;
  bool _isUpdatingAvatar = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _editController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(String label) async {
    final newValue = _editController.text.trim();
    if (newValue.isEmpty && label != "Bio") {
      showAppMessage(context, "Please enter a value for $label.");
      return;
    }

    setState(() => _isUpdating = true);

    final authProvider = AuthService();
    try {
      final success = await authProvider.updateUserField(
        userId: u.id,
        role: u.role,
        label: label,
        value: newValue,
      );

      if (!mounted) return;

      if (!success) {
        setState(() => _isUpdating = false);
        showAppMessage(
          context,
          authProvider.lastError ??
              "Unable to update $label. Please try again.",
        );
        return;
      }

      String? defaultCity;
      if (label == "Country") {
        final cities = LocationData.getCitiesForCountry(newValue);
        if (cities != null && cities.isNotEmpty && !cities.contains(u.location)) {
          defaultCity = cities.first;
        }
      }

      bool citySynced = true;
      String? cityError;
      if (defaultCity != null) {
        final syncProvider = AuthService();
        citySynced = await syncProvider.updateUserField(
          userId: u.id,
          role: u.role,
          label: "Location",
          value: defaultCity,
        );
        cityError = syncProvider.lastError;
      }

      if (!mounted) return;

      setState(() {
        if (label == "Phone") u.phone = newValue;
        if (label == "Address") u.address = newValue;
        if (label == "Instagram") u.instagram = newValue;
        if (label == "Bio") u.bio = newValue;
        if (label == "Location") u.location = newValue;
        if (label == "Country") {
          u.country = newValue;
          if (defaultCity != null) u.location = defaultCity;
        }
        if (label == "Skills") {
          (u as Artisan).skills = newValue
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
        }
        _editingField = null;
        _isUpdating = false;
      });

      if (!citySynced) {
        showAppMessage(
          context,
          "Country updated, but your city couldn't be updated. ${cityError ?? 'Please set it manually.'}",
        );
      } else {
        showAppMessage(context, "$label updated successfully!");
      }
    } catch (e) {
      debugPrint('Update profile error: $e');
      if (mounted) {
        setState(() => _isUpdating = false);
        showAppError(
          context,
          e,
          fallback: "Unable to update $label. Please try again.",
        );
      }
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    if (_isUpdatingAvatar) return;
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        imageQuality: 80,
      );
      if (image == null || !mounted) return;

      setState(() => _isUpdatingAvatar = true);
      final authProv = AuthService();
      final String? newUrl = await authProv.updateAvatar(
        File(image.path),
        u.id,
      );

      if (!mounted) return;

      if (newUrl != null) {
        setState(() {
          u.avatarUrl = newUrl;
          _isUpdatingAvatar = false;
        });
        showAppMessage(context, "Profile image updated successfully!");
      } else {
        setState(() => _isUpdatingAvatar = false);
        showAppMessage(
          context,
          authProv.lastError ??
              "Unable to update profile image. Please try again.",
        );
      }
    } catch (e) {
      debugPrint("Pick image error: $e");
      if (mounted) {
        setState(() => _isUpdatingAvatar = false);
        showAppError(
          context,
          e,
          fallback: "Unable to update profile image. Please try again.",
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    u = widget.a ?? widget.c;
  }
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Stack(
      children: [
        SingleChildScrollView(
          child: Column(
            children: [
              Center(
                child: Column(
                  children: [
                    const SizedBox(height: 50,),
                    Stack(
                      children: [
                        PImage(imageUrl: u.avatarUrl),
                        if (_isUpdatingAvatar)
                          Positioned.fill(
                            child: Container(
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black26,
                              ),
                              child: Center(
                                child: SizedBox(
                                  height: 60,
                                  width: 60,
                                  child: RepaintBoundary(
                                    child: FittedBox(
                                      fit: BoxFit.contain,
                                      child: Lottie.asset(
                                        'assets/animations/progressloading.json',
                                        key: const ValueKey('profile_avatar_lottie'),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _isUpdatingAvatar ? null : _pickAndUploadAvatar,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: theme.colorScheme.surface, width: 2),
                              ),
                              child: Icon(
                                Icons.edit, 
                                color: theme.colorScheme.onPrimary, 
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      u.fullName, 
                      style: TextStyle(
                        fontWeight: FontWeight.bold, 
                        fontFamily: "Saira", 
                        fontSize: 25, 
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      u.role == "customer" ? "Customer" : "Artisan", 
                      style: TextStyle(color: theme.colorScheme.primary, fontFamily: "Saira"),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (u is Customer) ...[
                      _buildProfileRow(context, "Phone", u.phone ?? "N/A"),
                    ] else if (u is Artisan) ...[
                      _buildProfileRow(context, "Bio", u.bio ?? "N/A"),
                      const SizedBox(height: 15),
                      _buildProfileRow(context, "Address", u.address ?? "N/A"),
                      const SizedBox(height: 15),
                      _buildProfileRow(context, "Instagram", u.instagram ?? "N/A"),
                      const SizedBox(height: 15),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Skills", 
                            style: TextStyle(
                              fontWeight: FontWeight.bold, 
                              fontSize: 15, 
                              color: theme.colorScheme.primary, 
                              fontFamily: "Saira",
                            ),
                          ),
                          if (_editingField == "Skills")
                            IconButton(
                              onPressed: _isUpdating ? null : () => _handleSave("Skills"),
                              icon: Icon(Icons.check_circle, color: theme.colorScheme.primary, size: 22),
                            )
                          else
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _editingField = "Skills";
                                  _editController.text = (u as Artisan).skills.join(", ");
                                });
                              },
                              icon: Icon(Icons.edit, color: theme.colorScheme.onSurface.withValues(alpha: 0.5), size: 18),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      if (_editingField == "Skills")
                         TextField(
                          controller: _editController,
                          autofocus: true,
                          style: TextStyle(fontFamily: "Saira", color: theme.colorScheme.onSurface),
                          decoration: InputDecoration(
                            hintText: "Skill1, Skill2...",
                            hintStyle: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
                            border: UnderlineInputBorder(borderSide: BorderSide(color: theme.colorScheme.primary)),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: (u as Artisan).skills.map((skill) => Chip(
                            label: Text(
                              skill, 
                              style: TextStyle(
                                fontSize: 10, 
                                color: theme.brightness == Brightness.dark ? Colors.white : theme.colorScheme.onSurface,
                              ),
                            ),
                            backgroundColor: theme.colorScheme.surface,
                            side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                            padding: EdgeInsets.zero,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          )).toList(),
                        ),
                    ],
                    const SizedBox(height: 15),
                    _buildProfileRow(context, "Location", u.location),
                    const SizedBox(height: 15),
                    _buildProfileRow(context, "Country", u.country),
                  ],
                ),
              ),
              const SizedBox(height: 30,),
              const Preferences()
            ],
          ),
        ),
        Positioned(
          top: 10,
          right: 10,
          child: IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsPage()),
              );
            }, 
            icon: Icon(Icons.settings, color: theme.colorScheme.onSurface),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileRow(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    final isEditing = _editingField == label;
    final primaryColor = theme.colorScheme.primary;
    final locationCities = label == "Location"
        ? LocationData.getCitiesForCountry(u.country)
        : null;

    return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label, 
              style: TextStyle(
                fontWeight: FontWeight.bold, 
                fontFamily: "Saira", 
                fontSize: 15, 
                color: primaryColor,
              ),
            ),
          ),
          Expanded(
            child: isEditing 
              ? (label == "Location" 
                  ? (locationCities != null && locationCities.isNotEmpty
                      ? DropdownButtonFormField<String>(
                          initialValue: locationCities.contains(value)
                              ? value
                              : locationCities.first,
                          dropdownColor: theme.colorScheme.surface,
                          menuMaxHeight: 300,
                          style: TextStyle(
                            fontWeight: FontWeight.bold, 
                            fontFamily: "Saira", 
                            fontSize: 15, 
                            color: theme.colorScheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            border: UnderlineInputBorder(borderSide: BorderSide(color: primaryColor)),
                          ),
                          items: locationCities
                              .map<DropdownMenuItem<String>>((String val) {
                            return DropdownMenuItem<String>(
                              value: val,
                              child: Text(val),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _editController.text = newValue;
                              });
                            }
                          },
                        )
                      : TextField(
                          controller: _editController,
                          autofocus: true,
                          style: TextStyle(
                            fontWeight: FontWeight.bold, 
                            fontFamily: "Saira", 
                            fontSize: 15, 
                            color: theme.colorScheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: "Enter your city",
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            border: UnderlineInputBorder(borderSide: BorderSide(color: primaryColor)),
                          ),
                        ))
                  : label == "Country"
                      ? DropdownButtonFormField<String>(
                          initialValue: LocationData.getCountries().contains(value) ? value : 'Lebanon',
                          dropdownColor: theme.colorScheme.surface,
                          menuMaxHeight: 300,
                          style: TextStyle(
                            fontWeight: FontWeight.bold, 
                            fontFamily: "Saira", 
                            fontSize: 15, 
                            color: theme.colorScheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            border: UnderlineInputBorder(borderSide: BorderSide(color: primaryColor)),
                          ),
                          items: LocationData.getCountries().map<DropdownMenuItem<String>>((String val) {
                            return DropdownMenuItem<String>(
                              value: val,
                              child: Text(val),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _editController.text = newValue;
                              });
                            }
                          },
                        )
                      : TextField(
                          controller: _editController,
                          autofocus: true,
                          style: TextStyle(
                            fontWeight: FontWeight.bold, 
                            fontFamily: "Saira", 
                            fontSize: 15, 
                            color: theme.colorScheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            border: UnderlineInputBorder(borderSide: BorderSide(color: primaryColor)),
                          ),
                        ))
              : Text(
                  value, 
                  style: TextStyle(
                    fontWeight: FontWeight.bold, 
                    fontFamily: "Saira", 
                    fontSize: 15, 
                    color: theme.colorScheme.onSurface,
                  ),
                ),
          ),
          IconButton(
            onPressed: _isUpdating ? null : () {
              if (isEditing) {
                _handleSave(label);
              } else {
                setState(() {
                  _editingField = label;
                  String initialVal = value == "N/A" ? "" : value;
                  
                  // Validation for dynamic dropdowns
                  if (label == "Location") {
                    final cities = LocationData.getCitiesForCountry(u.country);
                    if (cities != null &&
                        cities.isNotEmpty &&
                        !cities.contains(initialVal)) {
                      initialVal = cities.first;
                    }
                  } else if (label == "Country") {
                    if (!LocationData.getCountries().contains(initialVal)) {
                      initialVal = "Lebanon";
                    }
                  }
                  
                  _editController.text = initialVal;
                });
              }
            },
            icon: isEditing 
              ? (_isUpdating 
                  ? SizedBox(
                      height: 30,
                      width: 30,
                      child: RepaintBoundary(
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: Lottie.asset(
                            'assets/animations/progressloading.json',
                            key: const ValueKey('profile_field_lottie'),
                          ),
                        ),
                      ),
                    ) 
                  : Icon(Icons.check_circle, color: primaryColor, size: 22))
              : Icon(Icons.edit, color: theme.colorScheme.onSurface.withValues(alpha: 0.5), size: 18),
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.all(8),
          ),
        ]
    );
  }
}
