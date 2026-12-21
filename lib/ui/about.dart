// The shared about/onboarding content page: ONE content source, shown
// full-page on the first start ([AboutPage.onboarding]) and from the
// settings pane's about entry afterwards.
//
// Flutter's showAboutDialog is deliberately NOT used: it hard-wires the
// license-chapter surface and can host neither the German-first warning
// content nor the first-start "continue" affordance.
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../providers.dart';

/// The onboarding page's continue action: flips the (hydratable, persisted)
/// onboarding flag; the write-through listener and the [_HomeGate] rebuild
/// take care of the rest — no navigation dance needed.
void completeOnboarding(WidgetRef ref) {
  ref.read(onboardingCompletedProvider.notifier).set(true);
}

/// Tap target of the contact rows: opens the bound URL in the system
/// browser/app. Launch failures are swallowed BY DESIGN: an offline device
/// or a missing handler must never crash the about page — every target is
/// also visible as row text, so the pointer stays usable either way.
Future<void> _openContactUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url));
  } catch (error) {
    // Swallowed by design (see above).
  }
}

/// Tap target of the license-details row: opens Flutter's in-app license
/// page, where the bundled license texts are collected. A failed
/// package-info lookup is swallowed like a failed URL launch: it costs the
/// version line, never the page.
Future<void> _showLicenseDetails(
  BuildContext context,
  AppLocalizations l10n,
) async {
  PackageInfo? info;
  try {
    info = await PackageInfo.fromPlatform();
  } catch (error) {
    // Swallowed by design (see above).
  }
  if (!context.mounted) {
    return;
  }
  showLicensePage(
    context: context,
    applicationName: l10n.appTitle,
    applicationVersion: info?.version,
    // License facts, not prose: a literal instead of an arb string.
    applicationLegalese: '© 2026 Benedikt Burger — Apache-2.0.',
  );
}

class AboutPage extends ConsumerWidget {
  const AboutPage({super.key, this.onboarding = false, this.webOverride});

  /// Full-page variant on the first start: AppBar without a back affordance
  /// (the only way forward is "Continue") plus the continue button itself.
  final bool onboarding;

  /// Test seam for the compile-time `kIsWeb` gate; never user-facing or
  /// persisted.
  final bool? webOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.aboutTitle),
        // No way back into the shell before continuing (there IS no shell
        // behind this page on the first start).
        automaticallyImplyLeading: !onboarding,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // The version comes from the INSTALLED binary, never from a
          // pubspec mirror; a missing version hides the line entirely.
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                // Failed or in flight: no line, no placeholder.
                return const SizedBox.shrink();
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l10n.appTitle} · '
                    '${l10n.aboutVersion(snapshot.data!.version)}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
          ),
          // The method warning: the reason this page exists at all.
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.aboutWarningTitle,
                          style: theme.textTheme.titleSmall!.copyWith(
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Selectable: the site is copyable text, not a tap target.
                  SelectableText(
                    l10n.aboutWarningBody,
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.aboutPosture, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          if (onboarding && (webOverride ?? kIsWeb)) ...[
            const _WebOnboardingSection(),
            const SizedBox(height: 24),
          ],
          // Bundled license texts must stay readable offline
          // (redistribution obligations); the details row below opens them.
          Text(l10n.aboutLicenseHeading, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SelectableText(
            l10n.aboutLicenseBody,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          // Navigation, not a URL launch: outside the contact rows' loop.
          Card(
            child: ListTile(
              onTap: () => _showLicenseDetails(context, l10n),
              title: Text(
                l10n.aboutLicenseDetailsRow,
                style: theme.textTheme.titleSmall,
              ),
              trailing: const Icon(Icons.description),
            ),
          ),
          const SizedBox(height: 24),
          Text(l10n.aboutPrivacyHeading, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(l10n.aboutPrivacyBody, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          // Points to the export card's backup role (settingsExportNote).
          Text(l10n.aboutBackupHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          // Pointer rows only, no endorsement wording. Targets come from the
          // per-locale arb strings: English falls back to the general site
          // instead of deep-linking German-only pages; the issue tracker is
          // an app fact and identical in both locales.
          Text(l10n.aboutContactHeading, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (String label, String url) in <(String, String)>[
            (l10n.aboutContactWebsite, l10n.aboutContactWebsiteUrl),
            (l10n.aboutContactCourses, l10n.aboutContactCoursesUrl),
            (l10n.aboutContactConsultation, l10n.aboutContactConsultationUrl),
            (l10n.aboutContactBooks, l10n.aboutContactBooksUrl),
            (l10n.aboutContactsUpdates, l10n.aboutContactsUpdatesUrl),
            (l10n.aboutContactIssues, l10n.aboutContactIssuesUrl),
            (l10n.aboutContactIssuesGoogle, l10n.aboutContactIssuesGoogleUrl),
          ]) ...[
            Card(
              child: ListTile(
                onTap: () => _openContactUrl(url),
                title: Text(label, style: theme.textTheme.titleSmall),
                // The target URL is also visible as row text: with only a
                // plain Text the copy gesture would fight the row's tap
                // gesture, so copyability is not offered here (the tappable
                // row is the primary affordance).
                subtitle: Text(url, style: theme.textTheme.bodySmall),
                trailing: const Icon(Icons.open_in_new),
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (onboarding) ...[
            const SizedBox(height: 24),
            FilledButton(
              key: const ValueKey('aboutContinueButton'),
              onPressed: () => completeOnboarding(ref),
              child: Text(l10n.aboutContinue),
            ),
          ],
          const SizedBox(height: 32),
          Text(l10n.aboutFeedbackNotice, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _WebOnboardingSection extends StatelessWidget {
  const _WebOnboardingSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('webOnboardingSection'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.aboutWebOnboardingTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (final fact in <String>[
              l10n.aboutWebOnboardingInstall,
              l10n.aboutWebOnboardingSafari,
              l10n.aboutWebOnboardingExport,
              l10n.aboutWebOnboardingNoSync,
              l10n.aboutWebOnboardingUnencrypted,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(fact, style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}
