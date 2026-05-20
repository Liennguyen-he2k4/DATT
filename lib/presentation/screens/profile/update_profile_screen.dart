import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../providers/auth_provider.dart';

class UpdateProfileScreen extends StatefulWidget {
  const UpdateProfileScreen({super.key});

  @override
  State<UpdateProfileScreen> createState() => _UpdateProfileScreenState();
}

class _UpdateProfileScreenState extends State<UpdateProfileScreen> {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();

  bool obscurePassword = true;
  bool isSaving = false;

  static const Color primary = Color(0xFF154212);
  static const Color background = Color(0xFFF9FAF2);
  static const Color surfaceVariant = Color(0xFFE2E3DC);

  @override
  void initState() {
    super.initState();

    final auth = context.read<AuthProvider>();
    nameCtrl.text = auth.suggestedName;
    phoneCtrl.text = '';
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(BuildContext ctx) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery, maxWidth: 512, imageQuality: 80,
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';

    if (!ctx.mounted) return;

    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Color(0xFF154212)),
      ),
    );

    final ok = await ctx.read<AuthProvider>().updatePhotoFromBytes(bytes, fileName);

    if (!ctx.mounted) return;
    Navigator.pop(ctx); // dismiss loading

    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Cập nhật ảnh thành công'
            : (ctx.read<AuthProvider>().error ?? 'Lỗi cập nhật ảnh')),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => isSaving = true);

    final ok = await context.read<AuthProvider>().updateProfile(
      displayName: nameCtrl.text.trim(),
      phone: phoneCtrl.text.trim(),
      newPassword: passwordCtrl.text.trim().isEmpty
          ? null
          : passwordCtrl.text.trim(),
    );

    if (!mounted) return;

    setState(() => isSaving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cập nhật hồ sơ thành công')),
      );
      Navigator.pop(context);
    } else {
      final error = context.read<AuthProvider>().error ?? 'Cập nhật thất bại';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, size: 30),
                  ),
                  const Expanded(
                    child: Text(
                      'Cập nhật hồ sơ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 34, 24, 24),
                children: [
                  Center(
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 66,
                              backgroundColor: surfaceVariant,
                              backgroundImage: auth.hasAvatar
                                  ? MemoryImage(auth.avatarBytes!)
                                  : null,
                              child: !auth.hasAvatar
                                  ? const Icon(
                                Icons.person,
                                size: 64,
                                color: primary,
                              )
                                  : null,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 4,
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: background,
                                    width: 3,
                                  ),
                                ),
                                child: IconButton(
                                  onPressed: () => _pickAvatar(context),
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Thay đổi ảnh đại diện',
                          style: TextStyle(
                            color: primary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 58),

                  const Text(
                    'Họ và tên',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProfileInput(
                    controller: nameCtrl,
                    icon: Icons.person_outline,
                    hintText: 'Nhập họ và tên',
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Số điện thoại',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProfileInput(
                    controller: phoneCtrl,
                    icon: Icons.phone_iphone,
                    hintText: 'Nhập số điện thoại',
                    keyboardType: TextInputType.phone,
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Mật khẩu',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProfileInput(
                    controller: passwordCtrl,
                    icon: Icons.lock_outline,
                    hintText: 'Nhập mật khẩu mới',
                    obscureText: obscurePassword,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => obscurePassword = !obscurePassword);
                      },
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Để trống nếu không muốn thay đổi',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),

            Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              decoration: BoxDecoration(
                color: background,
                border: Border(
                  top: BorderSide(
                    color: Colors.black.withOpacity(0.08),
                  ),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 62,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: isSaving ? null : _save,
                  child: isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                    'Cập nhật',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInput extends StatelessWidget {
  final TextEditingController controller;
  final IconData icon;
  final String hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;

  const _ProfileInput({
    required this.controller,
    required this.icon,
    required this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.suffixIcon,
  });

  static const Color surfaceVariant = Color(0xFFE2E3DC);

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 20),
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: Icon(icon, size: 28),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 20,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: surfaceVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFF154212),
            width: 1.6,
          ),
        ),
      ),
    );
  }
}