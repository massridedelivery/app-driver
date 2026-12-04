import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:massdrive/features/document_registration/domain/document_photo.dart';
import 'package:massdrive/common/widgets/image_source_sheet.dart';
import 'package:massdrive/common/widgets/indicator/mass_loading_m.dart';
import 'package:massdrive/common/widgets/bank_logo_avatar.dart';

import '../../../../core/constants/app_colors.dart';
import 'package:massdrive/core/constants/thai_banks.dart';
import 'package:massdrive/core/theme/brand_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../features/dependency_injection.dart';
import '../../domain/models/bank_account_info.dart';
import '../../domain/models/registration_status.dart';
import '../../domain/repositories/document_registration_repository.dart';
import '../../../income/presentation/controllers/wallet_controller.dart';
import '../controllers/registration_controller.dart';
import '../widgets/registration_ui.dart';

class BankAccountFormScreen extends ConsumerStatefulWidget {
  const BankAccountFormScreen({super.key});

  @override
  ConsumerState<BankAccountFormScreen> createState() =>
      _BankAccountFormScreenState();
}

class _BankAccountFormScreenState extends ConsumerState<BankAccountFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _accountNameController = TextEditingController();
  final _accountNumberController = TextEditingController();

  ThaiBank? _selectedBank;
  bool _bankError = false;

  File? _selectedImage;
  String? _remoteImageUrl;
  bool _isLoadingRemoteImage = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // 1. Fetch the latest status which includes the payout method from /api/driver/payouts/method
      await ref.read(registrationControllerProvider.notifier).fetchStatus();
      if (!mounted) return;

      final state = ref.read(registrationControllerProvider);

      // 2. Pre-populate form fields with registered bank details. Resolve the
      // stored bank_name string back to a ThaiBank so the selector pre-selects.
      final bankInfo = state.bankAccountInfo;
      if (bankInfo != null) {
        setState(() {
          _selectedBank = findThaiBank(bankInfo.bankName);
        });
        _accountNameController.text = bankInfo.accountName;
        _accountNumberController.text = bankInfo.accountNumber;
      }

      // 3. Check for existing remote passbook image and retrieve temporary S3 view URL
      final remoteDoc = state.remoteDocuments[DocumentType.bankPassbook];
      if (remoteDoc != null && remoteDoc.imageUrl.isNotEmpty) {
        setState(() {
          _isLoadingRemoteImage = true;
        });
        try {
          final repository = getIt<DocumentRegistrationRepository>();
          final viewUrl = await repository.getTemporaryViewUrl(
            remoteDoc.imageUrl,
          );
          if (mounted) {
            setState(() {
              _remoteImageUrl = viewUrl;
            });
          }
        } catch (e) {
          debugPrint('Error fetching remote passbook URL: $e');
        } finally {
          if (mounted) {
            setState(() {
              _isLoadingRemoteImage = false;
            });
          }
        }
      }

      // 4. Restore local temporary path if file physically exists
      final savedDocumentPath =
          state.uploadedDocuments[DocumentType.bankPassbook];
      if (savedDocumentPath != null &&
          savedDocumentPath.isNotEmpty &&
          _selectedImage == null &&
          _remoteImageUrl == null) {
        final tempFile = File(savedDocumentPath);
        if (await tempFile.exists()) {
          setState(() {
            _selectedImage = tempFile;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _accountNameController.dispose();
    _accountNumberController.dispose();
    super.dispose();
  }

  /// Ask camera vs gallery, then pick.
  Future<void> _chooseAndPickImage() async {
    final source = await showImageSourceSheet(context);
    if (source == null) return;
    // Shrunk on pick (see docPhotoMaxSide): fast on mobile data, still
    // readable; also turns an iPhone HEIC into a JPEG.
    final pickedFile = await _picker.pickImage(
      source: source,
      maxWidth: docPhotoMaxSide.toDouble(),
      maxHeight: docPhotoMaxSide.toDouble(),
      imageQuality: docPhotoQuality,
    );
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  void _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Validate the bank selector alongside the text fields.
    final fieldsValid = _formKey.currentState?.validate() ?? false;
    if (_selectedBank == null) {
      setState(() => _bankError = true);
    }
    if (fieldsValid && _selectedBank != null) {
      if (_selectedImage == null && _remoteImageUrl == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.foundationRed800,
            content: Text(
              'กรุณาอัปโหลดรูปสมุดบัญชีธนาคาร',
              style: AppTypography.caption3.copyWith(
                color: AppColors.semanticGrayNeutralFgWhite,
              ),
            ),
          ),
        );
        return;
      }

      final info = BankAccountInfo(
        // Backend contract: bank_name is the Bank of Thailand code.
        bankName: _selectedBank!.botCode,
        accountName: _accountNameController.text.trim(),
        accountNumber: _accountNumberController.text.trim(),
      );

      final success = await ref
          .read(registrationControllerProvider.notifier)
          .submitBankDetails(info, _selectedImage);

      if (mounted) {
        if (success) {
          // Re-fetch payouts / balance on wallet controller if available
          ref.invalidate(walletControllerProvider);
          context.pop();
        } else {
          final error = ref.read(registrationControllerProvider).errorMessage;
          // Refused as too large: drop the photo so the driver takes it again.
          if (ref.read(registrationControllerProvider.notifier).lastUploadTooLarge) {
            setState(() => _selectedImage = null);
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.foundationRed800,
              content: Text(
                error ?? 'เกิดข้อผิดพลาดในการบันทึกข้อมูล',
                style: AppTypography.caption3.copyWith(
                  color: AppColors.semanticGrayNeutralFgWhite,
                ),
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registrationControllerProvider);

    final Widget? preview = _selectedImage != null
        ? Image.file(_selectedImage!, fit: BoxFit.cover)
        : _remoteImageUrl != null
        ? Image.network(_remoteImageUrl!, fit: BoxFit.cover)
        : _isLoadingRemoteImage
        ? const Center(child: MassLoadingM(size: 56))
        : null;

    return RegistrationScaffold(
      icon: Icons.account_balance_rounded,
      title: 'ข้อมูลบัญชีธนาคาร',
      step: registrationStepNumber(
        state.selectedTier,
        RegistrationItem.bank,
        server: state.server,
      ),
      total: state.selectedTier == null
          ? null
          : registrationTotalSteps(state.selectedTier!, server: state.server),
      bottom: RegistrationPrimaryButton(
        label: 'บันทึก',
        loading: state.isLoading,
        onPressed: state.isLoading ? null : _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildBankSelector(),
            _buildTextField(
              'ชื่อบัญชี (Account Name)',
              _accountNameController,
              hint: 'เช่น นาย สมชาย ใจดี',
            ),
            _buildTextField(
              'หมายเลขบัญชี (Account Number)',
              _accountNumberController,
              isNumber: true,
              hint: 'เช่น 0123456789',
            ),
            const SizedBox(height: 4),
            RegistrationUploadBox(
              label: 'รูปสมุดบัญชีธนาคารหน้าแรก',
              preview: preview,
              previewHeight: 150,
              onTap: _chooseAndPickImage,
            ),
          ],
        ),
      ),
    );
  }

  /// Bank selector: a tappable field that opens a searchable bank picker.
  Widget _buildBankSelector() {
    final brand = context.brand;
    final bank = _selectedBank;
    return RegistrationField(
      label: 'ธนาคาร (Bank)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RegistrationFieldBox(
            error: _bankError,
            onTap: _openBankPicker,
            child: Row(
              children: [
                if (bank != null) ...[
                  BankLogoAvatar(bank: bank, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      bank.nameLong,
                      style: registrationInputStyle(context),
                    ),
                  ),
                ] else
                  Expanded(
                    child: Text(
                      'เลือกธนาคาร',
                      style: AppTypography.caption4.copyWith(
                        color: brand.text3,
                      ),
                    ),
                  ),
                Icon(Icons.expand_more_rounded, color: brand.text3),
              ],
            ),
          ),
          if (_bankError) const RegistrationErrorText('กรุณาเลือกธนาคาร'),
        ],
      ),
    );
  }

  /// Bottom-sheet bank picker with a search box and logo + name list.
  Future<void> _openBankPicker() async {
    final selected = await showModalBottomSheet<ThaiBank>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.brand.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = query.trim().toLowerCase();
            final banks = q.isEmpty
                ? kThaiBanks
                : kThaiBanks
                      .where(
                        (b) =>
                            b.name.toLowerCase().contains(q) ||
                            b.nameLong.toLowerCase().contains(q) ||
                            b.nameEn.toLowerCase().contains(q) ||
                            b.code.toLowerCase().contains(q),
                      )
                      .toList();
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * 0.75,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.brand.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Text(
                        'เลือกธนาคาร',
                        style: AppTypography.heading5.copyWith(
                          color: context.brand.text1,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: TextField(
                        autofocus: false,
                        style: AppTypography.caption3.copyWith(
                          color: context.brand.text1,
                        ),
                        onChanged: (v) => setSheetState(() => query = v),
                        decoration: registrationInputDecoration(
                          context,
                          hint: 'ค้นหาธนาคาร',
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: context.brand.text3,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: banks.isEmpty
                          ? Center(
                              child: Text(
                                'ไม่พบธนาคาร',
                                style: AppTypography.caption3.copyWith(
                                  color: context.brand.text2,
                                ),
                              ),
                            )
                          : ListView.separated(
                              // Last bank clears the Android nav bar (0 while
                              // the keyboard is up — the sheet already sits
                              // above it then).
                              padding: EdgeInsets.fromLTRB(
                                12,
                                0,
                                12,
                                MediaQuery.paddingOf(ctx).bottom,
                              ),
                              itemCount: banks.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: context.brand.line),
                              itemBuilder: (_, i) {
                                final b = banks[i];
                                final isSel = _selectedBank?.code == b.code;
                                return ListTile(
                                  leading: BankLogoAvatar(bank: b, size: 40),
                                  title: Text(
                                    b.nameLong,
                                    style: AppTypography.caption3.copyWith(
                                      color: context.brand.text1,
                                    ),
                                  ),
                                  subtitle: Text(
                                    b.nameEn,
                                    style: AppTypography.caption4.copyWith(
                                      color: context.brand.text2,
                                    ),
                                  ),
                                  trailing: isSel
                                      ? Icon(
                                          Icons.check_circle_rounded,
                                          color: context.brand.red,
                                        )
                                      : null,
                                  onTap: () => Navigator.pop(ctx, b),
                                );
                              },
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

    if (selected != null) {
      setState(() {
        _selectedBank = selected;
        _bankError = false;
      });
    }
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    bool isNumber = false,
    String? hint,
  }) {
    return RegistrationField(
      label: label,
      child: TextFormField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        style: registrationInputStyle(context),
        decoration: registrationInputDecoration(context, hint: hint),
        validator: (value) => (value == null || value.trim().isEmpty)
            ? 'กรุณากรอกข้อมูลให้ครบถ้วน'
            : null,
      ),
    );
  }
}
