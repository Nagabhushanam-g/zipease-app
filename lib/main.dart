import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import 'services/ad_service.dart';
import 'services/archive_service.dart';
import 'services/consent_service.dart';
import 'services/archive_library.dart';
import 'screens/my_files_screen.dart';
import 'services/archive_file_types.dart';
import 'services/archive_folder_tree.dart';
import 'services/export_service.dart';
import 'services/zip_import_service.dart';
import 'widgets/test_banner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The first screen must never wait for Google Play services or an ad network.
  runApp(const ZipEaseApp());
}

class ZipEaseApp extends StatelessWidget {
  const ZipEaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ZipEase',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4658C9)),
        scaffoldBackgroundColor: const Color(0xFFF7F8FC),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF7F8FC)),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Set after the approved public privacy website is deployed.
  static const _privacyPolicyUrl = String.fromEnvironment(
    'ZIPEASE_PRIVACY_POLICY_URL',
    defaultValue: '',
  );

  bool get _hasPublicPrivacyPolicy {
    final url = Uri.tryParse(_privacyPolicyUrl);
    return url != null && url.scheme == 'https' && url.host.isNotEmpty;
  }

  final _archiveService = ArchiveService();
  final _ads = InterstitialCoordinator();
  bool _busy = false;
  bool _adsReady = false;
  bool _privacyOptionsRequired = false;
  bool _adInitializationStarted = false;
  bool _openingZip = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    // Initialize ads only AFTER Flutter has drawn the home screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeAds();
      ZipImportService.registerOpenWithHandler(
        _openSelectedZip,
        _error,
      ).catchError((Object error) {
        _error(error);
      });
    });
  }

  Future<void> _initializeAds() async {
    const adsEnabled = bool.fromEnvironment(
      'ZIPEASE_ENABLE_ADS', defaultValue: true,
    );
    if (!adsEnabled || !mounted) return;
    if (TestAds.playRelease) {
      final allowed = await AdConsent.canLoadAds();
      final privacyOptions = await AdConsent.privacyOptionsRequired();
      if (!mounted) return;
      setState(() => _privacyOptionsRequired = privacyOptions);
      if (!allowed) return;
    }
    _ads.setAllowed(true);
    await _startAdSdk();
  }

  Future<void> _startAdSdk() async {
    if (_adInitializationStarted || !mounted) return;
    _adInitializationStarted = true;
    try {
      await MobileAds.instance.initialize().timeout(
        const Duration(seconds: 12),
      );
      if (!mounted) return;
      setState(() => _adsReady = true);
      _ads.preload();
    } catch (error) {
      debugPrint('ZipEase: ads unavailable; ZIP processing continues: $error');
      _adInitializationStarted = false;
    }
  }

  void _openAdPrivacyOptions() {
    AdConsent.showPrivacyOptions(() async {
      if (!mounted) return;
      final allowed = await ConsentInformation.instance.canRequestAds();
      if (!mounted) return;
      _ads.setAllowed(allowed);
      if (!allowed) {
        setState(() => _adsReady = false);
      } else {
        if (_adInitializationStarted) {
          setState(() => _adsReady = true);
          _ads.preload();
        } else {
          await _startAdSdk();
        }
      }
    });
  }

  Future<void> _openPrivacyPolicyWebsite() async {
    final url = Uri.tryParse(_privacyPolicyUrl);
    if (url == null || url.scheme != 'https' || url.host.isEmpty) return;
    try {
      final opened = await launchUrl(
        url, mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot open the privacy policy webpage.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot open the privacy policy webpage.')),
        );
      }
    }
  }

  void _showPrivacyInformation() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ZipEase Privacy'),
        content: const SingleChildScrollView(
          child: Text(
            'Your files are processed on this device. Created ZIPs, extracted '
            'folders, and backup copies remain local unless you choose to '
            'export or share them. ZipEase does not upload archive contents '
            'to a developer server.\n\n'
            'When advertisements are enabled, Google Mobile Ads may process '
            'device identifiers, diagnostics, and ad-interaction data under '
            'Google’s advertising and privacy policies. Consent choices are '
            'managed through Google’s privacy form where required.\n\n'
            'Removing ZipEase deletes private My Files storage, so export a '
            'backup before uninstalling. Refer to the public privacy policy '
            'in the Google Play listing for full disclosures.',
          ),
        ),
        actions: [
          if (_hasPublicPrivacyPolicy)
            TextButton.icon(
              onPressed: _openPrivacyPolicyWebsite,
              icon: const Icon(Icons.open_in_new_outlined),
              label: const Text('Full privacy policy'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    ZipImportService.detachOpenWithHandler();
    _ads.dispose();
    super.dispose();
  }

  void _error(Object error) {
    if (!mounted) return;
    final message = error is FormatException
        ? error.message
        : error is PlatformException
            ? (error.message ?? 'Could not read the selected ZIP.')
            : 'Could not complete the operation. Check the ZIP file, password, or available storage.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _perform(Future<ArchiveOutput> Function() job, String description,
      {String? sourceName}) async {
    setState(() { _busy = true; _status = description; });
    try {
      final output = await job();
      if (mounted) setState(() => _status = 'Saving to My Files…');
      // Permanently retain every successful create/extract operation.
      final stored = await ArchiveLibrary().keep(output, sourceName: sourceName);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (context) =>
            ResultScreen(output: stored, service: _archiveService, ads: _ads)),
      );
    } catch (error) {
      _error(error);
    } finally {
      if (mounted) setState(() { _busy = false; _status = ''; });
    }
  }

  Future<void> _compress() async {
    if (_busy) return;
    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (!mounted || files.isEmpty) return;
      final archiveName = await _zipNamePrompt(files.length);
      if (!mounted || archiveName == null) return;
      await _perform(
        () => _archiveService.compress(files, archiveName: archiveName),
        'Creating your ZIP file…',
      );
    } catch (error) { _error(error); }
  }

  Future<String?> _zipNamePrompt(int fileCount) async {
    final now = DateTime.now();
    final date = '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    final controller = TextEditingController(text: 'Archive_$date');
    String? validationError;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: const Text('Name your ZIP'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$fileCount selected file(s)'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'ZIP filename',
                    suffixText: '.zip',
                    border: const OutlineInputBorder(),
                    errorText: validationError,
                  ),
                  onChanged: (_) => update(() => validationError = null),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  try {
                    final filename = ArchiveService.normalizeArchiveName(
                      controller.text,
                    );
                    Navigator.pop(dialogContext, filename);
                  } on FormatException catch (error) {
                    update(() => validationError = error.message);
                  }
                },
                child: const Text('Create ZIP'),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _extract() => _extractPicked(browseAllFiles: false);

  Future<void> _browseAllZipFiles() => _extractPicked(browseAllFiles: true);

  Future<void> _extractPicked({required bool browseAllFiles}) async {
    if (_busy || _openingZip) return;
    try {
      final selected = await ZipImportService.pickZip(
        browseAllFiles: browseAllFiles,
      );
      if (selected != null) await _openSelectedZip(selected);
    } catch (error) {
      _error(error);
    }
  }

  /// Shared by file pickers and Android's Open with/VIEW integration.
  Future<void> _openSelectedZip(PickedZip selected) async {
    try {
      if (!mounted) return;
      if (_busy || _openingZip) {
        _error(const FormatException(
          'Finish the current ZIP operation before opening another archive.',
        ));
        return;
      }
      _openingZip = true;
      final password = await _passwordPrompt();
      if (password == null || !mounted) return;
      await _perform(
        () => _archiveService.extractLocalZip(
          selected.path,
          password: password,
        ),
        'Extracting your ZIP file…',
        sourceName: selected.name,
      );
    } catch (error) {
      _error(error);
    } finally {
      _openingZip = false;
      // Only the temporary imported copy is removed, not the original ZIP.
      try {
        await selected.deleteTemporaryCopy();
      } catch (error) {
        debugPrint('Failed to remove ZIP temporary copy: $error');
      }
    }
  }

  Future<String?> _passwordPrompt() async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Extract ZIP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('If your archive is password-protected, enter the password. Otherwise leave it blank.'),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password (optional)', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Extract')),
          ],
        ),
      );
    } finally { controller.dispose(); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ZipEase', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (_privacyOptionsRequired)
            IconButton(
              onPressed: _openAdPrivacyOptions,
              tooltip: 'Ad privacy choices',
              icon: const Icon(Icons.shield_outlined),
            ),
          IconButton(
            onPressed: _showPrivacyInformation,
            tooltip: 'Privacy information',
            icon: const Icon(Icons.privacy_tip_outlined),
          ),
          IconButton(
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'ZipEase',
              applicationVersion: '1.0.0',
              children: [const Text(
                'Free ZIP compression and extraction with on-device file storage.',
              )],
            ),
            icon: const Icon(Icons.info_outline),
            tooltip: 'About ZipEase',
          ),
        ],
      ),
      bottomNavigationBar: _adsReady ? const TestBanner() : null,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 26), children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF485DD4), Color(0xFF6B7CF1)]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.folder_zip_outlined, color: Colors.white, size: 40),
              SizedBox(height: 24),
              Text('Files made simple.', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Colors.white)),
              SizedBox(height: 7),
              Text('Create and open ZIP files securely, without uploading anything.',
                style: TextStyle(color: Color(0xFFE9ECFF), height: 1.4)),
            ]),
          ),
          const SizedBox(height: 22),
          Text('What would you like to do?', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.unarchive_outlined,
            title: 'Extract ZIP',
            description: 'Unzip files and export the extracted folder',
            onTap: _busy ? null : _extract,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _browseAllZipFiles,
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: const Text("Can't find the ZIP? Browse all files"),
            ),
          ),
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.archive_outlined,
            title: 'Create ZIP',
            description: 'Select multiple files and compress them',
            onTap: _busy ? null : _compress,
          ),
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.folder_copy_outlined,
            title: 'My Files',
            description: 'Created ZIPs and extracted photos, Word, Excel, PPT, APK and more',
            onTap: _busy ? null : () {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(builder: (_) => const MyFilesScreen()),
              );
            },
          ),
          if (_busy) ...[
            const SizedBox(height: 22),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(_status, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 20),
          const Row(children: [Icon(Icons.lock_outline, size: 18, color: Color(0xFF65718A)),
            SizedBox(width: 8), Expanded(child: Text('Private by design · Works offline · No file uploads',
              style: TextStyle(color: Color(0xFF65718A), fontSize: 12)))]),
        ]),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.icon, required this.title, required this.description, required this.onTap});
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(
              color: const Color(0xFFEEF0FF), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: const Color(0xFF4658C9), size: 28)),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 4),
              Text(description, style: const TextStyle(fontSize: 12, color: Color(0xFF647085))),
            ])),
            const Icon(Icons.chevron_right, color: Color(0xFF65718A)),
          ]),
        ),
      ),
    );
  }
}

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.output, required this.service, required this.ads});

  final ArchiveOutput output;
  final ArchiveService service;
  final InterstitialCoordinator ads;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final Future<List<String>> _preview = widget.service.preview(widget.output);
  late final Future<ArchiveFolderNode> _tree = _loadTree();
  late final Future<String> _sourceName = widget.output.isDirectory
      ? ArchiveLibrary().extractionName(p.basename(widget.output.path))
      : Future<String>.value('');
  List<String> _location = [];
  bool _saving = false;
  bool _saved = false;
  String _filter = '';

  Future<ArchiveFolderNode> _loadTree() async {
    if (!widget.output.isDirectory) return ArchiveFolderNode('', '');
    final sessionId = p.basename(widget.output.path);
    final library = ArchiveLibrary();
    final entries = (await library.files()).where((entry) =>
        !entry.created &&
        p.split(entry.relativePath).first == sessionId).toList();
    final directories = await library.folderPaths(sessionId);
    return ArchiveFolderNode.build(entries, folderPaths: directories);
  }

  Future<void> _export({
    required String path,
    required String fileName,
    required bool wholeOutput,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final saved = await ExportService.saveToDevice(path, fileName: fileName);
      if (!mounted) return;
      if (saved) {
        if (wholeOutput) setState(() => _saved = true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Saved ${fileName} to your selected location.'),
        ));
        widget.ads.onSuccessfulExport();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save. Check file name, space and folder access.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    var name = p.basename(widget.output.path);
    if (widget.output.isDirectory) {
      final zipName = await ArchiveLibrary().extractionName(name);
      name = ArchiveLibrary.exportFolderName(zipName);
    }
    await _export(
      path: widget.output.path,
      fileName: name,
      wholeOutput: true,
    );
  }

  Future<void> _saveFile(String relativeName) async {
    // Names originate from our extracted folder scan. Android also checks
    // the canonical source path is located inside app-private storage.
    if (relativeName.isEmpty || p.isAbsolute(relativeName) ||
        p.split(relativeName).contains('..')) return;
    await _export(
      path: p.join(widget.output.path, relativeName),
      fileName: p.basename(relativeName),
      wholeOutput: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFolder = widget.output.isDirectory;
    return Scaffold(
      appBar: AppBar(title: const Text('Completed')),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.check_circle_rounded, size: 64, color: Color(0xFF369A73)),
          const SizedBox(height: 12),
          Text(isFolder ? 'ZIP extracted successfully' : 'ZIP created successfully',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 21)),
          const SizedBox(height: 6),
          Text('${widget.output.fileCount} file(s)', textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF647085))),
          const SizedBox(height: 6),
          const Text('Saved automatically in My Files',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF369A73), fontSize: 12)),
          const SizedBox(height: 16),
          if (isFolder) ...[
            FutureBuilder<String>(
              future: _sourceName,
              builder: (context, snapshot) => Text(
                'From ZIP: ${snapshot.data ?? 'Loading archive name…'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 4),
            const Text('Browse original folders · tap a file to save it',
              style: TextStyle(fontSize: 12, color: Color(0xFF647085))),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search files in the ZIP',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) => setState(
                () => _filter = value.toLowerCase().trim(),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: Card(
              child: _filter.isEmpty
                  ? FutureBuilder<ArchiveFolderNode>(
                      future: _tree,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Center(child: Text(
                            'Unable to browse extracted folders.'));
                        }
                        if (!snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final current = snapshot.data!.folderAt(_location);
                        return Column(children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(children: [
                              TextButton.icon(
                                onPressed: () => setState(() => _location = []),
                                icon: const Icon(Icons.folder_zip_outlined, size: 18),
                                label: const Text('ZIP'),
                              ),
                              for (var i = 0; i < _location.length; i++) ...[
                                const Icon(Icons.chevron_right, size: 16),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _location = _location.take(i + 1).toList();
                                  }),
                                  child: Text(_location[i]),
                                ),
                              ],
                            ]),
                          ),
                          const Divider(height: 1),
                          Expanded(child: ListView(children: [
                            for (final folder in current.orderedFolders)
                              ListTile(
                                leading: const Icon(Icons.folder_outlined),
                                title: Text(folder.name),
                                subtitle: Text('${folder.fileCount} file(s)'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => setState(() {
                                  _location = [..._location, folder.name];
                                }),
                              ),
                            for (final entry in current.orderedFiles)
                              ListTile(
                                leading: Icon(ArchiveFileTypes.icon(entry.name)),
                                title: Text(entry.name),
                                subtitle: Text(ArchiveFileTypes.label(entry.name)),
                                trailing: const Icon(Icons.save_alt_outlined),
                                enabled: !_saving,
                                onTap: () => _saveFile(p.joinAll(
                                  p.split(entry.relativePath).skip(1),
                                )),
                              ),
                            if (current.orderedFolders.isEmpty &&
                                current.orderedFiles.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text('This folder is empty.',
                                  textAlign: TextAlign.center),
                              ),
                          ])),
                        ]);
                      },
                    )
                  : FutureBuilder<List<String>>(
                      future: _preview,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Center(child: Text(
                            'Unable to search extracted files.'));
                        }
                        if (!snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final visible = snapshot.data!.where((name) =>
                            name.toLowerCase().contains(_filter)).toList();
                        if (visible.isEmpty) {
                          return const Center(child: Text('No matching files.'));
                        }
                        return ListView.builder(
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final name = visible[index];
                            return ListTile(
                              leading: Icon(ArchiveFileTypes.icon(name)),
                              title: Text(name, maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                              subtitle: Text(ArchiveFileTypes.label(name)),
                              trailing: const Icon(Icons.save_alt_outlined),
                              enabled: !_saving,
                              onTap: () => _saveFile(name),
                            );
                          },
                        );
                      },
                    ),
            )),
          ] else const Spacer(),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(_saved ? Icons.check : Icons.save_alt),
            label: Text(_saving ? 'Saving…' :
              isFolder ? 'Export extracted folder' : 'Save ZIP to device'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _saving ? null : () {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(builder: (_) => const MyFilesScreen()),
              );
            },
            icon: const Icon(Icons.folder_copy_outlined),
            label: const Text('View My Files'),
          ),
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Back to home'),
          ),
        ]),
      )),
    );
  }
}
