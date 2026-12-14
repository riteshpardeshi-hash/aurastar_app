import 'package:flutter/material.dart';

import '../../core/services/auth_api_service.dart';
import '../../features/account/screens/edit_profile_screen.dart';
import '../theme/app_colors.dart';

// A profile photo is optional, but a challenge needs one: the entry's face check compares the
// video with it (backend ADR 176; the client, 12 Dec 2026). Games and AI videos work without it.

/// What the player is told about the photo, on the setup screen and before a challenge.
const kProfilePhotoWhy =
    'Use a clear photo of your own face. Challenges check that the video is you against it.';

/// Loads the player's photo url ('' when they have none); null when it couldn't be loaded.
typedef AvatarLoader = Future<String?> Function();

Future<String?> _loadAvatar() async {
  final profile = await AuthApiService().getProfile();
  if (profile == null) return null;
  return (profile['avatar'] as String?)?.trim() ?? '';
}

/// True when the player may start a challenge: they have a profile photo, or it couldn't be
/// checked (the server refuses an entry without one anyway). Otherwise asks them to add one,
/// opens Edit profile on "Add photo", and checks again when they come back.
Future<bool> ensureProfilePhoto(
  BuildContext context, {
  AvatarLoader loadAvatar = _loadAvatar,
  WidgetBuilder? editProfile,
}) async {
  final avatar = await loadAvatar();
  if (avatar == null || avatar.isNotEmpty) return true;
  if (!context.mounted) return false;
  final add = await showDialog<bool>(
    context: context,
    builder: (ctx) => _PhotoDialog(
      key: const Key('photo-needed-dialog'),
      title: 'Add your profile photo first',
      body: 'You need a profile photo to take part in challenges. $kProfilePhotoWhy',
      stay: 'Not now',
      go: 'Add photo',
    ),
  );
  if (add != true || !context.mounted) return false;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: editProfile ?? (_) => const EditProfileScreen()),
  );
  final after = await loadAvatar();
  return after == null || after.isNotEmpty;
}

/// Asked when the player leaves profile setup without a photo: true to add one now, false to
/// continue anyway.
Future<bool> askAddPhotoBeforeContinuing(BuildContext context) async {
  final add = await showDialog<bool>(
    context: context,
    builder: (ctx) => const _PhotoDialog(
      key: Key('skip-photo-dialog'),
      title: 'Continue without a photo?',
      body: 'Without a profile photo you won\'t be able to take part in challenges. '
          'Arcade games and AI videos still work, and you can add a photo later from '
          'Edit profile.',
      stay: 'Continue anyway',
      go: 'Add photo',
    ),
  );
  return add == true;
}

class _PhotoDialog extends StatelessWidget {
  final String title;
  final String body;
  final String stay;
  final String go;

  const _PhotoDialog({
    super.key,
    required this.title,
    required this.body,
    required this.stay,
    required this.go,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF100A20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, wordSpacing: 2),
      ),
      content: Text(body, style: const TextStyle(color: AppColors.textMuted, height: 1.5)),
      actions: [
        TextButton(
          key: const Key('photo-dialog-stay'),
          onPressed: () => Navigator.pop(context, false),
          child: Text(stay, style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
        ),
        TextButton(
          key: const Key('photo-dialog-go'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            go,
            style: const TextStyle(
              color: AppColors.accentLight,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}
