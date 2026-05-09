class ProfessionalApplication {
  final int id;
  final int userId;
  final String requestedRole;
  final String licenseNumber;
  final String issuingAuthority;
  final String licenseDocumentUrl;
  final String specialty;
  final String status;
  final String? staffNote;

  ProfessionalApplication({
    required this.id,
    required this.userId,
    required this.requestedRole,
    required this.licenseNumber,
    required this.issuingAuthority,
    required this.licenseDocumentUrl,
    required this.specialty,
    required this.status,
    this.staffNote,
  });

  factory ProfessionalApplication.fromMap(Map<String, dynamic> map) {
    return ProfessionalApplication(
      id: map['id'] ?? 0,
      userId: map['user_id'] ?? 0,
      requestedRole: map['requested_role'] ?? '',
      licenseNumber: map['license_number'] ?? '',
      issuingAuthority: map['issuing_authority'] ?? '',
      licenseDocumentUrl: map['license_document_url'] ?? '',
      specialty: map['specialty'] ?? '',
      status: map['status'] ?? '',
      staffNote: map['staff_note'],
    );
  }
}
