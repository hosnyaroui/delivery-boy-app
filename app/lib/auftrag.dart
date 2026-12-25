enum Status {
  offen('Offen'),
  angenommen('Angenommen'),
  unterwegs('Unterwegs'),
  zugestellt('Zugestellt');

  const Status(this.text);
  final String text;
}

class Auftrag {
  const Auftrag({
    required this.id,
    required this.kunde,
    required this.adresse,
    required this.lat,
    required this.lng,
    required this.status,
  });

  factory Auftrag.ausJson(Map<String, dynamic> json) => Auftrag(
        id: json['id'] as String,
        kunde: json['kunde'] as String,
        adresse: json['adresse'] as String,
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        status: Status.values.byName(json['status'] as String),
      );

  final String id;
  final String kunde;
  final String adresse;
  final double lat;
  final double lng;
  final Status status;
}
