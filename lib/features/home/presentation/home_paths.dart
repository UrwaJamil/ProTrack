/// Completed projects (Home's Completed box "View"), on each dashboard.
String completedProjectsPath({required bool adminView}) =>
    adminView ? '/leader/projects/completed' : '/member/projects/completed';

/// The sticker images (assets/, registered in pubspec.yaml). Shown only
/// through `StickerImage`, which falls back to an icon if a file is
/// missing.
abstract final class HomeStickers {
  static const leave = 'assets/leave.png';
  static const newProject = 'assets/newProject.png';
  static const completedProjects = 'assets/completeProject.png';
}
