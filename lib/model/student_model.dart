import 'package:cloud_firestore/cloud_firestore.dart';

/// Student document stored in Firestore.
///
/// All date/time fields are stored as Firestore [Timestamp]s.
/// When creating a student, [toCreateMap] writes
/// [FieldValue.serverTimestamp] so the time comes from Firebase's server,
/// not the device clock.
class StudentModel {
  final String id;
  final String name;
  final String rollNo;
  final String email;
  final String phone;
  final String course;
  final DateTime? dateOfBirth;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const StudentModel({
    required this.id,
    required this.name,
    required this.rollNo,
    required this.email,
    required this.phone,
    required this.course,
    this.dateOfBirth,
    this.createdAt,
    this.updatedAt,
  });
  
  

  @override
  String toString() {
    return 'StudentModel{id: $id, name: $name, rollNo: $rollNo, email: $email, phone: $phone, course: $course, dateOfBirth: $dateOfBirth, createdAt: $createdAt, updatedAt: $updatedAt}';
  }

  /// Map for adding a new student. `createdAt` / `updatedAt` are set by the
  /// Firestore server.
  Map<String, dynamic> toCreateMap() => {
        'name': name,
        'rollNo': rollNo,
        'email': email,
        'phone': phone,
        'course': course,
        'dateOfBirth':
            dateOfBirth == null ? null : Timestamp.fromDate(dateOfBirth!),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  factory StudentModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    print("Data=== > in :: $data");
    return StudentModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      rollNo: data['rollNo'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      course: data['course'] as String? ?? '',
      dateOfBirth: (data['dateOfBirth'] as Timestamp?)?.toDate(),
      // Null briefly while a serverTimestamp is pending on a local write.
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}
