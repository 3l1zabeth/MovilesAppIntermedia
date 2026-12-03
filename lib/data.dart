import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReportType { lost, found }

class LostReport {
  const LostReport({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.location,
    required this.date,
    required this.phone,
    required this.ownerEmail,
    required this.ownerName,
    required this.type,
    this.imagePath,
    this.resolved = false,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String location;
  final DateTime date;
  final String phone;
  final String ownerEmail;
  final String ownerName;
  final ReportType type;
  final String? imagePath;
  final bool resolved;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'location': location,
    'date': date.toIso8601String(),
    'phone': phone,
    'ownerEmail': ownerEmail,
    'ownerName': ownerName,
    'type': type.name,
    'imagePath': imagePath,
    'resolved': resolved,
  };

  factory LostReport.fromJson(Map<String, dynamic> json) => LostReport(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    category: json['category'] as String,
    location: json['location'] as String,
    date: DateTime.parse(json['date'] as String),
    phone: json['phone'] as String? ?? '',
    ownerEmail: json['ownerEmail'] as String,
    ownerName: json['ownerName'] as String? ?? 'Usuario',
    type: ReportType.values.byName(json['type'] as String),
    imagePath: json['imagePath'] as String?,
    resolved: json['resolved'] as bool? ?? false,
  );
}

class Client {
  const Client({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.notes,
    required this.ownerEmail,
  });

  final String id;
  final String name;
  final String phone;
  final String email;
  final String notes;
  final String ownerEmail;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'notes': notes,
    'ownerEmail': ownerEmail,
  };

  factory Client.fromJson(Map<String, dynamic> json) => Client(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String? ?? '',
    notes: json['notes'] as String? ?? '',
    ownerEmail: json['ownerEmail'] as String,
  );
}

class Appointment {
  const Appointment({
    required this.id,
    required this.title,
    required this.clientName,
    required this.phone,
    required this.location,
    required this.date,
    required this.notes,
    required this.ownerEmail,
    this.completed = false,
  });

  final String id;
  final String title;
  final String clientName;
  final String phone;
  final String location;
  final DateTime date;
  final String notes;
  final String ownerEmail;
  final bool completed;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'clientName': clientName,
    'phone': phone,
    'location': location,
    'date': date.toIso8601String(),
    'notes': notes,
    'ownerEmail': ownerEmail,
    'completed': completed,
  };

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
    id: json['id'] as String,
    title: json['title'] as String,
    clientName: json['clientName'] as String,
    phone: json['phone'] as String? ?? '',
    location: json['location'] as String? ?? '',
    date: DateTime.parse(json['date'] as String),
    notes: json['notes'] as String? ?? '',
    ownerEmail: json['ownerEmail'] as String,
    completed: json['completed'] as bool? ?? false,
  );
}

class ReportMatch {
  const ReportMatch({required this.lost, required this.found});

  final LostReport lost;
  final LostReport found;
}

class AppController extends ChangeNotifier {
  static const _emailKey = 'demo_email';
  static const _reportsKey = 'reports_v1';
  static const _clientsKey = 'clients_v1';
  static const _appointmentsKey = 'appointments_v1';
  static const _bannedKey = 'banned_users_v1';

  late final SharedPreferences _preferences;
  String? _email;
  List<LostReport> _reports = [];
  List<Client> _clients = [];
  List<Appointment> _appointments = [];
  List<String> _bannedUsers = [];
  String? lastNotice;

  static const String adminEmail = 'admin@demo.com';

  String? get email => _email;
  String get displayName {
    final value = _email?.split('@').first ?? 'Invitado';
    return value.isEmpty
        ? 'Invitado'
        : value[0].toUpperCase() + value.substring(1);
  }

  bool get isAdmin => _email == adminEmail;

  List<String> get bannedUsers => _bannedUsers;
  bool isBanned(String email) => _bannedUsers.contains(email);

  List<String> get allUserEmails {
    final emails = <String>{};
    for (var r in _reports) emails.add(r.ownerEmail);
    for (var c in _clients) emails.add(c.ownerEmail);
    for (var a in _appointments) emails.add(a.ownerEmail);
    emails.remove(adminEmail);
    return emails.toList();
  }

  List<LostReport> get reports => List.unmodifiable(_reports);
  List<Client> get clients => List.unmodifiable(_clients);
  List<Appointment> get appointments => List.unmodifiable(_appointments);

