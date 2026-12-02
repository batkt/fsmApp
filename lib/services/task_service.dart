import '../models/task_model.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'project_service.dart';
import 'irts_service.dart';

/// Minimal service for /tasks endpoints.
class TaskService {
  /// Fetch tasks for a specific project.
  static Future<List<ApiTask>> byProject(String projectId) async {
    // Цаггүй даалгаврын анхдагч цаг — салбарын ажлын цаг (CleaningTask.fromApi)
    await IrtsService.barilgaBelduulye();
    final user = AuthService.currentUser;
    final res = await ApiService.get('/tasks', query: {
      'projectId': projectId,
      if (user != null) 'ajiltniiId': user.id, // Prefer backend filtering if supported
    });
    
    final all = _parseList(res);
    if (user == null) return all;

    // Optional: If we want managers to see all project tasks, we'd need project info here.
    // For now, to satisfy the privacy request, we filter strictly to assigned tasks
    // unless the user has 'admin' or 'manager' role in their profile.
    final role = user.role.toLowerCase();
    final isPrivileged = role == 'admin' || role == 'manager' || role == 'hynalt';
    if (isPrivileged) return all;

    // Filter to tasks where user is the responsible person or one of the workers
    return all.where((t) => 
      t.hariutsagchId == user.id || 
      t.ajiltnuud.contains(user.id)
    ).toList();
  }

  /// Tasks where the user is hariutsagch or in ajiltnuud — across ALL projects,
  /// even ones where the user isn't a project member (backend `ajiltanId` filter).
  static Future<List<ApiTask>> assignedTasks() async {
    await IrtsService.barilgaBelduulye();
    final user = AuthService.currentUser;
    if (user == null) return [];
    final res = await ApiService.get('/tasks', query: {'ajiltanId': user.id});
    return _parseList(res)
        .where((t) => t.hariutsagchId == user.id || t.ajiltnuud.contains(user.id))
        .toList();
  }

  /// Байгууллагын Admin эсэх (вэбтэй адил бүх төсөл/ажлыг харж, нэмж, дуусгана)
  static bool get adminEsekh =>
      (AuthService.currentUser?.role ?? '').toLowerCase() == 'admin';

  /// Fetch tasks assigned to the current user across all projects.
  static Future<List<ApiTask>> myTasks() async {
    final user = AuthService.currentUser;
    if (user == null) return [];

    // Admin — байгууллагын бүх ажил (төсөлд гишүүн биш ч)
    if (adminEsekh) {
      await IrtsService.barilgaBelduulye();
      final res = await ApiService.get('/tasks', query: {'baiguullagiinId': user.baiguullagaId});
      return _parseList(res);
    }

    // Task-level assignment (ажилтныг зөвхөн даалгаварт нэмсэн ч харагдана)
    final byId = <String, ApiTask>{for (final t in await assignedTasks()) t.id: t};

    // Managers also see every task of the projects they belong to
    final role = user.role.toLowerCase(); // backend erkh: "Admin", "Manager"
    final isPrivileged = role == 'admin' || role == 'manager' || role == 'hynalt';
    if (isPrivileged) {
      for (final p in await ProjectService.myProjects()) {
        for (final t in await byProject(p.id)) {
          byId.putIfAbsent(t.id, () => t);
        }
      }
    }
    return byId.values.toList();
  }

  /// Get a single task by ID.
  static Future<ApiTask?> getById(String id) async {
    final res = await ApiService.get('/tasks/$id');
    if (!res.success) return null;

    final d = res.data is Map && res.data.containsKey('data')
        ? res.data['data']
        : res.data;
    if (d is! Map<String, dynamic>) return null;

    return ApiTask.fromJson(d);
  }

  /// Шинэ ажил (вэбийн handleCreateTask-ийн payload). Алдааны мессеж эсвэл null.
  static Future<String?> uusgekh(Map<String, dynamic> body) async {
    final user = AuthService.currentUser;
    final res = await ApiService.post('/tasks', body: {
      'barilgiinId': IrtsService.barilgiinId,
      'baiguullagiinId': user?.baiguullagaId,
      ...body,
    });
    return res.success ? null : (res.message ?? 'Ажил хадгалахад алдаа гарлаа');
  }

  /// Admin дууссан даалгаварт оноо өгөх (вэбийн OnooOgokhTsonkh-тэй ижил
  /// endpoint). Алдааны мессеж эсвэл null.
  static Future<String?> onooOgokh(String id, int onooson, String tailbar) async {
    final res = await ApiService.post('/tasks/$id/onoo',
        body: {'onooson': onooson, 'onoosonTailbar': tailbar});
    return res.success ? null : (res.message ?? 'Оноо хадгалахад алдаа гарлаа');
  }

  /// Update a task (e.g. change status).
  static Future<bool> update(String id, Map<String, dynamic> fields) async {
    final res = await ApiService.put('/tasks/$id', body: fields);
    return res.success;
  }

  // ── Internal ──

  static List<ApiTask> _parseList(ApiResult res) {
    if (!res.success) return [];

    final list = res.data is Map
        ? (res.data['data'] ?? res.data['result'] ?? [])
        : res.data;
    if (list is! List) return [];

    return list.map<ApiTask>((j) => ApiTask.fromJson(j)).toList();
  }
}
