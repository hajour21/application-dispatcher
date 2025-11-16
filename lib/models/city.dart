class City {
  final String id;
  final String name;

  City({required this.id, required this.name});

  factory City.fromMap(String id, Map<String, dynamic> data) {
    return City(
      id: id,
      name: (data['name'] ?? '') as String,
    );
  }

  Map<String, dynamic> toMap() => {'name': name};
}
