import 'package:flutter/material.dart';

import 'package:woodyz/features/auth/domain/entities/auth_entities.dart';
import 'package:woodyz/features/home/presentation/pages/art_home.dart';
import 'package:woodyz/features/home/presentation/pages/cust_home.dart';

/// Navigates to the home screen that matches the given profile's role.
void navigateBasedOnRole(
  BuildContext context,
  User profile, {
  Map<String, dynamic>? extraData,
}) {
  if (profile.role == 'customer') {
    final Customer c = profile is Customer
        ? profile
        : Customer.fromProfile(profile);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => Home(customer: c)),
      (route) => false,
    );
  } else if (profile.role == 'artisan') {
    final Artisan a;
    if (profile is Artisan) {
      a = profile;
    } else if (extraData != null) {
      a = Artisan.fromJson({...profile.toJson(), 'artisans': extraData});
    } else {
      a = Artisan.fromProfile(profile);
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => Arthome(artisan: a)),
      (route) => false,
    );
  }
}
