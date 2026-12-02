import 'package:flutter/foundation.dart';
import '../models/project_model.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'task_service.dart';
import 'irts_service.dart';

/// Minimal service for /projects endpoints.
class ProjectService {
  /// The currently selected project in the dashboard.
  static final ValueNotifier<Project?> activeProject = ValueNotifier(null);
  /// Fetch projects assigned to the current user.
  /// Checks both ajiltnuud (workers) and udirdagchId (manager).
  static Future<List<Project>> myProjects() async {
    final user = AuthService.currentUser;
    if (user == null) return [];

    final res = await ApiService.get('/projects', query: {
      'baiguullagiinId': user.baiguullagaId,
    });

    if (!res.success) return [];

    final list = res.data is Map ? (res.data['data'] ?? res.data['result'] ?? []) : res.data;
    if (list is! List) return [];

    final all = list.map<Project>((j) => Project.fromJson(j)).toList();

    // Admin вэбтэй адил байгууллагын бүх төслийг харна (гишүүн биш ч)
    if (TaskService.adminEsekh) return all;

    // Keep projects where user is a worker, the manager, or assigned to one of
    // its tasks (ажилтныг төслийн даалгаварт л нэмсэн тохиолдол)
    final taskProjectIds = (await TaskService.assignedTasks()).map((t) => t.projectId).toSet();
    return all.where((p) =>
      p.ajiltnuud.contains(user.id) || p.udirdagchId == user.id || taskProjectIds.contains(p.id)
    ).toList();
  }

  /// Fetch all projects for the user's organization.
  static Future<List<Project>> byOrganization() async {
    final user = AuthService.currentUser;
    if (user == null) return [];

    final res = await ApiService.get('/projects', query: {
      'baiguullagiinId': user.baiguullagaId,
    });

    if (!res.success) return [];

    final list = res.data is Map ? (res.data['data'] ?? res.data['result'] ?? []) : res.data;
    if (list is! List) return [];

    return list.map<Project>((j) => Project.fromJson(j)).toList();
  }

  /// Шинэ төсөл (вэбийн tuluvluguu.js handleCreateProject-тэй ижил талбарууд).
  /// Амжилттай бол шинэ төслийн ID, алдаа бол null (message-ийг [aldaa]-д).
  static Future<(String?, String?)> uusgekh({required String ner, String tailbar = ''}) async {
    final user = AuthService.currentUser;
    if (user == null) return (null, 'Нэвтрээгүй байна');
    String d(DateTime x) =>
        '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    final now = DateTime.now();
    final res = await ApiService.post('/projects', body: {
      'ner': ner.trim(),
      'tailbar': tailbar.trim(),
      'ekhlekhOgnoo': d(now),
      'duusakhOgnoo': d(now.add(const Duration(days: 30))),
      'color': '#F18F02',
      'tuluv': 'shine',
      'udirdagchId': user.id,
      'ajiltnuud': [user.id],
      'barilgiinId': IrtsService.barilgiinId,
      'baiguullagiinId': user.baiguullagaId,
    });
    if (!res.success) return (null, res.message ?? 'Төсөл хадгалахад алдаа гарлаа');
    final data = res.data is Map ? (res.data['data'] ?? res.data) : null;
    return (data is Map ? data['_id']?.toString() : null, null);
  }

  /// Get a single project by ID.
  static Future<Project?> getById(String id) async {
    final res = await ApiService.get('/projects/$id');
    if (!res.success) return null;

    final d = res.data is Map && res.data.containsKey('data')
        ? res.data['data']
        : res.data;
    if (d is! Map<String, dynamic>) return null;

    return Project.fromJson(d);
  }
}
