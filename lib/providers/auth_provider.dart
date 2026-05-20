import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/repositories/user_repository.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final UserRepository _userRepo = UserRepository();

  User? user;
  bool isLoading = true;
  String? error;

  /// Ảnh đại diện dạng base64 (lưu trên Firestore)
  String? _avatarBase64;
  Uint8List? _avatarBytes;

  /// Getter: bytes ảnh đại diện để hiển thị bằng MemoryImage
  Uint8List? get avatarBytes => _avatarBytes;

  /// Getter: kiểm tra có avatar hay không
  bool get hasAvatar => _avatarBytes != null && _avatarBytes!.isNotEmpty;

  AuthProvider() {
    // Lấy user hiện tại ngay khi khởi động
    user = _auth.currentUser;
    isLoading = false;

    // Load avatar nếu đã đăng nhập
    if (user != null) {
      _loadAvatar();
    }

    // Lắng nghe thay đổi trạng thái auth realtime
    _auth.authStateChanges().listen((User? firebaseUser) async {
      user = firebaseUser;
      if (user != null) {
        // Tự động tạo document users nếu chưa có
        await _userRepo.createUserIfNeeded(user!.uid, user!.email ?? '');
        // Load avatar từ Firestore
        await _loadAvatar();
      } else {
        _avatarBase64 = null;
        _avatarBytes = null;
      }
      isLoading = false;
      notifyListeners();
    });
  }

  /// Load ảnh đại diện từ Firestore
  Future<void> _loadAvatar() async {
    try {
      final base64 = await _userRepo.getAvatar(user!.uid);
      if (base64 != null && base64.isNotEmpty) {
        _avatarBase64 = base64;
        _avatarBytes = base64Decode(base64);
      }
    } catch (e) {
      debugPrint('Lỗi load avatar: $e');
    }
  }

  /// UID của user hiện tại — dùng để lưu review trên Firestore
  String? get userId => user?.uid;

  bool get isLoggedIn => user != null;

  Future<bool> login(String email, String password) async {
    try {
      error = null;
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (credential.user != null) {
        await _userRepo.createUserIfNeeded(credential.user!.uid, email);
      }
      return true;
    } on FirebaseAuthException catch (e) {
      error = _mapError(e);
      notifyListeners();
      return false;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(String email, String password) async {
    try {
      error = null;
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (credential.user != null) {
        await _userRepo.createUserIfNeeded(credential.user!.uid, email);
      }
      return true;
    } on FirebaseAuthException catch (e) {
      error = _mapError(e);
      notifyListeners();
      return false;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProfile({
    required String displayName,
    required String phone,
    String? photoUrl,
    String? newPassword,
  }) async {
    try {
      error = null;

      if (user == null) {
        error = 'Bạn chưa đăng nhập';
        notifyListeners();
        return false;
      }

      // Cập nhật displayName
      if (displayName.trim().isNotEmpty) {
        await user!.updateDisplayName(displayName.trim());
      }

      // Đổi mật khẩu
      if (newPassword != null && newPassword.trim().isNotEmpty) {
        await user!.updatePassword(newPassword.trim());
      }

      // Không gọi reload() để tránh ghi đè dữ liệu cục bộ bằng dữ liệu cũ từ server
      user = _auth.currentUser;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      error = _mapError(e);
      notifyListeners();
      return false;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> logout() async {
    _avatarBase64 = null;
    _avatarBytes = null;
    await _auth.signOut();
  }

  /// Tiện ích: lấy displayName
  String get displayName => user?.displayName ?? '';

  /// Tiện ích: lấy photoUrl (giữ lại cho tương thích)
  String get photoUrl => user?.photoURL ?? '';

  /// Tên gợi ý từ email (trước dấu @), viết hoa chữ đầu
  String get suggestedName {
    final name = displayName.trim();
    if (name.isNotEmpty) return name;

    final email = user?.email ?? '';
    if (email.isEmpty) return '';

    final localPart = email.split('@').first;
    // Chuyển dấu . hoặc _ thành khoảng trắng, capitalize
    final words = localPart
        .replaceAll(RegExp(r'[._]'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .toList();
    return words.join(' ');
  }

  /// Upload ảnh đại diện — lưu base64 vào Firestore (không cần Storage)
  Future<bool> updatePhotoFromBytes(Uint8List bytes, String fileName) async {
    try {
      error = null;
      if (user == null) {
        error = 'Bạn chưa đăng nhập';
        notifyListeners();
        return false;
      }

      // Chuyển bytes thành base64 string
      final base64String = base64Encode(bytes);

      // Lưu vào Firestore document users/{uid}
      await _userRepo.saveAvatar(user!.uid, base64String);

      // Cập nhật local state
      _avatarBase64 = base64String;
      _avatarBytes = bytes;
      notifyListeners();
      return true;
    } catch (e) {
      error = 'Không thể cập nhật ảnh: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Map Firebase error code sang tiếng Việt
  String _mapError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Tài khoản không tồn tại';
      case 'wrong-password':
        return 'Sai mật khẩu';
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không đúng';
      case 'email-already-in-use':
        return 'Email này đã được sử dụng';
      case 'weak-password':
        return 'Mật khẩu phải có ít nhất 6 ký tự';
      case 'invalid-email':
        return 'Email không hợp lệ';
      case 'too-many-requests':
        return 'Quá nhiều lần thử, vui lòng thử lại sau';
      case 'requires-recent-login':
        return 'Vui lòng đăng nhập lại để thực hiện thao tác này';
      case 'network-request-failed':
        return 'Lỗi kết nối mạng';
      default:
        return e.message ?? 'Đã có lỗi xảy ra';
    }
  }
}