  List<LostReport> get myReports =>
      _reports.where((report) => report.ownerEmail == _email).toList();
  List<Client> get myClients =>
      _clients.where((client) => client.ownerEmail == _email).toList();
  List<Appointment> get myAppointments {
    final result = _appointments
        .where((appointment) => appointment.ownerEmail == _email)
        .toList();
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  List<ReportMatch> get myMatches {
    final matches = <ReportMatch>[];
    for (final lost in myReports.where(
      (report) => report.type == ReportType.lost && !report.resolved,
    )) {
      for (final found in _reports.where(
        (report) =>
            report.type == ReportType.found &&
            !report.resolved &&
            report.ownerEmail != _email &&
            _same(report.category, lost.category) &&
            _same(report.location, lost.location),
      )) {
        matches.add(ReportMatch(lost: lost, found: found));
      }
    }
    return matches;
  }

  static Future<AppController> load() async {
    final controller = AppController();
    controller._preferences = await SharedPreferences.getInstance();
    controller._email = controller._preferences.getString(_emailKey);
    controller._bannedUsers =
        controller._preferences.getStringList(_bannedKey) ?? [];

    final storedReports = controller._preferences.getString(_reportsKey);
    controller._reports = storedReports == null
        ? _sampleReports()
        : _decodeList(storedReports, LostReport.fromJson);
    controller._clients = _decodeList(
      controller._preferences.getString(_clientsKey),
      Client.fromJson,
    );
    controller._appointments = _decodeList(
      controller._preferences.getString(_appointmentsKey),
      Appointment.fromJson,
    );

    if (storedReports == null) {
      await controller._saveReports();
    }

    return controller;
  }

  static List<T> _decodeList<T>(
    String? value,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (value == null) return [];
    final decoded = jsonDecode(value) as List<dynamic>;
    return decoded
        .map((item) => fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static bool _same(String first, String second) =>
      first.trim().toLowerCase() == second.trim().toLowerCase();

  static List<LostReport> _sampleReports() {
    final now = DateTime.now();
    return [
      LostReport(
        id: 'sample-1',
        title: 'Encontré una billetera',
        description: 'Billetera azul, se entrega verificando el contenido.',
        category: 'Accesorios',
        location: 'Biblioteca central',
        date: now.subtract(const Duration(hours: 3)),
        phone: '59170000001',
        ownerEmail: 'hallazgo@demo.local',
        ownerName: 'María',
        type: ReportType.found,
      ),
      LostReport(
        id: 'sample-2',
        title: 'Audífonos inalámbricos',
        description: 'Estuche blanco encontrado cerca del patio.',
        category: 'Tecnología',
        location: 'Facultad de Ingeniería',
        date: now.subtract(const Duration(days: 1)),
        phone: '59170000002',
        ownerEmail: 'hallazgo@demo.local',
        ownerName: 'Carlos',
        type: ReportType.found,
      ),
    ];
  }

  Future<void> signIn(String email) async {
    _email = email.trim().toLowerCase();
    await _preferences.setString(_emailKey, _email!);
    notifyListeners();
  }

  Future<void> signOut() async {
    _email = null;
    await _preferences.remove(_emailKey);
    notifyListeners();
  }

  void clearNotice() {
    lastNotice = null;
    notifyListeners();
  }

  Future<void> toggleBanUser(String email) async {
    if (_bannedUsers.contains(email)) {
      _bannedUsers.remove(email);
    } else {
      _bannedUsers.add(email);
    }
    await _preferences.setStringList(_bannedKey, _bannedUsers);
    notifyListeners();
  }

  Future<void> saveReport(LostReport report) async {
    final wasEditing = _reports.any((item) => item.id == report.id);
    _reports = [
      for (final item in _reports)
        if (item.id != report.id) item,
      report,
    ];
    await _saveReports();

    if (!wasEditing && report.type == ReportType.found) {
      final matches = _reports.where(
        (item) =>
            item.type == ReportType.lost &&
            !item.resolved &&
            item.ownerEmail != report.ownerEmail &&
            _same(item.category, report.category) &&
            _same(item.location, report.location),
      );
      if (matches.isNotEmpty) {
        lastNotice =
            'Hay ${matches.length} posible${matches.length == 1 ? '' : 's'} coincidencia${matches.length == 1 ? '' : 's'} para "${report.title}".';
      }
    }
    notifyListeners();
  }

  Future<void> deleteReport(String id) async {
    _reports = _reports.where((item) => item.id != id).toList();
    await _saveReports();
    notifyListeners();
  }

  Future<void> saveClient(Client client) async {
    _clients = [
      for (final item in _clients)
        if (item.id != client.id) item,
      client,
    ];
    await _preferences.setString(
      _clientsKey,
      jsonEncode(_clients.map((item) => item.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> deleteClient(String id) async {
    _clients = _clients.where((item) => item.id != id).toList();
    await _preferences.setString(
      _clientsKey,
      jsonEncode(_clients.map((item) => item.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> saveAppointment(Appointment appointment) async {
    _appointments = [
      for (final item in _appointments)
        if (item.id != appointment.id) item,
      appointment,
    ];
    await _preferences.setString(
      _appointmentsKey,
      jsonEncode(_appointments.map((item) => item.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> deleteAppointment(String id) async {
    _appointments = _appointments.where((item) => item.id != id).toList();
    await _preferences.setString(
      _appointmentsKey,
      jsonEncode(_appointments.map((item) => item.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> _saveReports() async {
    await _preferences.setString(
      _reportsKey,
      jsonEncode(_reports.map((item) => item.toJson()).toList()),
    );
  }
}
