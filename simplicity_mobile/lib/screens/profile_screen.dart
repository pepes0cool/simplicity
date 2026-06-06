import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/models/user_settings.dart';
import 'package:simplicity_mobile/screens/favorites_screen.dart';
import 'package:simplicity_mobile/screens/general_settings_screen.dart';
import 'package:simplicity_mobile/screens/language_settings_screen.dart';
import 'package:simplicity_mobile/screens/privacy_security_screen.dart';
import 'package:simplicity_mobile/screens/workout_settings_screen.dart';
import 'package:simplicity_mobile/services/ai_personalization_service.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/location_permission_service.dart';
import 'package:simplicity_mobile/services/notification_center_service.dart';
import 'package:simplicity_mobile/services/user_settings_service.dart';
import 'package:simplicity_mobile/screens/signin_screen.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/utils/route_transitions.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/app_state_widgets.dart';
import 'package:simplicity_mobile/screens/pro_application_screen.dart';
import 'package:simplicity_mobile/screens/subscription_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  static const String _fontFamily = 'Barlow';

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  bool _loading = true;
  bool _isLoggingOut = false;
  bool _isUploadingAvatar = false;
  bool _isDeletingAccount = false;
  bool _isUpdatingLocation = false;
  bool _isSavingBodyMetrics = false;
  VoidCallback? _refreshMyProfileSheet;
  SignupData? _profile;
  EntitlementsSnapshot? _entitlements;
  AiBackendPlan? _currentPlan;
  UserSettings? _settings;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        ApiService.fetchUserProfile(),
        ApiService.getMyEntitlements(forceRefresh: true),
        ApiService.getCurrentAiPlan(),
        UserSettingsService.instance.load(forceRefresh: true),
      ]);
      final profile = results[0] as SignupData;
      final entitlements = results[1] as EntitlementsSnapshot;
      final currentPlan = results[2] as AiBackendPlan?;
      final settings = results[3] as UserSettings;
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _entitlements = entitlements;
        _currentPlan = currentPlan;
        _settings = settings;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _friendlyErrorMessage(
          e,
          fallback: 'Unable to load profile. Please try again.',
        );
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double avatarSize = (screenSize.width * 0.32)
        .clamp(96.0, 120.0)
        .toDouble();
    final double sectionSpacing = (screenSize.height * 0.02)
        .clamp(14.0, 20.0)
        .toDouble();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.inputBackground,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                _buildHeader(),
                const SizedBox(height: AppSpacing.lg),
                _buildAvatar(context, avatarSize),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _displayName(_profile),
                  style: const TextStyle(
                    fontFamily: ProfileScreen._fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: sectionSpacing),
                _ProfileSection(
                  items: [
                    _ProfileItemData(
                      icon: Icons.person_outline,
                      label: 'My profile',
                      onTap: _openMyProfile,
                    ),
                    _ProfileItemData(
                      icon: Icons.verified_user_outlined,
                      label:
                          _profile?.role == 'TRAINER' ||
                              _profile?.role == 'NUTRITIONIST'
                          ? 'My Professional Profile'
                          : 'Become a Professional',
                      onTap: () {
                        Navigator.push(
                          context,
                          softFadeSlideRoute(const ProApplicationScreen()),
                        );
                      },
                    ),
                    _ProfileItemData(
                      icon: Icons.favorite_border,
                      label: 'My favorite',
                      subtitle: 'Saved items and collections',
                      onTap: () => Navigator.push(
                        context,
                        softFadeSlideRoute(const FavoritesScreen()),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sectionSpacing - 2),
                _ProfileSection(
                  items: [
                    _ProfileItemData(
                      icon: Icons.fitness_center,
                      label: 'Workout setting',
                      subtitle: _workoutSettingsSubtitle(),
                      onTap: _openWorkoutSettings,
                    ),
                    _ProfileItemData(
                      icon: Icons.settings,
                      label: 'General setting',
                      subtitle: _generalSettingsSubtitle(),
                      onTap: _openGeneralSettings,
                    ),
                    _ProfileItemData(
                      icon: Icons.language,
                      label: 'Language option',
                      subtitle: _languageSettingsSubtitle(),
                      onTap: _openLanguageSettings,
                    ),
                    _ProfileItemData(
                      icon: Icons.credit_card,
                      label: 'Subscription',
                      subtitle: _subscriptionSubtitle(),
                      badgeLabel: _subscriptionBadgeLabel(),
                      onTap: _openSubscription,
                    ),
                    _ProfileItemData(
                      icon: Icons.security,
                      label: 'Privacy & security',
                      subtitle: _privacySettingsSubtitle(),
                      onTap: _openPrivacySettings,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const SizedBox(width: AppSpacing.s40),
        const Expanded(
          child: Center(
            child: Text(
              'PROFILE',
              style: TextStyle(
                fontFamily: ProfileScreen._fontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: _isLoggingOut ? null : _handleLogout,
          icon: _isLoggingOut
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.logout, color: Colors.white),
          splashRadius: 20,
        ),
      ],
    );
  }

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);

    try {
      await NotificationCenterService.instance.deactivatePushTokenOnLogout();
    } catch (_) {
      // Logout still continues even if push token cleanup fails.
    }

    try {
      await ApiService.logout();
    } catch (_) {
      // Local sign-out still proceeds even if the revoke call fails.
    }

    AiPersonalizationService.clearCache();
    UserSettingsService.instance.clear();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      softFadeSlideRoute(const SigninScreen()),
      (route) => false,
    );
  }

  Future<void> _openSubscription() async {
    await Navigator.of(
      context,
    ).push(softFadeSlideRoute(const SubscriptionScreen()));
    if (!mounted) return;
    await _loadProfile();
  }

  Future<void> _openWorkoutSettings() async {
    final settings = _settings;
    if (settings == null) return;
    final updated = await Navigator.push<UserSettings>(
      context,
      softFadeSlideRoute(WorkoutSettingsScreen(initialSettings: settings)),
    );
    if (updated != null && mounted) setState(() => _settings = updated);
  }

  Future<void> _openGeneralSettings() async {
    final settings = _settings;
    if (settings == null) return;
    final updated = await Navigator.push<UserSettings>(
      context,
      softFadeSlideRoute(GeneralSettingsScreen(initialSettings: settings)),
    );
    if (updated != null && mounted) setState(() => _settings = updated);
  }

  Future<void> _openLanguageSettings() async {
    final settings = _settings;
    if (settings == null) return;
    final updated = await Navigator.push<UserSettings>(
      context,
      softFadeSlideRoute(LanguageSettingsScreen(initialSettings: settings)),
    );
    if (updated != null && mounted) setState(() => _settings = updated);
  }

  Future<void> _openPrivacySettings() async {
    final settings = _settings;
    if (settings == null) return;
    final updated = await Navigator.push<UserSettings>(
      context,
      softFadeSlideRoute(PrivacySecurityScreen(initialSettings: settings)),
    );
    if (updated != null && mounted) setState(() => _settings = updated);
  }

  String? _workoutSettingsSubtitle() {
    final settings = _settings;
    if (settings == null) return null;
    return '${settings.workoutSessionsPerWeek} sessions/week · ${settings.preferredWorkoutDurationMinutes} min';
  }

  String? _generalSettingsSubtitle() {
    final settings = _settings;
    if (settings == null) return null;
    return '${_unitSystemLabel(settings.unitSystem)} · ${_themeLabel(settings.theme)} theme';
  }

  String? _languageSettingsSubtitle() {
    final settings = _settings;
    if (settings == null) return null;
    return settings.language == 'vi' ? 'Tiếng Việt' : 'English';
  }

  String? _privacySettingsSubtitle() {
    final settings = _settings;
    if (settings == null) return null;
    final nearby = settings.nearbyDiscoverable ? 'Nearby on' : 'Nearby off';
    final profile = settings.publicProfile
        ? 'Public profile'
        : 'Private profile';
    final stats = settings.publicProfile
        ? [
            if (settings.showWorkoutStats) 'workout',
            if (settings.showNutritionStats) 'nutrition',
          ].join('/')
        : '';
    if (stats.isEmpty) return '$nearby · $profile';
    return '$nearby · $profile · $stats stats';
  }

  String _themeLabel(String value) {
    switch (value) {
      case 'dark':
        return 'Dark';
      case 'light':
        return 'Light';
      default:
        return 'System';
    }
  }

  String _unitSystemLabel(String value) {
    return value == 'imperial' ? 'Imperial' : 'Metric';
  }

  String? _subscriptionSubtitle() {
    final subscription = _entitlements?.subscription;
    if (subscription == null) return null;
    if (subscription.hasActiveSubscription) {
      if (subscription.planName != null && subscription.endsAt != null) {
        return '${subscription.planName} active until ${_formatDate(subscription.endsAt!)}';
      }
      if (subscription.planName != null) {
        return '${subscription.planName} is active';
      }
      return 'Plus is active';
    }
    if (subscription.planName != null && subscription.endsAt != null) {
      return '${subscription.planName} expired on ${_formatDate(subscription.endsAt!)}';
    }
    return 'No active Plus plan';
  }

  String? _subscriptionBadgeLabel() {
    final subscription = _entitlements?.subscription;
    if (subscription == null) return null;
    if (subscription.hasActiveSubscription) {
      return subscription.autoRenew ? 'Recurring' : 'Manual';
    }
    if ((subscription.status).toUpperCase() == 'EXPIRED') {
      return 'Expired';
    }
    return 'Free';
  }

  Future<void> _onChangeAvatar() async {
    if (_isUploadingAvatar || _profile == null) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;

      final originalBytes = await picked.readAsBytes();
      if (originalBytes.isEmpty) {
        throw const ApiException(400, 'Selected image is empty.');
      }

      final uploadPayload = _prepareAvatarUploadPayload(
        rawName: picked.name,
        rawBytes: originalBytes,
      );
      final confirmed = await _showAvatarPreview(uploadPayload.bytes);
      if (confirmed != true || !mounted) return;

      setState(() => _isUploadingAvatar = true);

      final upload = await ApiService.requestUploadUrl(
        filename: uploadPayload.filename,
        fileType: uploadPayload.fileType,
        uploadType: 'avatar',
      );

      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: uploadPayload.bytes,
        fileType: uploadPayload.fileType,
      );

      await ApiService.updateUserProfile(
        profile: _profile!,
        latitude: _profile!.hasUsableCoordinates ? _profile!.latitude : null,
        longitude: _profile!.hasUsableCoordinates ? _profile!.longitude : null,
        profilePictureUrl: upload.publicUrl,
      );

      final refreshed = await ApiService.fetchUserProfile(forceRefresh: true);
      if (!mounted) return;
      setState(() {
        _profile = refreshed;
      });
      _refreshMyProfileSheet?.call();
      messenger.showSnackBar(
        const SnackBar(content: Text('Avatar updated successfully.')),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(_friendlyErrorMessage(error))),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
      }
    }
  }

  Future<void> _openMyProfile() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.r16)),
      ),
      builder: (context) {
        final maxHeight = MediaQuery.of(context).size.height * 0.85;
        final avatarSize = (MediaQuery.of(context).size.width * 0.28)
            .clamp(80.0, 110.0)
            .toDouble();
        return StatefulBuilder(
          builder: (sheetContext, sheetSetState) {
            _refreshMyProfileSheet = () => sheetSetState(() {});
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    24 + MediaQuery.of(sheetContext).viewInsets.bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'My profile',
                              style: TextStyle(
                                fontFamily: ProfileScreen._fontFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close, color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _buildAvatar(context, avatarSize),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _displayName(_profile),
                        style: const TextStyle(
                          fontFamily: ProfileScreen._fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.s6),
                      if (_profile?.email.isNotEmpty == true)
                        Text(
                          _profile!.email,
                          style: const TextStyle(
                            fontFamily: ProfileScreen._fontFamily,
                            fontSize: 13,
                            color: Colors.white54,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      const SizedBox(height: AppSpacing.s10),
                      TextButton.icon(
                        onPressed: _isUploadingAvatar ? null : _onChangeAvatar,
                        icon: _isUploadingAvatar
                            ? const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.edit, color: Colors.white, size: 18),
                        label: Text(
                          _isUploadingAvatar ? 'Saving avatar' : 'Change avatar',
                          style: const TextStyle(
                            fontFamily: ProfileScreen._fontFamily,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s6),
                      _buildLocationActionCard(),
                      const SizedBox(height: AppSpacing.sm),
                      _buildProfileInfoCard(),
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: _isDeletingAccount
                              ? null
                              : _showDeleteAccountDialog,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          child: _isDeletingAccount
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.danger,
                                  ),
                                )
                              : const Text(
                                  'Delete account',
                                  style: TextStyle(
                                    fontFamily: ProfileScreen._fontFamily,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _refreshMyProfileSheet = null;
  }

  Widget _buildAvatar(BuildContext context, double size) {
    final avatarUrl = ApiService.resolveWorkoutImageUrl(
      _profile?.profilePictureUrl,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: size + 10,
          height: size + 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24, width: 1),
          ),
        ),
        SizedBox.square(
          dimension: size,
          child: ClipOval(
            child: AppNetworkImage(
              imageUrl: avatarUrl,
              width: size,
              height: size,
              fallback: Image.asset(
                Assets.images.avatar.path,
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        if (_isUploadingAvatar)
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: Color(0x88000000),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _normalizedUploadFileName(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
    }
    if (trimmed.contains('.')) {
      return trimmed;
    }
    return '$trimmed.jpg';
  }

  Future<bool?> _showAvatarPreview(List<int> bytes) {
    const previewSize = 172.0;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.xxl),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Preview avatar',
                  style: TextStyle(
                    fontFamily: ProfileScreen._fontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'This circular crop is how your avatar will appear in the app.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: ProfileScreen._fontFamily,
                    fontSize: 13,
                    height: 1.45,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: AppSpacing.s18),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: previewSize + 10,
                      height: previewSize + 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24, width: 1),
                      ),
                    ),
                    SizedBox.square(
                      dimension: previewSize,
                      child: ClipOval(
                        child: Image.memory(
                          Uint8List.fromList(bytes),
                          width: previewSize,
                          height: previewSize,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontFamily: ProfileScreen._fontFamily,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryAccent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text(
                          'Apply',
                          style: TextStyle(
                            fontFamily: ProfileScreen._fontFamily,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  ({List<int> bytes, String filename, String fileType})
  _prepareAvatarUploadPayload({
    required String rawName,
    required List<int> rawBytes,
  }) {
    final decoded = img.decodeImage(Uint8List.fromList(rawBytes));
    if (decoded == null) {
      final filename = _normalizedUploadFileName(rawName);
      return (
        bytes: rawBytes,
        filename: filename,
        fileType: ApiService.guessImageMimeType(filename),
      );
    }

    final normalized = img.bakeOrientation(decoded);
    final filename = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return (
      bytes: img.encodeJpg(normalized, quality: 88),
      filename: filename,
      fileType: 'image/jpeg',
    );
  }

  String _friendlyErrorMessage(
    Object error, {
    String fallback = 'Unable to update avatar right now.',
  }) {
    if (error is ApiException) {
      return error.message;
    }
    return fallback;
  }

  Future<void> _updateNearbyLocation() async {
    if (_isUpdatingLocation) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isUpdatingLocation = true);

    try {
      final status = await LocationPermissionService.ensureUserLocationSaved();
      if (!mounted) return;

      switch (status) {
        case LocationSyncStatus.updated:
          await _reloadProfile();
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Nearby location updated successfully.'),
            ),
          );
          break;
        case LocationSyncStatus.alreadyAvailable:
          await _reloadProfile();
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Nearby location is already available.'),
            ),
          );
          break;
        case LocationSyncStatus.denied:
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Location permission was denied. You can try again anytime.',
              ),
            ),
          );
          break;
        case LocationSyncStatus.deniedForever:
          await _showLocationSettingsDialog(
            title: 'Location Permission Blocked',
            message:
                'Location permission is permanently denied. Open app settings to enable it for Nearby.',
            openSettings: LocationPermissionService.openAppSettings,
          );
          break;
        case LocationSyncStatus.serviceDisabled:
          await _showLocationSettingsDialog(
            title: 'Turn On Location Services',
            message:
                'Location services are turned off. Enable them to update Nearby.',
            openSettings: LocationPermissionService.openLocationSettings,
          );
          break;
        case LocationSyncStatus.unavailable:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Could not access your profile right now.'),
            ),
          );
          break;
      }
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _friendlyErrorMessage(
              error,
              fallback: 'Unable to update nearby location right now.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingLocation = false);
      }
    }
  }

  Future<void> _reloadProfile() async {
    final refreshed = await ApiService.fetchUserProfile(forceRefresh: true);
    if (!mounted) return;
    setState(() {
      _profile = refreshed;
    });
  }

  Future<void> _showLocationSettingsDialog({
    required String title,
    required String message,
    required Future<void> Function() openSettings,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: ProfileScreen._fontFamily,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontFamily: ProfileScreen._fontFamily,
              color: Colors.white70,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Later',
                style: TextStyle(
                  fontFamily: ProfileScreen._fontFamily,
                  color: Colors.white70,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await openSettings();
              },
              child: const Text(
                'Open settings',
                style: TextStyle(
                  fontFamily: ProfileScreen._fontFamily,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showDeleteAccountDialog() async {
    final profile = _profile;
    if (profile == null) return;
    final profileId = profile.id;
    if (profileId == null) return;

    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final canDelete = controller.text.trim().toUpperCase() == 'DELETE';
            return AlertDialog(
              backgroundColor: AppColors.surface,
              title: const Text(
                'Delete account',
                style: TextStyle(
                  fontFamily: ProfileScreen._fontFamily,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This permanently deletes your account for ${profile.email}. Type DELETE to confirm.',
                    style: const TextStyle(
                      fontFamily: ProfileScreen._fontFamily,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: controller,
                    onChanged: (_) => setDialogState(() {}),
                    style: const TextStyle(
                      fontFamily: ProfileScreen._fontFamily,
                      color: Colors.white,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Type DELETE',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: AppColors.screenBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontFamily: ProfileScreen._fontFamily,
                      color: Colors.white70,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: canDelete
                      ? () => Navigator.of(dialogContext).pop(true)
                      : null,
                  child: const Text(
                    'Delete',
                    style: TextStyle(
                      fontFamily: ProfileScreen._fontFamily,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingAccount = true);
    try {
      await NotificationCenterService.instance.deactivatePushTokenOnLogout();
      await ApiService.deleteUser(profileId);
      AiPersonalizationService.clearCache();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        softFadeSlideRoute(const SigninScreen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_friendlyErrorMessage(error))));
    } finally {
      if (mounted) {
        setState(() => _isDeletingAccount = false);
      }
    }
  }

  Widget _buildProfileInfoCard() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
      );
    }

    if (_error != null) {
      return AppStateCard(
        icon: Icons.cloud_off_rounded,
        isError: true,
        title: 'Unable to load profile',
        message: 'Please check your connection and try again.',
        actionLabel: 'Retry',
        onAction: _loadProfile,
      );
    }

    if (_profile == null) {
      return const AppStateCard(
        icon: Icons.person_outline_rounded,
        title: 'Not signed in',
        message: 'Sign in to see your details.',
      );
    }

    final items = _profileInfoItems(_profile!);
    if (items.isEmpty) {
      return const AppStateCard(
        icon: Icons.badge_outlined,
        title: 'No profile data yet',
        message: 'Complete your profile to see your details here.',
      );
    }

    return _ProfileInfoCard(
      items: items,
      onEditBodyMetrics: _showBodyMetricsEditor,
    );
  }

  Future<void> _showBodyMetricsEditor() async {
    final profile = _profile;
    if (profile == null || _isSavingBodyMetrics) return;
    final heightController = TextEditingController(
      text: profile.heightCm?.toStringAsFixed(0) ?? '',
    );
    final weightController = TextEditingController(
      text: profile.weightKg?.toStringAsFixed(0) ?? '',
    );
    String? errorText;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.r16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> saveMetrics() async {
              final height = double.tryParse(heightController.text.trim());
              final weight = double.tryParse(weightController.text.trim());
              if (height == null || height < 80 || height > 250) {
                setSheetState(
                  () => errorText = 'Height must be between 80 and 250 cm.',
                );
                return;
              }
              if (weight == null || weight < 25 || weight > 300) {
                setSheetState(
                  () => errorText = 'Weight must be between 25 and 300 kg.',
                );
                return;
              }
              setSheetState(() => errorText = null);
              setState(() => _isSavingBodyMetrics = true);
              final navigator = Navigator.of(sheetContext);
              try {
                await ApiService.updateUserProfile(
                  profile: profile.copyWith(heightCm: height, weightKg: weight),
                  latitude: profile.latitude,
                  longitude: profile.longitude,
                  profilePictureUrl: profile.profilePictureUrl,
                );
                final refreshed = await ApiService.fetchUserProfile(
                  forceRefresh: true,
                );
                AiPersonalizationService.clearCache();
                if (!mounted) return;
                setState(() => _profile = refreshed);
                navigator.pop(true);
              } catch (error) {
                if (!mounted) return;
                setSheetState(() => errorText = _friendlyErrorMessage(error));
              } finally {
                if (mounted) {
                  setState(() => _isSavingBodyMetrics = false);
                }
              }
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Edit body metrics',
                      style: TextStyle(
                        fontFamily: ProfileScreen._fontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: heightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Height (cm)',
                        labelStyle: TextStyle(color: Colors.white54),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: weightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                        labelStyle: TextStyle(color: Colors.white54),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          fontFamily: ProfileScreen._fontFamily,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSavingBodyMetrics ? null : saveMetrics,
                        child: _isSavingBodyMetrics
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Save changes'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    heightController.dispose();
    weightController.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Body metrics updated.')));
    }
  }

  Widget _buildLocationActionCard() {
    final profile = _profile;
    final hasCoordinates = profile?.hasUsableCoordinates ?? false;
    final statusText = hasCoordinates
        ? 'Nearby location saved'
        : 'Nearby location not set';
    final helperText = hasCoordinates
        ? 'Nearby can now use your saved location to calculate distance.'
        : 'Enable location so the Nearby tab can calculate distance from your current position.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFF161718),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasCoordinates
                    ? Icons.my_location
                    : Icons.location_off_outlined,
                color: hasCoordinates ? AppColors.primary : Colors.white54,
                size: 18,
              ),
              const SizedBox(width: AppSpacing.s10),
              Expanded(
                child: Text(
                  statusText,
                  style: const TextStyle(
                    fontFamily: ProfileScreen._fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            helperText,
            style: const TextStyle(
              fontFamily: ProfileScreen._fontFamily,
              fontSize: 13,
              height: 1.45,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isUpdatingLocation ? null : _updateNearbyLocation,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
              child: _isUpdatingLocation
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      hasCoordinates
                          ? 'Refresh nearby location'
                          : 'Enable nearby location',
                      style: const TextStyle(
                        fontFamily: ProfileScreen._fontFamily,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  List<_ProfileInfoItem> _profileInfoItems(SignupData profile) {
    final items = <_ProfileInfoItem>[];
    final gender = _titleCase(profile.gender);
    final activeType = _formatActiveType(profile.activeType);
    final goals = _formatGoals(profile.goals);
    final memberSince = _formatDate(profile.createdAt);
    final sessions = _sessionCount();
    final calories = _calorieSummary();

    if (profile.email.isNotEmpty) {
      items.add(_ProfileInfoItem(label: 'Email', value: profile.email));
    }
    if (gender != null) {
      items.add(_ProfileInfoItem(label: 'Gender', value: gender));
    }
    if (profile.heightCm != null) {
      items.add(
        _ProfileInfoItem(
          label: 'Height',
          value: '${profile.heightCm!.toStringAsFixed(0)} cm',
        ),
      );
    }
    if (profile.weightKg != null) {
      items.add(
        _ProfileInfoItem(
          label: 'Weight',
          value: '${profile.weightKg!.toStringAsFixed(0)} kg',
        ),
      );
    }
    if (activeType != null) {
      items.add(_ProfileInfoItem(label: 'Activity', value: activeType));
    }
    if (goals != null) {
      items.add(_ProfileInfoItem(label: 'Goals', value: goals));
    }
    if (profile.location != null && profile.location!.isNotEmpty) {
      items.add(_ProfileInfoItem(label: 'Location', value: profile.location!));
    }
    items.add(
      _ProfileInfoItem(label: 'Member since', value: memberSince ?? '—'),
    );
    items.add(_ProfileInfoItem(label: 'Sessions/week', value: sessions ?? '—'));
    items.add(_ProfileInfoItem(label: 'Calories/day', value: calories ?? '—'));
    return items;
  }

  String _displayName(SignupData? profile) {
    final first = profile?.firstName?.trim() ?? '';
    final last = profile?.lastName?.trim() ?? '';
    final name = '$first $last'.trim();
    if (name.isNotEmpty) return name;
    final email = profile?.email.trim() ?? '';
    if (email.isNotEmpty) return email;
    return 'Username';
  }

  String? _formatGoals(List<String> goals) {
    if (goals.isEmpty) return null;
    return goals
        .map((goal) => _titleCase(goal.replaceAll('_', ' ')))
        .whereType<String>()
        .join(', ');
  }

  String? _formatActiveType(String? activeType) {
    if (activeType == null || activeType.isEmpty) return null;
    return _titleCase(activeType.replaceAll('_', ' '));
  }

  String? _formatDate(DateTime? date) {
    if (date == null) return null;
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  String? _sessionCount() {
    final currentPlan = _currentPlan;
    if (currentPlan != null && currentPlan.sessionsPerWeek > 0) {
      return currentPlan.sessionsPerWeek.toString();
    }
    final profile = AiPersonalizationService.cachedProfile;
    if (profile != null) {
      return profile.sessionsPerWeek.toString();
    }
    return null;
  }

  String? _calorieSummary() {
    final currentPlan = _currentPlan;
    if (currentPlan != null && currentPlan.dailyTargets.calories > 0) {
      return '${currentPlan.dailyTargets.calories} kcal';
    }
    return null;
  }

  String? _titleCase(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed
        .split(' ')
        .map((word) {
          if (word.isEmpty) return '';
          final lower = word.toLowerCase();
          return lower[0].toUpperCase() + lower.substring(1);
        })
        .join(' ');
  }
}

class _ProfileSection extends StatelessWidget {
  final List<_ProfileItemData> items;

  const _ProfileSection({required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161718),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            _ProfileItem(item: items[i]),
            if (i != items.length - 1)
              Divider(color: Colors.white12, height: 1),
          ],
        ],
      ),
    );
  }
}

class _ProfileInfoItem {
  final String label;
  final String value;

  const _ProfileInfoItem({required this.label, required this.value});
}

class _ProfileInfoCard extends StatelessWidget {
  final List<_ProfileInfoItem> items;
  final VoidCallback? onEditBodyMetrics;

  const _ProfileInfoCard({required this.items, this.onEditBodyMetrics});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF161718),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          if (onEditBodyMetrics != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Profile details',
                      style: TextStyle(
                        fontFamily: ProfileScreen._fontFamily,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onEditBodyMetrics,
                    icon: const Icon(Icons.monitor_weight_outlined, size: 17),
                    label: const Text('Edit metrics'),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
          ],
          for (int i = 0; i < items.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 118,
                    child: Text(
                      items[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: ProfileScreen._fontFamily,
                        fontSize: 13,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Tooltip(
                      message: items[i].value,
                      child: Text(
                        items[i].value,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: ProfileScreen._fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i != items.length - 1)
              const Divider(color: Colors.white12, height: 1),
          ],
        ],
      ),
    );
  }
}

class _ProfileItemData {
  final IconData icon;
  final String label;
  final String? subtitle;
  final String? badgeLabel;
  final VoidCallback? onTap;

  const _ProfileItemData({
    required this.icon,
    required this.label,
    this.subtitle,
    this.badgeLabel,
    this.onTap,
  });
}

class _ProfileItem extends StatelessWidget {
  final _ProfileItemData item;

  const _ProfileItem({required this.item});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.s13,
        ),
        child: Row(
          children: [
            Icon(item.icon, color: Colors.white70, size: 22),
            const SizedBox(width: AppSpacing.s14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: const TextStyle(
                      fontFamily: ProfileScreen._fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  if (item.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: ProfileScreen._fontFamily,
                        fontSize: 12,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (item.badgeLabel != null)
              Container(
                margin: const EdgeInsets.only(right: AppSpacing.xs),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  item.badgeLabel!,
                  style: const TextStyle(
                    fontFamily: ProfileScreen._fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
              ),
            const Icon(Icons.chevron_right, color: Colors.white54, size: 22),
          ],
        ),
      ),
    );
  }
}
