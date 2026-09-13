class LocationData {
  static const Map<String, List<String>> countryToCities = {
    'Lebanon': [
      'Beirut',
      'Tripoli',
      'Sidon',
      'Junieh',
      'Zahle',
      'Baalbek',
      'Byblos',
      'Nabatieh',
      'Mountain',
      'North',
      'South',
    ],
    'United Arab Emirates': [
      'Dubai',
      'Abu Dhabi',
      'Sharjah',
      'Ajman',
      'Ras Al Khaimah',
      'Fujairah',
      'Umm Al Quwain',
    ],
    'Saudi Arabia': [
      'Riyadh',
      'Jeddah',
      'Mecca',
      'Medina',
      'Dammam',
      'Khobar',
      'Abha',
      'Tabuk',
    ],
    'Jordan': [
      'Amman',
      'Zarqa',
      'Irbid',
      'Aqaba',
      'Madaba',
      'Salt',
    ],
    'Egypt': [
      'Cairo',
      'Alexandria',
      'Giza',
      'Sharm El Sheikh',
      'Hurghada',
      'Luxor',
      'Aswan',
    ],
    'Kuwait': [
      'Kuwait City',
      'Al Ahmadi',
      'Hawalli',
      'Al Farwaniyah',
    ],
    'Qatar': [
      'Doha',
      'Al Rayyan',
      'Al Wakrah',
      'Al Khor',
    ],
    'Oman': [
      'Muscat',
      'Salalah',
      'Sohar',
      'Nizwa',
    ],
    'Bahrain': [
      'Manama',
      'Riffa',
      'Muharraq',
    ],
    'Iraq': [
      'Baghdad',
      'Basra',
      'Erbil',
      'Najaf',
      'Mosul',
    ],
  };

  static List<String> getCountries() {
    return countryToCities.keys.toList()..sort();
  }

  static List<String>? getCitiesForCountry(String country) {
    return countryToCities[country];
  }
}
