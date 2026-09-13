class User {
  String id;
  String username;
  String fullName;
  String? avatarUrl;
  String role;
  String? phone;
  String location;
  String country;
  String? bio;

  User({
    this.id = '',
    required this.username,
    required this.fullName,
    this.avatarUrl,
    required this.role,
    this.phone,
    required this.location,
    this.country = 'Lebanon',
    this.bio,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      username: json['username'] ?? '',
      fullName: json['full_name'] ?? '',
      avatarUrl: json['avatar_url'],
      role: json['role'] ?? 'customer',
      phone: json['phone'],
      location: json['location'] ?? '',
      country: json['country'] ?? 'Lebanon',
      bio: json['bio'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'role': role,
      'phone': phone,
      'location': location,
      'country': country,
      'bio': bio,
      // 'address' is excluded here because it might not exist in the profiles table for everyone
    };
  }

  /// Use this for inserting/updating the base profiles table
  Map<String, dynamic> toProfileJson() {
    return toJson();
  }
}

class Customer extends User {
  Customer({
    required super.id,
    required super.username,
    required super.fullName,
    super.avatarUrl,
    super.phone,
    required super.location,
    super.country = 'Lebanon',
  }) : super(role: 'customer');

  factory Customer.fromProfile(User profile, {String? address}) {
    return Customer(
      id: profile.id,
      username: profile.username,
      fullName: profile.fullName,
      avatarUrl: profile.avatarUrl,
      phone: profile.phone,
      location: profile.location,
      country: profile.country,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    final map = super.toJson();
    return map;
  }
}

class Artisan extends User {
  List<String> skills;
  double rating;
  String? instagram;
  String? address;

  Artisan({
    required super.id,
    required super.username,
    required super.fullName,
    super.avatarUrl,
    super.phone,
    required super.location,
    super.country = 'Lebanon',
    super.bio,
    this.skills = const [],
    this.address,
    this.rating = 0.0,
    this.instagram,
  }) : super(role: 'artisan');

  factory Artisan.fromProfile(User profile, {
    String? bio,
    List<String> skills = const [],
    String? address,
    double rating = 0.0,
    String? instagram
  }) {
    return Artisan(
      id: profile.id,
      username: profile.username,
      fullName: profile.fullName,
      avatarUrl: profile.avatarUrl,
      phone: profile.phone,
      location: profile.location,
      country: profile.country,
      bio: bio ?? profile.bio,
      skills: skills,
      address: address,
      rating: rating,
      instagram: instagram
    );
  }

  factory Artisan.fromJson(Map<String, dynamic> json) {
    final profile = User.fromJson(json);
    final artisanData = json['artisans'] != null ? 
        (json['artisans'] is List ? json['artisans'][0] : json['artisans']) : null;
    
    return Artisan.fromProfile(
      profile,
      bio: artisanData?['bio'],
      skills: artisanData?['skills'] != null ? List<String>.from(artisanData['skills']) : [],
      address: artisanData?['address'],
      rating: (artisanData?['rating'] ?? 0.0).toDouble(),
      instagram: (artisanData?['insta_username'])
    );
  }

  Map<String, dynamic> toArtisanJson() {
    return {
      'id': id,
      'bio': bio,
      'skills': skills,
      'address': address,
      'rating': rating,
      'insta_username' : instagram
    };
  }

  @override
  String toString() {
    return 'Artisan(id: $id, username: $username, fullName: $fullName, instagram: $instagram, avatarUrl: $avatarUrl, rating: $rating, bio: $bio, skills: $skills, location: $location, address: $address)';
  }
}
