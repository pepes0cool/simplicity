import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simplicity_mobile/models/pro_application.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';

class ProApplicationScreen extends StatefulWidget {
  const ProApplicationScreen({super.key});

  @override
  State<ProApplicationScreen> createState() => _ProApplicationScreenState();
}

class _ProApplicationScreenState extends State<ProApplicationScreen> {
  static const String _fontFamily = 'Barlow';

  final _formKey = GlobalKey<FormState>();
  final _licenseController = TextEditingController();
  final _authorityController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  static const Map<String, List<String>> _specialtiesByRole = {
    'TRAINER': [
      'Weight Loss Coaching',
      'Strength Training',
      'Functional Fitness',
      'Mobility & Recovery',
      'HIIT Conditioning',
      'Beginner Fitness Coaching',
    ],
    'NUTRITIONIST': [
      'Weight Loss Nutrition',
      'Sports Nutrition',
      'Meal Planning',
      'Healthy Lifestyle Coaching',
      'Muscle Gain Nutrition',
      'General Wellness Nutrition',
    ],
  };

  String _selectedRole = 'TRAINER';
  String _selectedSpecialty = 'Weight Loss Coaching';
  String? _documentUrl;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;
  ProfessionalApplication? _application;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _licenseController.dispose();
    _authorityController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final app = await ApiService.getMyApplicationStatus();
      if (!mounted) return;
      setState(() {
        _application = app;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(
          e,
          fallback: 'Unable to load application status. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAndUploadDocument() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (picked == null) return;
      if (!mounted) return;

      setState(() => _isSubmitting = true);
      final bytes = await picked.readAsBytes();

      final upload = await ApiService.requestUploadUrl(
        filename: picked.name,
        fileType: 'image/jpeg',
        uploadType: 'professional_license',
      );

      await ApiService.uploadBinary(
        uploadUrl: upload.uploadUrl,
        bytes: bytes,
        fileType: 'image/jpeg',
      );

      setState(() {
        _documentUrl = upload.publicUrl;
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Document uploaded successfully.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback: 'Unable to upload document. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitApplication() async {
    if (!_formKey.currentState!.validate()) return;
    if (_documentUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload a document proof.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final app = await ApiService.applyForProfessionalRole(
        requestedRole: _selectedRole,
        licenseNumber: _licenseController.text.trim(),
        issuingAuthority: _authorityController.text.trim(),
        licenseDocumentUrl: _documentUrl!,
        specialty: _selectedSpecialty,
      );
      if (!mounted) return;
      setState(() {
        _application = app;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Application submitted!')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback: 'Unable to submit application. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.screenBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Professional Application',
            style: TextStyle(
              fontFamily: _fontFamily,
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          centerTitle: true,
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryAccent),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Error: $_error',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadStatus,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryAccent,
              ),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    if (_application == null) {
      return _buildForm();
    }

    return _buildStatus();
  }

  Widget _buildStatus() {
    final app = _application!;
    bool isRejected = app.status == 'REJECTED';
    bool isApproved = app.status == 'APPROVED';

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            isApproved
                ? Icons.check_circle_outline
                : isRejected
                ? Icons.cancel_outlined
                : Icons.hourglass_empty,
            size: 64,
            color: isApproved
                ? Colors.green
                : isRejected
                ? Colors.red
                : Colors.orange,
          ),
          const SizedBox(height: 24),
          Text(
            'Status: ${app.status}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: _fontFamily,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          if (app.staffNote != null && app.staffNote!.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.inputBackground,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Staff Note:',
                    style: TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 14,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    app.staffNote!,
                    style: const TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 32),
          if (isRejected)
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _application = null; // Let them try again
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryAccent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
              child: const Text(
                'Re-apply',
                style: TextStyle(
                  fontFamily: _fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Apply to be a Professional',
              style: TextStyle(
                fontFamily: _fontFamily,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Submit your credentials to get verified as a Trainer or Nutritionist.',
              style: TextStyle(
                fontFamily: _fontFamily,
                fontSize: 14,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 32),
            _buildDropdown(),
            const SizedBox(height: 16),
            _buildSpecialtyDropdown(),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _licenseController,
              label: 'License Number',
              hint: 'e.g., 123456789',
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _authorityController,
              label: 'Issuing Authority',
              hint: 'e.g., ACE, NASM, State Board',
            ),
            const SizedBox(height: 24),
            _buildDocumentUpload(),
            const SizedBox(height: 48),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submitApplication,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryAccent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Submit Application',
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedRole,
      dropdownColor: AppColors.surface,
      style: const TextStyle(
        fontFamily: _fontFamily,
        fontSize: 16,
        color: Colors.white,
      ),
      decoration: InputDecoration(
        labelText: 'Role',
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: AppColors.inputBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide.none,
        ),
      ),
      items: const [
        DropdownMenuItem(value: 'TRAINER', child: Text('Personal Trainer')),
        DropdownMenuItem(value: 'NUTRITIONIST', child: Text('Nutritionist')),
      ],
      onChanged: (val) {
        if (val == null) return;
        final specialties = _specialtiesByRole[val]!;
        setState(() {
          _selectedRole = val;
          _selectedSpecialty = specialties.first;
        });
      },
    );
  }

  Widget _buildSpecialtyDropdown() {
    final specialties = _specialtiesByRole[_selectedRole]!;

    return DropdownButtonFormField<String>(
      initialValue: _selectedSpecialty,
      dropdownColor: AppColors.surface,
      style: const TextStyle(
        fontFamily: _fontFamily,
        fontSize: 16,
        color: Colors.white,
      ),
      decoration: InputDecoration(
        labelText: 'Specialty',
        helperText: _selectedRole == 'TRAINER'
            ? 'Choose the fitness coaching area you want to offer.'
            : 'Choose the nutrition support area you want to offer.',
        helperStyle: const TextStyle(color: Colors.white54),
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: AppColors.inputBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide.none,
        ),
      ),
      items: specialties
          .map(
            (specialty) =>
                DropdownMenuItem(value: specialty, child: Text(specialty)),
          )
          .toList(),
      onChanged: (val) {
        if (val != null) setState(() => _selectedSpecialty = val);
      },
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return TextFormField(
      controller: controller,
      style: const TextStyle(fontFamily: _fontFamily, color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: Colors.white70),
        hintStyle: const TextStyle(color: Colors.white38),
        filled: true,
        fillColor: AppColors.inputBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide.none,
        ),
      ),
      validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
    );
  }

  Widget _buildDocumentUpload() {
    return InkWell(
      onTap: _isSubmitting ? null : _pickAndUploadDocument,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.inputBackground,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: _documentUrl == null ? Colors.transparent : Colors.green,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _documentUrl == null ? Icons.upload_file : Icons.check_circle,
              color: _documentUrl == null ? Colors.white70 : Colors.green,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                _documentUrl == null
                    ? 'Upload Proof Document'
                    : 'Document Uploaded',
                style: const TextStyle(
                  fontFamily: _fontFamily,
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
