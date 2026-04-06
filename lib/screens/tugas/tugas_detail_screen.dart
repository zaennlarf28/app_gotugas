import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../../services/api_service.dart';

// ── Brand tokens ──────────────────────────────────────────────
const _kGreen = Color(0xFF16A34A);
const _kGreenLight = Color(0xFFDCFCE7);
const _kGreenMid = Color(0xFF22C55E);
const _kSurface = Color(0xFFFFFFFF);
const _kBg = Color(0xFFF9FAFB);
const _kBorder = Color(0xFFE5E7EB);
const _kText = Color(0xFF111827);
const _kTextSub = Color(0xFF6B7280);
const _kTextHint = Color(0xFF9CA3AF);
const _kRed = Color(0xFFDC2626);
const _kOrange = Color(0xFFEA580C);
const _kAmber = Color(0xFFD97706);

class TugasDetailScreen extends StatefulWidget {
  final int tugasId;
  final String judulTugas;

  const TugasDetailScreen({
    super.key,
    required this.tugasId,
    required this.judulTugas,
  });

  @override
  State<TugasDetailScreen> createState() => _TugasDetailScreenState();
}

class _TugasDetailScreenState extends State<TugasDetailScreen>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _tugas;
  bool _isLoading = true;
  bool _isSubmitting = false;
  PlatformFile? _selectedFile;
  final _catatanController = TextEditingController();
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _loadDetail();
  }

  @override
  void dispose() {
    _catatanController.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiService.get('/tugas/${widget.tugasId}');
      setState(() => _tugas = response['tugas']);
      _fadeCtrl.forward(from: 0);
    } catch (e) {
      _showSnackbar('Gagal memuat tugas', isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (result != null) {
      setState(() => _selectedFile = result.files.first);
    }
  }

  Future<void> _kumpulkan() async {
    if (_selectedFile == null) {
      _showSnackbar('Pilih file terlebih dahulu', isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final token = await ApiService.getToken();
      final uri = Uri.parse(
        '${ApiService.baseUrl}/tugas/${widget.tugasId}/kumpulkan',
      );
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        });
      if (_catatanController.text.isNotEmpty) {
        request.fields['catatan'] = _catatanController.text;
      }
      final ext = _selectedFile!.extension ?? 'pdf';
      final bytes = _selectedFile!.bytes;
      if (bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: _selectedFile!.name,
            contentType: MediaType('application', ext),
          ),
        );
      } else if (_selectedFile!.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            _selectedFile!.path!,
            filename: _selectedFile!.name,
            contentType: MediaType('application', ext),
          ),
        );
      } else {
        _showSnackbar('Gagal membaca file', isError: true);
        setState(() => _isSubmitting = false);
        return;
      }
      final streamed = await request.send();
      if (streamed.statusCode == 201) {
        _showSnackbar('Tugas berhasil dikumpulkan! 🎉');
        setState(() {
          _selectedFile = null;
          _catatanController.clear();
        });
        _loadDetail();
      } else {
        final body = await streamed.stream.bytesToString();
        debugPrint('Error: $body');
        _showSnackbar('Gagal mengumpulkan tugas', isError: true);
      }
    } catch (e) {
      _showSnackbar('Error: $e', isError: true);
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _showSnackbar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? _kRed : _kGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        elevation: 0,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _formatDeadline(String? deadline) {
    if (deadline == null) return '-';
    try {
      final dt = DateTime.parse(deadline);
      const months = [
        '',
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ];
      return '${dt.day} ${months[dt.month]} ${dt.year}  •  '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WIB';
    } catch (_) {
      return deadline ?? '-';
    }
  }

  Color _deadlineColor(String? deadline) {
    if (deadline == null) return _kTextHint;
    try {
      final diff = DateTime.parse(deadline).difference(DateTime.now()).inDays;
      if (diff < 0) return _kRed;
      if (diff <= 2) return _kOrange;
      if (diff <= 7) return _kAmber;
      return _kGreen;
    } catch (_) {
      return _kTextHint;
    }
  }

  String _deadlineLabel(String? deadline) {
    if (deadline == null) return '';
    try {
      final diff = DateTime.parse(deadline).difference(DateTime.now()).inDays;
      if (diff < 0) return 'Sudah lewat';
      if (diff == 0) return 'Hari ini!';
      if (diff == 1) return 'Besok';
      if (diff <= 7) return '$diff hari lagi';
      return '';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: _kBg,
        appBar: _buildAppBar(context, isLoading: true),
        body: const Center(
          child: CircularProgressIndicator(color: _kGreen, strokeWidth: 2.5),
        ),
      );
    }

    final pengumpulan = _tugas?['pengumpulan'];
    final sudahKumpul = pengumpulan != null;
    final sudahDinilai = pengumpulan?['status'] == 'dinilai';
    final deadlineColor = _deadlineColor(_tugas?['deadline']);
    final deadlineLabel = _deadlineLabel(_tugas?['deadline']);

    return Scaffold(
      backgroundColor: _kBg,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── App Bar ──────────────────────────────────────
            SliverAppBar(
              pinned: true,
              expandedHeight: 200,
              backgroundColor: _kSurface,
              foregroundColor: _kText,
              elevation: 0,
              surfaceTintColor: _kSurface,
              shadowColor: Colors.black.withOpacity(0.05),
              leading: Padding(
                padding: const EdgeInsets.all(10),
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _kBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _kBorder),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 15,
                      color: _kText,
                    ),
                  ),
                ),
              ),
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                background: Container(
                  color: _kSurface,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Kelas chip
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _kGreenLight,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.class_outlined,
                                    size: 11,
                                    color: _kGreen,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _tugas?['kelas'] ?? '-',
                                    style: const TextStyle(
                                      color: _kGreen,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _tugas?['judul'] ?? widget.judulTugas,
                              style: const TextStyle(
                                color: _kText,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            // Deadline pill
                            Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 13,
                                  color: deadlineColor,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _formatDeadline(_tugas?['deadline']),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: deadlineColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (deadlineLabel.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: deadlineColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      deadlineLabel,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: deadlineColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: _kBorder),
                    ],
                  ),
                ),
              ),
              title: Text(
                widget.judulTugas,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: _kText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // ── Body ─────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Detail tugas
                    _Card(
                      child: Column(
                        children: [
                          _DetailRow(
                            icon: Icons.format_list_bulleted_rounded,
                            label: 'Perintah',
                            value: _tugas?['perintah'] ?? '-',
                            iconColor: _kGreen,
                            iconBg: _kGreenLight,
                          ),
                          _Divider(),
                          _DetailRow(
                            icon: Icons.description_outlined,
                            label: 'Deskripsi',
                            value: _tugas?['deskripsi'] ?? '-',
                            iconColor: const Color(0xFF0369A1),
                            iconBg: const Color(0xFFE0F2FE),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Status pengumpulan
                    if (sudahKumpul) ...[
                      _StatusBanner(
                        sudahDinilai: sudahDinilai,
                        nilai: pengumpulan?['nilai'],
                        catatan: pengumpulan?['catatan'],
                      ),
                      const SizedBox(height: 100),
                    ],

                    // Form kumpulkan
                    if (!sudahKumpul) ...[
                      _SectionLabel(
                        icon: Icons.upload_file_rounded,
                        text: 'Kumpulkan Tugas',
                      ),
                      const SizedBox(height: 12),
                      _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Upload area
                            _UploadArea(
                              selectedFile: _selectedFile,
                              onTap: _pickFile,
                              onRemove: () =>
                                  setState(() => _selectedFile = null),
                            ),
                            const SizedBox(height: 14),

                            // Catatan
                            TextField(
                              controller: _catatanController,
                              maxLines: 3,
                              style: const TextStyle(
                                fontSize: 13,
                                color: _kText,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Catatan tambahan (opsional)...',
                                hintStyle: const TextStyle(
                                  color: _kTextHint,
                                  fontSize: 13,
                                ),
                                filled: true,
                                fillColor: _kBg,
                                contentPadding: const EdgeInsets.all(14),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: _kBorder),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: _kBorder),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: _kGreen,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Submit button
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _isSubmitting ? null : _kumpulkan,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _kGreen,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: _kGreen.withOpacity(
                                    0.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                                child: _isSubmitting
                                    ? const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Mengirim...',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.send_rounded, size: 17),
                                          SizedBox(width: 8),
                                          Text(
                                            'Kumpulkan Tugas',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 100),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context, {bool isLoading = false}) {
    return AppBar(
      backgroundColor: _kSurface,
      foregroundColor: _kText,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(
        widget.judulTugas,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          color: _kText,
        ),
      ),
    );
  }
}

// ── Reusable Widgets ──────────────────────────────────────────

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Divider(height: 24, color: _kBorder, thickness: 1);
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SectionLabel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _kGreenLight,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: _kGreen),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _kText,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;
  final Color iconBg;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.iconColor,
    required this.iconBg,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 15),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: _kTextHint,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: _kText,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final bool sudahDinilai;
  final dynamic nilai;
  final dynamic catatan;

  const _StatusBanner({required this.sudahDinilai, this.nilai, this.catatan});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Status header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: sudahDinilai ? _kGreen.withOpacity(0.3) : _kBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: sudahDinilai
                          ? _kGreenLight
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      sudahDinilai
                          ? Icons.verified_rounded
                          : Icons.hourglass_bottom_rounded,
                      color: sudahDinilai ? _kGreen : _kAmber,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sudahDinilai ? 'Sudah Dinilai' : 'Menunggu Penilaian',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: sudahDinilai ? _kGreen : _kAmber,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sudahDinilai
                              ? 'Guru telah memberikan nilai'
                              : 'Tugasmu sudah dikumpulkan',
                          style: const TextStyle(
                            fontSize: 11,
                            color: _kTextSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Nilai badge
                  if (sudahDinilai)
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: _kGreenLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _kGreen.withOpacity(0.3)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${nilai ?? '-'}',
                            style: const TextStyle(
                              color: _kGreen,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Nilai',
                            style: TextStyle(
                              color: _kGreen,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),

              // Catatan siswa
              if (catatan != null && catatan.toString().isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _kBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _kBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.sticky_note_2_outlined,
                        size: 14,
                        color: _kTextHint,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Catatan kamu',
                              style: TextStyle(
                                fontSize: 10,
                                color: _kTextHint,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              catatan.toString(),
                              style: const TextStyle(
                                fontSize: 13,
                                color: _kText,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _UploadArea extends StatelessWidget {
  final PlatformFile? selectedFile;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _UploadArea({
    required this.selectedFile,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selectedFile != null ? _kGreenLight : _kBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selectedFile != null ? _kGreen : _kBorder,
            width: selectedFile != null ? 1.5 : 1,
          ),
        ),
        child: selectedFile != null
            ? Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _kGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.insert_drive_file_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedFile!.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: _kText,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${(selectedFile!.size / 1024).toStringAsFixed(1)} KB  •  ${selectedFile!.extension?.toUpperCase() ?? ''}',
                          style: const TextStyle(
                            color: _kTextSub,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: onRemove,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _kBorder),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: _kTextSub,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _kGreenLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.cloud_upload_outlined,
                      color: _kGreen,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Tap untuk pilih file',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _kText,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'PDF · DOC · DOCX · JPG · PNG',
                    style: TextStyle(color: _kTextHint, fontSize: 11),
                  ),
                ],
              ),
      ),
    );
  }
}
